///|
test "security/gzip - empty input" {
  let empty : FixedArray[Byte] = []
  let result = fzip_result(() => gunzip_sync(empty))
  assert_true(result is Err(_))
}

///|
test "security/gzip - too short input" {
  let short : FixedArray[Byte] = [b'\x1F', b'\x8B']
  let result = fzip_result(() => gunzip_sync(short))
  assert_true(result is Err(_))
}

///|
test "security/gzip - 9 bytes input" {
  let short : FixedArray[Byte] = [
    b'\x1F', b'\x8B', b'\x08', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00',
  ]
  let result = fzip_result(() => gunzip_sync(short))
  assert_true(result is Err(_))
}

///|
test "security/gzip - FNAME flag but truncated" {
  // GZIP header with FNAME flag (0x08) set but no actual filename data
  let truncated : FixedArray[Byte] = [
    b'\x1F', b'\x8B', b'\x08', b'\x08', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00',
    b'\x03',
  ]
  let result = fzip_result(() => gunzip_sync(truncated))
  assert_true(result is Err(_))
}

///|
test "security/gzip - FEXTRA flag but truncated length" {
  let truncated : FixedArray[Byte] = [
    b'\x1F', b'\x8B', b'\x08', b'\x04', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00',
    b'\x03',
  ]
  let result = fzip_result(() => gunzip_sync(truncated))
  assert_true(result is Err(_))
}

///|
test "security/gzip - FEXTRA length exceeds input" {
  let truncated : FixedArray[Byte] = [
    b'\x1F', b'\x8B', b'\x08', b'\x04', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00',
    b'\x03', b'\x10', b'\x00',
  ]
  let result = fzip_result(() => gunzip_sync(truncated))
  assert_true(result is Err(_))
}

///|
test "security/gzip - reserved flags rejected" {
  let invalid : FixedArray[Byte] = [
    b'\x1F', b'\x8B', b'\x08', b'\xE0', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00',
    b'\x03', b'\x03', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00',
  ]
  let result = fzip_result(() => gunzip_sync(invalid))
  assert_true(result is Err(_))
}

///|
test "security/zlib - empty input" {
  let empty : FixedArray[Byte] = []
  let result = fzip_result(() => unzlib_sync(empty))
  assert_true(result is Err(_))
}

///|
test "security/zlib - 1 byte input" {
  let short : FixedArray[Byte] = [b'\x78']
  let result = fzip_result(() => unzlib_sync(short))
  assert_true(result is Err(_))
}

///|
test "security/zlib - header only (no compressed data)" {
  // Valid zlib header (0x78 0x9C) but no compressed data or checksum
  let short : FixedArray[Byte] = [b'\x78', b'\x9C']
  let result = fzip_result(() => unzlib_sync(short))
  assert_true(result is Err(_))
}

///|
test "security/zip - empty input" {
  let empty : FixedArray[Byte] = []
  let result = fzip_result(() => unzip_sync(empty))
  assert_true(result is Err(_))
}

///|
test "security/zip - too short input" {
  let short : FixedArray[Byte] = [b'\x50', b'\x4B', b'\x05', b'\x06']
  let result = fzip_result(() => unzip_sync(short))
  assert_true(result is Err(_))
}

///|
test "security/zip - unzip_list empty input" {
  let empty : FixedArray[Byte] = []
  let result = fzip_result(() => unzip_list(empty))
  assert_true(result is Err(_))
}

///|
test "security/zip - path traversal detection" {
  // Test the is_unsafe_path function directly
  assert_true(is_unsafe_path("../etc/passwd"))
  assert_true(is_unsafe_path("foo/../../../etc/passwd"))
  assert_true(is_unsafe_path("..\\windows\\system32"))
  assert_true(is_unsafe_path("/etc/passwd"))
  assert_true(is_unsafe_path("\\windows\\system32"))
  assert_true(is_unsafe_path("C:\\windows\\system32"))
  assert_true(is_unsafe_path("c:/windows/system32"))
  assert_true(is_unsafe_path(".."))
  assert_true(is_unsafe_path("foo/.."))
  assert_true(is_unsafe_path("foo\\.."))
  // Safe paths
  assert_eq(is_unsafe_path("file.txt"), false)
  assert_eq(is_unsafe_path("dir/file.txt"), false)
  assert_eq(is_unsafe_path("dir/subdir/file.txt"), false)
  assert_eq(is_unsafe_path("..hidden"), false)
  assert_eq(is_unsafe_path("dir/..hidden/file.txt"), false)
  assert_eq(is_unsafe_path(""), false)
}

///|
test "security/decompress - 2 byte input no crash" {
  // decompress_sync with exactly 2 bytes should not crash
  // (previously accessed data[2] with only length >= 2 check)
  let data : FixedArray[Byte] = [b'\x00', b'\x00']
  let result = fzip_result(() => decompress_sync(data))
  // It's OK if this errors, just shouldn't crash with out-of-bounds
  let _ = result
}

///|
test "security/decompress - 1 byte input" {
  let data : FixedArray[Byte] = [b'\x00']
  let result = fzip_result(() => decompress_sync(data))
  let _ = result
}

///|
test "security/decompress - empty input" {
  let data : FixedArray[Byte] = []
  let result = fzip_result(() => decompress_sync(data))
  let _ = result
}

///|
test "security/inflate - fixed Huffman rejects illegal distance symbols 30 and 31" {
  for bad_dsym in [30, 31] {
    let buf = FixedArray::make(16, b'\x00')
    let mut p = 0
    // BFINAL=1, BTYPE=01 (fixed Huffman)
    wbits(buf, p, 3)
    p += 3
    // Literal 'A'
    wbits16(buf, p, flm[65])
    p += flt[65].to_int()
    // Length 3 (sym=257)
    wbits16(buf, p, flm[257])
    p += flt[257].to_int()
    // Illegal distance symbol 30 or 31 (previously dsym=31 panicked on fd[31])
    wbits16(buf, p, fdm[bad_dsym])
    p += fdt[bad_dsym].to_int()
    // EOB
    wbits16(buf, p, flm[256])
    p += flt[256].to_int()
    let stream = slc(buf, 0, e=shft(p))
    let result = fzip_result(() => inflate_sync(stream))
    guard result is Err(FzipError(code=InvalidDistance, ..)) else {
      fail(
        "expected InvalidDistance for fixed Huffman dsym=" +
        bad_dsym.to_string(),
      )
    }
  }
}

///|
test "security/inflate - fixed Huffman rejects illegal length symbols 286 and 287" {
  for bad_sym in [286, 287] {
    let buf = FixedArray::make(16, b'\x00')
    let mut p = 0
    wbits(buf, p, 3)
    p += 3
    wbits16(buf, p, flm[bad_sym])
    p += flt[bad_sym].to_int()
    wbits16(buf, p, fdm[0])
    p += fdt[0].to_int()
    wbits16(buf, p, flm[256])
    p += flt[256].to_int()
    let stream = slc(buf, 0, e=shft(p))
    let result = fzip_result(() => inflate_sync(stream))
    guard result is Err(FzipError(code=InvalidLengthLiteral, ..)) else {
      fail(
        "expected InvalidLengthLiteral for fixed Huffman sym=" +
        bad_sym.to_string(),
      )
    }
  }
}

///|
test "security/inflate - dynamic Huffman rejects oversubscribed code-length tree" {
  let buf = FixedArray::make(16, b'\x00')
  let mut p = 0
  // BFINAL=1, BTYPE=10 (dynamic Huffman)
  wbits(buf, p, 5)
  p += 3
  // HLIT=0 (257), HDIST=0 (1), HCLEN=0 (4)
  wbits(buf, p, 0)
  p += 14
  // 4 code-length code lengths: 1, 1, 1, 0 (oversubscribed: 3 codes of length 1)
  wbits(buf, p, 1)
  p += 3
  wbits(buf, p, 1)
  p += 3
  wbits(buf, p, 1)
  p += 3
  wbits(buf, p, 0)
  p += 3
  let stream = slc(buf, 0, e=shft(p) + 2)
  let result = fzip_result(() => inflate_sync(stream))
  guard result is Err(FzipError(code=InvalidLengthLiteral, ..)) else {
    fail(
      "expected InvalidLengthLiteral for oversubscribed dynamic code-length tree",
    )
  }
}

///|
test "security/inflate - dynamic Huffman rejects unassigned code-length code" {
  let buf = FixedArray::make(16, b'\x00')
  let mut p = 0
  // BFINAL=1, BTYPE=10 (dynamic Huffman)
  wbits(buf, p, 5)
  p += 3
  // HLIT=0 (257), HDIST=0 (1), HCLEN=0 (4)
  wbits(buf, p, 0)
  p += 14
  // Only 1 code-length symbol (len=1, code=0); code=1 is unassigned (clm[1]==0)
  wbits(buf, p, 1)
  p += 3
  wbits(buf, p, 0)
  p += 3
  wbits(buf, p, 0)
  p += 3
  wbits(buf, p, 0)
  p += 3
  // Emit bit 1 (unassigned code) plus padding bytes so it is not EOF
  wbits(buf, p, 0xFF)
  p += 8
  let stream = slc(buf, 0, e=shft(p) + 2)
  let result = fzip_result(() => inflate_sync(stream))
  guard result is Err(FzipError(code=InvalidLengthLiteral, ..)) else {
    fail("expected InvalidLengthLiteral for unassigned clm code")
  }
}

///|
test "security/inflate - stored block validates LEN/NLEN complement" {
  // Invalid NLEN (0x0000 instead of 0xFFFC for LEN=3)
  let bad_stored : FixedArray[Byte] = [
    b'\x01', b'\x03', b'\x00', b'\x00', b'\x00', b'a', b'b', b'c',
  ]
  let bad_res = fzip_result(() => inflate_sync(bad_stored))
  guard bad_res is Err(FzipError(code=InvalidZipData, ..)) else {
    fail("expected InvalidZipData for stored block NLEN mismatch")
  }
  // Valid NLEN (0xFFFC for LEN=3)
  let good_stored : FixedArray[Byte] = [
    b'\x01', b'\x03', b'\x00', b'\xFC', b'\xFF', b'a', b'b', b'c',
  ]
  let decoded = inflate_sync(good_stored)
  assert_eq(decoded.length(), 3)
  assert_eq(decoded[0], b'a')
  assert_eq(decoded[1], b'b')
  assert_eq(decoded[2], b'c')
}

///|
test "security/deflate - out-of-range level and mem are clamped safely" {
  let payload = str_to_u8("hello world hello world hello world")
  for bad_level in [-5, -1, 10, 99] {
    for bad_mem in [-3, 13, 100] {
      let c = deflate_sync(payload, opts={
        level: bad_level,
        mem: bad_mem,
        dictionary: None,
      })
      let d = inflate_sync(c)
      assert_eq(str_from_u8(d), "hello world hello world hello world")
    }
  }
  // Also verify zip_sync with out-of-range level/mem
  let z = zip_sync([("a.txt", payload)], opts={
    ..ZipEntryOptions::default(),
    level: -1,
    mem: 50,
  })
  let entries = unzip_sync(z, opts={ verify_checksum: true, })
  assert_eq(entries.length(), 1)
  assert_eq(str_from_u8(entries[0].1), "hello world hello world hello world")
}

///|
test "security/inflate - rejects invalid dat_off/dat_end range" {
  let data : FixedArray[Byte] = [b'\x03', b'\x00']
  let res1 = fzip_result(() => {
    inflt(
      data,
      InflateState::new(2),
      None,
      None,
      default_max_input_size,
      default_max_output_size,
      dat_off=-1,
      dat_end=2,
    )
  })
  guard res1 is Err(FzipError(code=InvalidZipData, ..)) else {
    fail("expected InvalidZipData for negative dat_off")
  }
  let res2 = fzip_result(() => {
    inflt(
      data,
      InflateState::new(2),
      None,
      None,
      default_max_input_size,
      default_max_output_size,
      dat_off=0,
      dat_end=10,
    )
  })
  guard res2 is Err(FzipError(code=InvalidZipData, ..)) else {
    fail("expected InvalidZipData for dat_end > dat.length()")
  }
}

///|
test "security/inflate - empty input raises UnexpectedEOF" {
  let empty : FixedArray[Byte] = []
  let res = fzip_result(() => inflate_sync(empty))
  guard res is Err(FzipError(code=UnexpectedEOF, ..)) else {
    fail("expected UnexpectedEOF for empty inflate_sync input")
  }
}

///|
test "security/zip64 - read_zip64_entry_extra rejects invalid range" {
  let data : FixedArray[Byte] = [b'\x01', b'\x00', b'\x00', b'\x00']
  let res_neg_off = fzip_result(() => {
    read_zip64_entry_extra(
      data,
      -1,
      4,
      classic_compressed=0U,
      classic_uncompressed=0U,
      classic_local_offset=0U,
    )
  })
  guard res_neg_off is Err(FzipError(code=InvalidZipData, ..)) else {
    fail("expected InvalidZipData for negative extra_offset")
  }
  let res_neg_len = fzip_result(() => {
    read_zip64_entry_extra(
      data,
      0,
      -1,
      classic_compressed=0U,
      classic_uncompressed=0U,
      classic_local_offset=0U,
    )
  })
  guard res_neg_len is Err(FzipError(code=InvalidZipData, ..)) else {
    fail("expected InvalidZipData for negative extra_len")
  }
  let res_oob = fzip_result(() => {
    read_zip64_entry_extra(
      data,
      2,
      4,
      classic_compressed=0U,
      classic_uncompressed=0U,
      classic_local_offset=0U,
    )
  })
  guard res_oob is Err(FzipError(code=InvalidZipData, ..)) else {
    fail("expected InvalidZipData for out-of-bounds extra field range")
  }
}
