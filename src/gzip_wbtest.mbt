///|
test "gzip/gunzip roundtrip - simple" {
  let data : FixedArray[Byte] = FixedArray::make(100, b'\x00')
  for i in 0..<100 {
    data[i] = (i % 256).to_byte()
  }
  let compressed = gzip_sync(data)
  // Verify GZIP magic bytes
  assert_eq(compressed[0], b'\x1F')
  assert_eq(compressed[1], b'\x8B')
  assert_eq(compressed[2], b'\x08')
  let decompressed = gunzip_sync(compressed)
  assert_eq(decompressed.length(), data.length())
  for i in 0..<data.length() {
    assert_eq(decompressed[i], data[i])
  }
}

///|
test "gzip/gunzip roundtrip - repeated" {
  let data : FixedArray[Byte] = FixedArray::make(500, b'\x00')
  for i in 0..<500 {
    data[i] = (i % 5).to_byte()
  }
  let compressed = gzip_sync(data)
  let decompressed = gunzip_sync(compressed)
  assert_eq(decompressed.length(), data.length())
  for i in 0..<data.length() {
    assert_eq(decompressed[i], data[i])
  }
}

///|
test "gzip level 0" {
  let data : FixedArray[Byte] = FixedArray::make(50, b'\x42')
  let compressed = gzip_sync(data, opts={
    level: 0,
    mem: 0,
    dictionary: None,
    mtime: 0,
    filename: "",
  })
  let decompressed = gunzip_sync(compressed)
  assert_eq(decompressed.length(), data.length())
  for i in 0..<data.length() {
    assert_eq(decompressed[i], data[i])
  }
}

///|
test "gunzip with verify_checksum=false skips validation" {
  let data : FixedArray[Byte] = [b'\x48', b'\x65', b'\x6C', b'\x6C', b'\x6F']
  let compressed = gzip_sync(data)
  // Corrupt the CRC-32 checksum (last 8 bytes: 4 for CRC, 4 for size)
  let corrupted = slc(compressed, 0)
  corrupted[corrupted.length() - 8] = b'\xFF'
  corrupted[corrupted.length() - 7] = b'\xFF'
  // With verify_checksum=false, should not raise error
  let result = gunzip_sync(corrupted, opts={
    out: None,
    dictionary: None,
    max_output_size: default_max_output_size,
    max_input_size: default_max_input_size,
    verify_checksum: false,
  })
  assert_eq(result.length(), data.length())
}

///|
test "gunzip with verify_checksum=true detects corruption" {
  let data : FixedArray[Byte] = [b'\x48', b'\x65', b'\x6C', b'\x6C', b'\x6F']
  let compressed = gzip_sync(data)
  // Corrupt the CRC-32 checksum
  let corrupted = slc(compressed, 0)
  corrupted[corrupted.length() - 8] = b'\xFF'
  corrupted[corrupted.length() - 7] = b'\xFF'
  // With verify_checksum=true (default), should raise InvalidChecksum error
  let result = try {
    let _ = gunzip_sync(corrupted, opts={
      out: None,
      dictionary: None,
      max_output_size: default_max_output_size,
      max_input_size: default_max_input_size,
      verify_checksum: true,
    })
    None
  } catch {
    FzipError(code~, ..) => Some(code)
  }
  assert_true(result == Some(InvalidChecksum), msg="expected InvalidChecksum")
}

///|
test "gunzip - rejects ISIZE above max_output_size before allocation" {
  let data : FixedArray[Byte] = [b'H', b'i']
  let compressed = gzip_sync(data)
  w4(compressed, compressed.length() - 4, 1000U)
  let result : Result[FixedArray[Byte], FzipError] = fzip_result(() => {
    gunzip_sync(compressed, opts={
      out: None,
      dictionary: None,
      max_output_size: 16,
      max_input_size: default_max_input_size,
      verify_checksum: true,
    })
  })
  guard result is Err(FzipError(code~, message~)) else {
    fail("expected error")
  }
  assert_eq(code, InvalidZipData)
  assert_true(message.contains("ISIZE exceeds max_output_size"))
}

///|
test "gunzip - rejects ISIZE mismatch after successful inflate" {
  let data : FixedArray[Byte] = [b'H', b'e', b'l', b'l', b'o']
  let compressed = gzip_sync(data)
  w4(compressed, compressed.length() - 4, 8U)
  let result : Result[FixedArray[Byte], FzipError] = fzip_result(() => {
    gunzip_sync(compressed)
  })
  guard result is Err(FzipError(code~, message~)) else {
    fail("expected error")
  }
  assert_eq(code, InvalidZipData)
  assert_true(message.contains("ISIZE mismatch"))
}

///|
test "gunzip - trims oversized caller output buffer" {
  let data : FixedArray[Byte] = [b'H', b'e', b'l', b'l', b'o']
  let compressed = gzip_sync(data)
  let out = FixedArray::make(32, b'\x00')
  let result = gunzip_sync(compressed, opts={
    out: Some(out),
    dictionary: None,
    max_output_size: default_max_output_size,
    max_input_size: default_max_input_size,
    verify_checksum: true,
  })
  assert_eq(result.length(), data.length())
  for i in 0..<data.length() {
    assert_eq(result[i], data[i])
  }
}

///|
test "gunzip - single-member fast path reuses caller output buffer" {
  let out = FixedArray::make(5, b'\x00')
  let (selected, allow_grow) = single_member_gunzip_buffer(5, 5, Some(out))
  assert_true(physical_equal(selected, out))
  assert_eq(allow_grow, false)
  let data : FixedArray[Byte] = [b'H', b'e', b'l', b'l', b'o']
  let result = gunzip_sync(gzip_sync(data), opts={
    out: Some(out),
    dictionary: None,
    max_output_size: default_max_output_size,
    max_input_size: default_max_input_size,
    verify_checksum: true,
  })
  assert_true(physical_equal(result, out))
  for i in 0..<data.length() {
    assert_eq(result[i], data[i])
  }
}

///|
test "gzip level 9" {
  let data : FixedArray[Byte] = [1, 2, 3, 4, 5]
  let compressed = gzip_sync(data, opts={
    level: 9,
    mem: 0,
    dictionary: None,
    mtime: 0,
    filename: "",
  })
  let decompressed = gunzip_sync(compressed)
  assert_eq(decompressed.length(), 5)
}

///|
test "gzip with mtime" {
  let data : FixedArray[Byte] = [1, 2, 3]
  let compressed = gzip_sync(data, opts={
    level: 6,
    mem: 0,
    dictionary: None,
    mtime: 1234567890,
    filename: "",
  })
  let decompressed = gunzip_sync(compressed)
  assert_eq(decompressed.length(), 3)
}

///|
test "gzip with filename" {
  let data : FixedArray[Byte] = [1, 2, 3]
  let compressed = gzip_sync(data, opts={
    level: 6,
    mem: 0,
    dictionary: None,
    mtime: 0,
    filename: "test.bin",
  })
  let decompressed = gunzip_sync(compressed)
  assert_eq(decompressed.length(), 3)
}

///|
test "checksum fusion - gzip multi-block with verify_checksum" {
  // 100K data spans multiple DEFLATE blocks; CRC-32 is fused into both
  // compression (dflt) and decompression (inflt)
  let size = 100000
  let data = FixedArray::make(size, b'\x00')
  for i in 0..<size {
    data[i] = (i % 64).to_byte()
  }
  let compressed = gzip_sync(data)
  // gunzip with verify_checksum=true (default) validates fused CRC
  let decompressed = gunzip_sync(compressed)
  assert_eq(decompressed.length(), size)
  for i in 0..<size {
    assert_eq(decompressed[i], data[i])
  }
}

///|
test "checksum fusion - gzip incompressible data with verify_checksum" {
  // Random data triggers stored-block path; CRC must still be correct
  let size = 2000
  let data = FixedArray::make(size, b'\x00')
  let mut seed = 42
  for i in 0..<size {
    seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
    data[i] = (seed >> 16).to_byte()
  }
  let compressed = gzip_sync(data)
  let decompressed = gunzip_sync(compressed)
  assert_eq(decompressed.length(), size)
  for i in 0..<size {
    assert_eq(decompressed[i], data[i])
  }
}

///|
test "checksum fusion - gzip level 0 with verify_checksum" {
  // Level 0 exercises the stored-block CRC path in dflt() directly
  let size = 500
  let data = FixedArray::make(size, b'\x00')
  for i in 0..<size {
    data[i] = (i % 256).to_byte()
  }
  let compressed = gzip_sync(data, opts={
    level: 0,
    mem: 0,
    dictionary: None,
    mtime: 0,
    filename: "",
  })
  let decompressed = gunzip_sync(compressed)
  assert_eq(decompressed.length(), size)
  for i in 0..<size {
    assert_eq(decompressed[i], data[i])
  }
}

///|
test "gunzip - invalid CRC-32 checksum" {
  let data : FixedArray[Byte] = FixedArray::make(100, b'A')
  let compressed = gzip_sync(data)
  // Corrupt the CRC-32 (last 8 bytes contain CRC-32 and size)
  let corrupted = slc(compressed, 0, e=compressed.length())
  corrupted[corrupted.length() - 8] = b'\xFF'
  let result = fzip_result(() => gunzip_sync(corrupted))
  assert_true(result is Err(_))
}

///|
test "gunzip concatenates multiple members" {
  let first : FixedArray[Byte] = [b'f', b'i', b'r', b's', b't']
  let second : FixedArray[Byte] = [b's', b'e', b'c', b'o', b'n', b'd']
  let second_member = gzip_sync(second, opts={
    level: 6,
    mem: 0,
    dictionary: None,
    mtime: 1234567890,
    filename: "second.txt",
  })
  let compressed = concat_chunks([gzip_sync(first), second_member])
  let decompressed = gunzip_sync(compressed)
  let expected = concat_chunks([first, second])
  assert_eq(decompressed.length(), expected.length())
  for i in 0..<expected.length() {
    assert_eq(decompressed[i], expected[i])
  }
}

///|
test "gunzip validates each member ISIZE when checksum verification is disabled" {
  let first : FixedArray[Byte] = [b'o', b'n', b'e']
  let second : FixedArray[Byte] = [b't', b'w', b'o']
  let first_member = gzip_sync(first)
  w4(first_member, first_member.length() - 4, 4U)
  let compressed = concat_chunks([first_member, gzip_sync(second)])
  let result : Result[FixedArray[Byte], FzipError] = fzip_result(() => {
    gunzip_sync(compressed, opts={
      out: None,
      dictionary: None,
      max_output_size: default_max_output_size,
      max_input_size: default_max_input_size,
      verify_checksum: false,
    })
  })
  guard result is Err(FzipError(code~, message~)) else {
    fail("expected first member ISIZE mismatch")
  }
  assert_eq(code, InvalidZipData)
  assert_true(message.contains("ISIZE mismatch"))
}

///|
test "gunzip writes concatenated members into caller output buffer" {
  let first : FixedArray[Byte] = [b'a', b'b', b'c']
  let second : FixedArray[Byte] = [b'd', b'e', b'f', b'g']
  let compressed = concat_chunks([gzip_sync(first), gzip_sync(second)])
  let out = FixedArray::make(16, b'\x00')
  let decompressed = gunzip_sync(compressed, opts={
    out: Some(out),
    dictionary: None,
    max_output_size: default_max_output_size,
    max_input_size: default_max_input_size,
    verify_checksum: false,
  })
  let expected = concat_chunks([first, second])
  assert_eq(decompressed.length(), expected.length())
  for i in 0..<expected.length() {
    assert_eq(decompressed[i], expected[i])
  }
}

///|
test "gunzip - caps initial allocation on crafted huge ISIZE" {
  // 20-byte compressed payload claiming 100 MB ISIZE must NOT pre-allocate 100 MB
  let (buf, allow_grow) = single_member_gunzip_buffer(100000000, 20, None)
  assert_eq(buf.length(), 65536)
  assert_eq(allow_grow, true)
  // End-to-end: tiny GZIP with forged 100 MB ISIZE fails quickly with ISIZE mismatch
  let forged = gzip_sync([b'O', b'K'])
  w4(forged, forged.length() - 4, 100000000U)
  let res = fzip_result(() => gunzip_sync(forged))
  guard res is Err(FzipError(code=InvalidZipData, message~)) else {
    fail("expected InvalidZipData for forged huge ISIZE")
  }
  assert_true(message.contains("ISIZE mismatch"))
}

///|
test "gunzip - legitimate high-ratio single-member stream grows smoothly" {
  // 200 KiB of repeated bytes compresses to ~250 bytes (>800x), exercising allow_grow=true
  let size = 200000
  let data = FixedArray::make(size, b'A')
  let compressed = gzip_sync(data)
  assert_true(compressed.length() < 1024)
  let decompressed = gunzip_sync(compressed)
  assert_eq(decompressed.length(), size)
  assert_eq(decompressed[0], b'A')
  assert_eq(decompressed[size - 1], b'A')
}

///|
test "gzip - filename with embedded NUL truncates cleanly before header terminator" {
  let data : FixedArray[Byte] = [b'O', b'K', b'!']
  let compressed = gzip_sync(data, opts={
    ..GzipOptions::default(),
    filename: "abc\u{0000}def",
  })
  // FNAME is truncated to "abc" + NUL (10 + 4 = 14 bytes before DEFLATE payload)
  assert_eq(gzs(compressed), 14)
  let decompressed = gunzip_sync(compressed)
  assert_eq(decompressed, data)
}
