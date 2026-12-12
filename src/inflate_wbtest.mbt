///|
fn assert_bytes_eq(
  actual : FixedArray[Byte],
  expected : FixedArray[Byte],
) -> Unit raise {
  assert_eq(actual.length(), expected.length())
  for i in 0..<actual.length() {
    assert_eq(actual[i], expected[i])
  }
}

///|
/// Test inflate roundtrip for very small input (1 byte)
test "inflate/small_buffer/1_byte" {
  let data : FixedArray[Byte] = [0x42]
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), 1)
  assert_eq(decompressed[0], b'\x42')
}

///|
/// Test inflate roundtrip for tiny input (10 bytes)
test "inflate/small_buffer/10_bytes" {
  let data = FixedArray::make(10, b'\x00')
  for i in 0..<10 {
    data[i] = (i * 25).to_byte()
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), 10)
  for i in 0..<10 {
    assert_eq(decompressed[i], data[i])
  }
}

///|
/// Test inflate roundtrip at 1KB — the size where the old 128KB allocation was wasteful
test "inflate/small_buffer/1kb" {
  let data = FixedArray::make(1024, b'\x00')
  for i in 0..<1024 {
    data[i] = (i % 256).to_byte()
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), 1024)
  for i in 0..<1024 {
    assert_eq(decompressed[i], data[i])
  }
}

///|
/// Test inflate roundtrip near the threshold where grow switches from dynamic to 131072
/// Threshold: sl * 3 == 131072 → sl ≈ 43690 bytes compressed
/// Use ~44KB input to produce compressed data around the boundary
test "inflate/buffer_threshold/near_boundary" {
  let data = FixedArray::make(44000, b'\x00')
  for i in 0..<44000 {
    data[i] = (i % 256).to_byte()
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), 44000)
  for i in 0..<44000 {
    assert_eq(decompressed[i], data[i])
  }
}

///|
/// Test inflate with large input (100KB) — should use original 131072 grow value
test "inflate/large_buffer/100kb" {
  let data = FixedArray::make(102400, b'\x00')
  for i in 0..<102400 {
    data[i] = (i % 256).to_byte()
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), 102400)
  // Spot-check some values
  assert_eq(decompressed[0], b'\x00')
  assert_eq(decompressed[255], b'\xFF')
  assert_eq(decompressed[256], b'\x00')
  assert_eq(decompressed[102399], (102399 % 256).to_byte())
}

///|
test "inflate/high_ratio_preallocation/100kb_sequential" {
  let size = 102400
  let data = FixedArray::make(size, b'\x00')
  for i in 0..<size {
    data[i] = (i % 256).to_byte()
  }
  let compressed = deflate_sync(data)
  assert_true(compressed.length() >= 512)
  assert_true(compressed.length() < 2048)
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), size)
  for i in 0..<size {
    assert_eq(decompressed[i], data[i])
  }
}

///|
test "inflate initial size heuristic" {
  // sl < 512 and sl >= 2048 use the proportional base estimate (sl * 3).
  assert_eq(initial_inflate_size(100, default_max_output_size), 300)
  assert_eq(initial_inflate_size(2048, default_max_output_size), 6144)
  // [512, 2048) is biased high (sl * 160) because inputs this small are often
  // highly compressible (runs/periodic) and expand >100x; the generous estimate
  // lets them decode in a single allocation.
  assert_eq(initial_inflate_size(512, default_max_output_size), 81920)
}

///|
/// Test unzlib_sync roundtrip for small data — also affected by P0 fix
test "inflate/unzlib_small/1kb" {
  let data = FixedArray::make(1024, b'\x00')
  for i in 0..<1024 {
    data[i] = (i % 128).to_byte()
  }
  let compressed = zlib_sync(data)
  let decompressed = unzlib_sync(compressed)
  assert_eq(decompressed.length(), 1024)
  for i in 0..<1024 {
    assert_eq(decompressed[i], data[i])
  }
}

///|
/// Test inflate with all-zeros (best compression ratio, output >> compressed size)
test "inflate/high_ratio/zeros_4kb" {
  let data = FixedArray::make(4096, b'\x00')
  let compressed = deflate_sync(data)
  // All-zeros compress extremely well, output buffer needs to grow significantly
  assert_true(compressed.length() < 100)
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), 4096)
  for i in 0..<4096 {
    assert_eq(decompressed[i], b'\x00')
  }
}

///|
/// Test inflate with random-like data (worst compression ratio, output ≈ compressed size)
test "inflate/low_ratio/random_1kb" {
  let data = FixedArray::make(1024, b'\x00')
  let mut s = 42
  for i in 0..<1024 {
    s = (s * 1103515245 + 12345) & 0x7FFFFFFF
    data[i] = (s >> 16).to_byte()
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), 1024)
  for i in 0..<1024 {
    assert_eq(decompressed[i], data[i])
  }
}

///|
/// Test inflt() with dat_off/dat_end: embed compressed data in a larger buffer
test "inflt/offset/basic" {
  let data = FixedArray::make(256, b'\x00')
  for i in 0..<256 {
    data[i] = (i % 256).to_byte()
  }
  let compressed = deflate_sync(data)
  let cl = compressed.length()
  // Embed compressed data at offset 10 inside a larger buffer
  let prefix = 10
  let suffix = 7
  let padded = FixedArray::make(prefix + cl + suffix, b'\xAA')
  compressed.blit_to(padded, len=cl, src_offset=0, dst_offset=prefix)
  let (result, result_len) = inflt(
    padded,
    InflateState::new(2),
    None,
    None,
    default_max_input_size,
    default_max_input_size,
    dat_off=prefix,
    dat_end=prefix + cl,
  )
  assert_eq(result_len, 256)
  for i in 0..<256 {
    assert_eq(result[i], data[i])
  }
}

///|
/// Test inflt() with dat_off/dat_end and pre-allocated output buffer
test "inflt/offset/with_output_buf" {
  let data = FixedArray::make(512, b'\x00')
  for i in 0..<512 {
    data[i] = (i % 128).to_byte()
  }
  let compressed = deflate_sync(data)
  let cl = compressed.length()
  let prefix = 20
  let padded = FixedArray::make(prefix + cl + 5, b'\xFF')
  compressed.blit_to(padded, len=cl, src_offset=0, dst_offset=prefix)
  let out = FixedArray::make(512, b'\x00')
  let (result, result_len) = inflt(
    padded,
    InflateState::new(2),
    Some(out),
    None,
    default_max_input_size,
    default_max_input_size,
    dat_off=prefix,
    dat_end=prefix + cl,
  )
  assert_eq(result_len, 512)
  for i in 0..<512 {
    assert_eq(result[i], data[i])
  }
}

///|
/// Test gzip roundtrip with larger data (exercises gunzip_sync offset path)
test "inflt/offset/gzip_roundtrip_8kb" {
  let data = FixedArray::make(8192, b'\x00')
  for i in 0..<8192 {
    data[i] = (i % 256).to_byte()
  }
  let compressed = gzip_sync(data)
  let decompressed = gunzip_sync(compressed)
  assert_eq(decompressed.length(), 8192)
  for i in 0..<8192 {
    assert_eq(decompressed[i], data[i])
  }
}

///|
/// Test zlib roundtrip with larger data (exercises unzlib_sync offset path)
test "inflt/offset/zlib_roundtrip_8kb" {
  let data = FixedArray::make(8192, b'\x00')
  for i in 0..<8192 {
    data[i] = (i % 256).to_byte()
  }
  let compressed = zlib_sync(data)
  let decompressed = unzlib_sync(compressed)
  assert_eq(decompressed.length(), 8192)
  for i in 0..<8192 {
    assert_eq(decompressed[i], data[i])
  }
}

///|
/// Test zip roundtrip (exercises unzip_sync offset path)
test "inflt/offset/zip_roundtrip" {
  let data = FixedArray::make(4096, b'\x00')
  for i in 0..<4096 {
    data[i] = (i % 256).to_byte()
  }
  let zipped = zip_sync([("test.bin", data)])
  let entries = unzip_sync(zipped)
  assert_eq(entries.length(), 1)
  let (name, result) = entries[0]
  assert_eq(name, "test.bin")
  assert_eq(result.length(), 4096)
  for i in 0..<4096 {
    assert_eq(result[i], data[i])
  }
}

///|
test "inflt/tuple_return/no_buf" {
  // Without pre-allocated buffer, inflt returns oversized buf with valid len
  let data = FixedArray::make(300, b'\x00')
  for i in 0..<300 {
    data[i] = (i % 64).to_byte()
  }
  let compressed = deflate_sync(data)
  let (buf, len) = inflt(
    compressed,
    InflateState::new(2),
    None,
    None,
    default_max_input_size,
    default_max_input_size,
  )
  assert_eq(len, 300)
  // buf may be larger than len (over-allocated)
  assert_true(buf.length() >= len)
  for i in 0..<300 {
    assert_eq(buf[i], data[i])
  }
}

///|
test "inflt/tuple_return/exact_buf" {
  // With exact-size buffer, len should equal buf.length()
  let data = FixedArray::make(256, b'\x00')
  for i in 0..<256 {
    data[i] = (i % 256).to_byte()
  }
  let compressed = deflate_sync(data)
  let out = FixedArray::make(256, b'\x00')
  let (buf, len) = inflt(
    compressed,
    InflateState::new(2),
    Some(out),
    None,
    default_max_input_size,
    default_max_input_size,
  )
  assert_eq(len, 256)
  assert_eq(buf.length(), 256)
  for i in 0..<256 {
    assert_eq(buf[i], data[i])
  }
}

///|
test "inflt/tuple_return/oversized_buf" {
  // With oversized buffer, len < buf.length()
  let data = FixedArray::make(100, b'\x00')
  for i in 0..<100 {
    data[i] = (i % 50).to_byte()
  }
  let compressed = deflate_sync(data)
  let out = FixedArray::make(500, b'\x00')
  let (buf, len) = inflt(
    compressed,
    InflateState::new(2),
    Some(out),
    None,
    default_max_input_size,
    default_max_input_size,
  )
  assert_eq(len, 100)
  assert_eq(buf.length(), 500)
  for i in 0..<100 {
    assert_eq(buf[i], data[i])
  }
}

///|
test "inflt/tuple_return/too_small_buf_returns_error" {
  let data = FixedArray::make(512, b'A')
  let compressed = deflate_sync(data)
  let out = FixedArray::make(8, b'\x00')
  let result : Result[(FixedArray[Byte], Int32), FzipError] = fzip_result(() => {
    inflt(
      compressed,
      InflateState::new(2),
      Some(out),
      None,
      default_max_input_size,
      default_max_input_size,
    )
  })
  guard result is Err(FzipError(code~, message~)) else {
    fail("expected error")
  }
  assert_eq(code, InvalidZipData)
  assert_true(message.contains("output buffer too small"))
}

///|
test "inflate - corrupted data error" {
  // Test error handling with corrupted data
  let corrupted = FixedArray::make(10, b'\xff')
  let result = fzip_result(() => inflate_sync(corrupted))
  assert_true(result is Err(_))
}

///|
test "inflate - truncated data error" {
  // Test error handling with truncated compressed data
  let data = FixedArray::make(100, b'x')
  let compressed = deflate_sync(data)
  // Take only first half of compressed data
  let truncated = slc(compressed, 0, e=compressed.length() / 2)
  let result = fzip_result(() => inflate_sync(truncated))
  assert_true(result is Err(_))
}

///|
test "inflate - rejects code length repeat 16 at start" {
  let malformed : FixedArray[Byte] = [b'\x05', b'\x00', b'\x02', b'\x00']
  let result : Result[FixedArray[Byte], FzipError] = fzip_result(() => {
    inflate_sync(malformed)
  })
  guard result is Err(FzipError(code~, ..)) else { fail("expected error") }
  assert_eq(code, InvalidLengthLiteral)
}

///|
test "inflate - rejects code length repeat overflow" {
  let malformed : FixedArray[Byte] = [
    b'\x05', b'\x00', b'\x80', b'\xC0', b'\xDF', b'\x1F',
  ]
  let result : Result[FixedArray[Byte], FzipError] = fzip_result(() => {
    inflate_sync(malformed)
  })
  guard result is Err(FzipError(code~, ..)) else { fail("expected error") }
  assert_eq(code, InvalidLengthLiteral)
}

///|
test "inflate - custom max_output_size limit" {
  // Test that max_output_size is enforced
  let data = FixedArray::make(1000, b'A')
  let compressed = deflate_sync(data)
  // Set max_output_size to 500 bytes (less than actual output)
  let result = fzip_result(() => {
    inflate_sync(compressed, opts={
      out: None,
      dictionary: None,
      max_output_size: 500,
      max_input_size: default_max_input_size,
    })
  })
  assert_true(result is Err(_))
}

///|
test "inflate - custom max_input_size limit" {
  // Test that max_input_size is enforced
  // Use larger data to ensure compressed size exceeds limit
  let data = FixedArray::make(10000, b'B')
  for i in 0..<10000 {
    data[i] = (i % 256).to_byte()
  }
  let compressed = deflate_sync(data)
  // Set max_input_size smaller than compressed size
  let result = fzip_result(() => {
    inflate_sync(compressed, opts={
      out: None,
      dictionary: None,
      max_output_size: default_max_output_size,
      max_input_size: 100,
    })
  })
  assert_true(result is Err(_))
}

///|
test "inflate - large limits allow decompression" {
  // Test that setting large limits allows normal decompression
  let data = FixedArray::make(5000, b'C')
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed, opts={
    out: None,
    dictionary: None,
    max_output_size: 10000,
    max_input_size: 10000,
  })
  assert_eq(decompressed.length(), 5000)
  for i in 0..<5000 {
    assert_eq(decompressed[i], b'C')
  }
}

///|
/// Test bit buffer with stored block (BTYPE=0) - verifies byte-alignment
/// and bit buffer reset logic when switching from compressed to stored blocks
test "inflt/bitbuf/stored_block" {
  // level=0 forces stored blocks, testing the bit buffer reset path
  let data = FixedArray::make(200, b'\x00')
  for i in 0..<200 {
    data[i] = (i % 256).to_byte()
  }
  let compressed = deflate_sync(data, opts={
    level: 0,
    mem: 0,
    dictionary: None,
  })
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), 200)
  for i in 0..<200 {
    assert_eq(decompressed[i], data[i])
  }
}

///|
/// Test bit buffer with fixed Huffman (BTYPE=1) - the most common fast path
/// where lbt=9, dbt=5 and the fill-peek-consume loop runs tightest
test "inflt/bitbuf/fixed_huffman" {
  // Small data with moderate repetition triggers fixed Huffman encoding
  let data = FixedArray::make(64, b'\x00')
  for i in 0..<64 {
    data[i] = (i % 16).to_byte()
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), 64)
  for i in 0..<64 {
    assert_eq(decompressed[i], data[i])
  }
}

///|
/// Test bit buffer with dynamic Huffman (BTYPE=2) - exercises the 14-bit
/// header read (HLIT+HDIST+HCLEN) and code length tree parsing
test "inflt/bitbuf/dynamic_huffman" {
  // Larger data with varied byte distribution triggers dynamic Huffman
  let data = FixedArray::make(4096, b'\x00')
  for i in 0..<4096 {
    data[i] = ((i * 7 + 13) % 256).to_byte()
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), 4096)
  for i in 0..<4096 {
    assert_eq(decompressed[i], data[i])
  }
}

///|
/// Test bit buffer with heavy back-references (RLE-like data)
/// Exercises extra length bits and distance bits fill paths
test "inflt/bitbuf/long_backrefs" {
  // Repeating 4-byte pattern creates long back-references
  let data = FixedArray::make(2048, b'\x00')
  for i in 0..<2048 {
    data[i] = [b'\xDE', b'\xAD', b'\xBE', b'\xEF'][i % 4]
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), 2048)
  for i in 0..<2048 {
    assert_eq(decompressed[i], data[i])
  }
}

///|
/// Test bit buffer with non-byte-aligned initial position via gzip
/// (gzip header is 10 bytes, so dat_off=10 → init_pos is byte-aligned,
/// but this verifies the offset calculation path)
test "inflt/bitbuf/gzip_offset_init" {
  let data = FixedArray::make(512, b'\x00')
  for i in 0..<512 {
    data[i] = (i % 200).to_byte()
  }
  let gz = gzip_sync(data)
  let result = gunzip_sync(gz)
  assert_eq(result.length(), 512)
  for i in 0..<512 {
    assert_eq(result[i], data[i])
  }
}

///|
/// Test bit buffer handles all-same-byte data (extreme RLE)
/// This maximizes back-reference usage and tests the distance=1 hot path
test "inflt/bitbuf/rle_single_byte" {
  let data = FixedArray::make(8192, b'\x42')
  let compressed = deflate_sync(data)
  // Extreme RLE should compress very well
  assert_true(compressed.length() < 100)
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), 8192)
  for i in 0..<8192 {
    assert_eq(decompressed[i], b'\x42')
  }
}

///|
/// Test bit buffer with mixed content: text-like + binary + repetition
/// Exercises varied symbol distributions in the Huffman decode loop
test "inflt/bitbuf/mixed_content" {
  let data = FixedArray::make(3000, b'\x00')
  // First 1000: ASCII text-like
  for i in 0..<1000 {
    data[i] = (65 + i % 26).to_byte() // A-Z repeating
  }
  // Next 1000: binary pattern
  for i in 1000..<2000 {
    data[i] = ((i * 31 + 17) % 256).to_byte()
  }
  // Last 1000: highly repetitive
  for i in 2000..<3000 {
    data[i] = (i % 4).to_byte()
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_eq(decompressed.length(), 3000)
  for i in 0..<3000 {
    assert_eq(decompressed[i], data[i])
  }
}

///|
/// Test back-reference copy: RLE path (dt_val==1)
/// All-zeros data produces long runs decoded via buf.fill()
test "inflt/backref/rle_zeros_16k" {
  let data = FixedArray::make(16384, b'\x00')
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_bytes_eq(decompressed, data)
}

///|
/// Test back-reference copy: RLE path with non-zero byte
/// Repeated 0xFF triggers the same dt_val==1 fill path
test "inflt/backref/rle_0xff" {
  let data = FixedArray::make(4096, b'\xFF')
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_bytes_eq(decompressed, data)
}

///|
/// Test back-reference copy: overlapping doubling (dt_val==2)
/// Alternating 2-byte pattern AB AB AB... triggers dt_val=2 with add >> 2
test "inflt/backref/overlap_2byte_pattern" {
  let data = FixedArray::make(4096, b'\x00')
  for i in 0..<4096 {
    data[i] = [b'\xAA', b'\x55'][i % 2]
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_bytes_eq(decompressed, data)
}

///|
/// Test back-reference copy: overlapping doubling (dt_val==3)
/// Repeating 3-byte pattern ABC exercises the doubling loop with non-power-of-2 stride
test "inflt/backref/overlap_3byte_pattern" {
  let data = FixedArray::make(6000, b'\x00')
  for i in 0..<6000 {
    data[i] = [b'\x01', b'\x02', b'\x03'][i % 3]
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_bytes_eq(decompressed, data)
}

///|
/// Test back-reference copy: overlapping doubling (dt_val==4)
/// 4-byte repeating pattern DEADBEEF exercises doubling with power-of-2 stride
test "inflt/backref/overlap_4byte_pattern" {
  let data = FixedArray::make(8192, b'\x00')
  for i in 0..<8192 {
    data[i] = [b'\xDE', b'\xAD', b'\xBE', b'\xEF'][i % 4]
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_bytes_eq(decompressed, data)
}

///|
/// Test back-reference copy: non-overlapping path (dt_val >= add)
/// Data with short repeated fragments separated by unique bytes creates
/// back-references where distance >= match length (non-overlapping blit_to)
test "inflt/backref/non_overlapping" {
  let data = FixedArray::make(4096, b'\x00')
  // Blocks of 32 unique bytes followed by 4 repeated bytes from far back
  for i in 0..<4096 {
    let block = i / 36
    let pos = i % 36
    if pos < 32 {
      // Unique section: use block number + position for variety
      data[i] = ((block * 7 + pos * 3 + 11) % 256).to_byte()
    } else {
      // Short repeat of earlier bytes at distance >> match length
      data[i] = data[block * 36 + pos - 32]
    }
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_bytes_eq(decompressed, data)
}

///|
/// Test back-reference copy: mixed RLE + pattern + non-overlapping in one stream
/// Exercises all three backref paths within a single decompression call
test "inflt/backref/mixed_paths" {
  let data = FixedArray::make(12000, b'\x00')
  // Section 1 (0-3999): RLE run → dt_val==1 path
  for i in 0..<4000 {
    data[i] = b'\x42'
  }
  // Section 2 (4000-7999): 5-byte repeating pattern → overlapping doubling
  for i in 4000..<8000 {
    data[i] = [b'\x10', b'\x20', b'\x30', b'\x40', b'\x50'][(i - 4000) % 5]
  }
  // Section 3 (8000-11999): varied data with scattered short matches
  for i in 8000..<12000 {
    data[i] = ((i * 13 + 7) % 256).to_byte()
  }
  let compressed = deflate_sync(data)
  let decompressed = inflate_sync(compressed)
  assert_bytes_eq(decompressed, data)
}

///|
/// Test back-reference via gzip roundtrip
test "inflt/backref/gzip_rle_pattern" {
  let data = FixedArray::make(10000, b'\x00')
  // Alternating RLE and pattern sections
  for i in 0..<5000 {
    data[i] = b'\x77' // RLE section
  }
  for i in 5000..<10000 {
    data[i] = [b'\x0A', b'\x0B', b'\x0C'][i % 3] // 3-byte pattern
  }
  let gz = gzip_sync(data)
  let result = gunzip_sync(gz)
  assert_bytes_eq(result, data)
}

///|
/// F-INF-001 regression: a hand-built DEFLATE bit stream that emits one
/// fixed-Huffman LZ77 reference of length=3 / distance=5 followed by
/// end-of-block. Combined with a 5-byte dictionary, this drives `bt < dt_val`
/// AND `dt_val > end` simultaneously.
///
/// Before the fix, the dict branch wrote `buf[0..3]` from the dictionary,
/// advanced `bt` to `end = 3`, and then the LZ77 fall-through invoked
/// `blit_to(src_offset = 3 - 5 = -2)` and trapped. After the fix, the
/// `if bt < end` guard skips the LZ77 copy entirely because the dict branch
/// already produced all the requested bytes.
///
/// Bit stream layout (LSB-first within each byte, bit 0 of byte 0 first):
///   bit 0      = 1   (BFINAL)
///   bits 1..2  = 01  (BTYPE = fixed huffman, read as LSB-first value 1)
///   bits 3..9  = length code 257 = LSB-first 0000001
///                (canonical 7-bit fixed code 0000001 reversed)
///   bits 10..14 = distance code 4 = LSB-first 00100
///                (canonical 5-bit fixed code 00100 reversed)
///   bit 15     = 0   (1 distance extra bit, decodes to distance 5)
///   bits 16..22 = end-of-block code 256 = LSB-first 0000000
///   bit 23     = 0   (padding to byte boundary)
///
/// Packed bytes:
///   byte 0 = 0b00000011 = 0x03 (BFINAL + BTYPE + 5 LSBs of length code)
///   byte 1 = 0b00010010 = 0x12 (2 MSBs of length code + distance code 4 at bit 12)
///   byte 2 = 0b00000000 = 0x00 (distance extra bit + end-of-block + padding)
test "inflt/backref/dict_short_lookback_f_inf_001" {
  // Dictionary of 5 distinct bytes; the LZ77 reference of length 3 at
  // distance 5 maps to `dict[0..3]`.
  let dict : FixedArray[Byte] = [b'a', b'b', b'c', b'd', b'e']
  // Hand-crafted DEFLATE payload described above.
  let payload : FixedArray[Byte] = [b'\x03', b'\x12', b'\x00']
  let decompressed = inflate_sync(payload, opts={
    out: None,
    dictionary: Some(dict),
    max_output_size: default_max_output_size,
    max_input_size: default_max_input_size,
  })
  // Expected output: 3 bytes from the start of the dictionary.
  assert_eq(decompressed.length(), 3)
  assert_eq(decompressed[0], b'a')
  assert_eq(decompressed[1], b'b')
  assert_eq(decompressed[2], b'c')
}

///|
/// F-INF-001 companion: also exercise the `dt_val == 1` RLE path when the
/// reference starts in the dictionary region. Encodes length=4 / distance=1
/// from a 1-byte dictionary: the dict branch writes one byte, then the RLE
/// fall-through fills the remaining 3 bytes from `buf[bt-1]`.
///
/// Bit stream:
///   bit 0      = 1   (BFINAL)
///   bits 1..2  = 01  (BTYPE fixed)
///   bits 3..9  = length code 258 = LSB-first 0100000
///   bits 10..14 = distance code 0 = 00000  (distance 1, no extra bits)
///   bits 15..21 = end-of-block code 256 = 0000000
///   bits 22..23 = 00 (padding)
///
/// Packed bytes:
///   byte 0 = 0b00000011 = 0x03 (BFINAL + BTYPE + low 5 bits of length code)
///   byte 1 = 0b00000001 = 0x01 (high 2 bits of length code at bit 9 + distance code + padding)
///   byte 2 = 0b00000000 = 0x00 (end-of-block + padding)
test "inflt/backref/dict_rle_then_rle_path" {
  let dict : FixedArray[Byte] = [b'z']
  let payload : FixedArray[Byte] = [b'\x03', b'\x01', b'\x00']
  let decompressed = inflate_sync(payload, opts={
    out: None,
    dictionary: Some(dict),
    max_output_size: default_max_output_size,
    max_input_size: default_max_input_size,
  })
  // Expected output: 4 copies of 'z' (one from the dict, three from RLE fill).
  assert_eq(decompressed.length(), 4)
  for i in 0..<4 {
    assert_eq(decompressed[i], b'z')
  }
}

///|
/// F-INF-001 companion: round-trip with `dt_val < add` overlap path mixed
/// with a dict reference. Pattern starts inside the dict and continues via
/// overlapping doubling once `bt >= dt_val`.
test "inflt/backref/dict_overlap_then_doubling" {
  // 2-byte dictionary that, when the data starts with the same 2 bytes
  // and continues with the alternating pattern, the deflater emits a
  // dict-spanning back-reference plus overlapping copies.
  let dict : FixedArray[Byte] = [b'X', b'Y']
  let data_arr : FixedArray[Byte] = FixedArray::make(20, b'\x00')
  for i in 0..<20 {
    data_arr[i] = if i % 2 == 0 { b'X' } else { b'Y' }
  }
  let compressed = deflate_sync(data_arr, opts={
    level: 6,
    mem: 0,
    dictionary: Some(dict),
  })
  let decompressed = inflate_sync(compressed, opts={
    out: None,
    dictionary: Some(dict),
    max_output_size: default_max_output_size,
    max_input_size: default_max_input_size,
  })
  assert_bytes_eq(decompressed, data_arr)
}

///|
/// F-INF-002 regression: a dynamic-Huffman block whose HLIT field encodes
/// `h_lit = 287` (raw 30). RFC 1951 §3.2.7 caps the length/literal alphabet
/// at 286 symbols (sym 0..285); accepting larger HLIT would let a crafted
/// length tree decode symbols 286/287 into `fl[29]` / `fl[30]` — derived
/// freb values that are spec-meaningless. The fix rejects HLIT > 286
/// before allocating any tree.
///
/// Bit stream (LSB-first within byte):
///   bit 0      = 1   (BFINAL)
///   bits 1..2  = 01  (BTYPE = 2, dynamic huffman)
///   bits 3..7  = HLIT = 0b11110 (LSB-first 01111)  → h_lit = 30 + 257 = 287
///   bits 8..12 = HDIST = 0       → h_dist = 1 (don't-care)
///   bits 13..16 = HCLEN = 0      → ignored, parser raises before use
///
/// Packed bytes:
///   byte 0 = 0b11110101 = 0xF5
///   byte 1 = 0x00
///   byte 2 = 0x00 (must be present so the 14-bit header refill can complete)
test "inflt/dynamic_huffman/hlit_too_large_f_inf_002" {
  let payload : FixedArray[Byte] = [b'\xF5', b'\x00', b'\x00']
  let result = fzip_result(() => inflate_sync(payload))
  guard result is Err(FzipError(code~, ..)) else {
    fail("expected FzipError for HLIT > 286")
  }
  assert_eq(code, InvalidLengthLiteral)
}

///|
/// F-INF-003 regression: a dynamic-Huffman block whose HDIST field encodes
/// `h_dist = 31` (raw 30). RFC 1951 §3.2.7 caps the distance alphabet at 30
/// symbols (sym 0..29); accepting larger HDIST would let a crafted distance
/// tree decode symbol 30/31 into `fd[30]` / `fd[31]` — and `fd` only has
/// length 31, so `dsym = 31` traps with an out-of-bounds index. The fix
/// rejects `HDIST > 30` before allocating any tree.
///
/// Bit stream (LSB-first within byte):
///   bit 0      = 1   (BFINAL)
///   bits 1..2  = 01  (BTYPE = 2)
///   bits 3..7  = HLIT = 0       → h_lit = 257 (in-spec)
///   bits 8..12 = HDIST = 0b11110 → h_dist = 30 + 1 = 31
///   bits 13..16 = HCLEN = 0
///
/// Packed bytes:
///   byte 0 = 0b00000101 = 0x05  (BFINAL + BTYPE + HLIT=0)
///   byte 1 = 0b00011110 = 0x1E  (HDIST = 30 reversed + HCLEN low bits)
///   byte 2 = 0x00
test "inflt/dynamic_huffman/hdist_too_large_f_inf_003" {
  let payload : FixedArray[Byte] = [b'\x05', b'\x1E', b'\x00']
  let result = fzip_result(() => inflate_sync(payload))
  guard result is Err(FzipError(code~, ..)) else {
    fail("expected FzipError for HDIST > 30")
  }
  assert_eq(code, InvalidDistance)
}

///|
test "inflate position includes padding beyond the 256 MiB boundary" {
  let state = InflateState::new(2)
  state.pos = 2147483648L
  assert_eq(state.end_byte(), 268435456)
  state.pos += 1L
  assert_eq(state.end_byte(), 268435457)
}

///|
test "ensure_buf grows geometrically through the last half of the budget" {
  let buf = FixedArray::make(64, b'A')
  for cap in [100, 127, 128, 129] {
    let grown = ensure_buf(buf, 65, cap)
    assert_eq(grown.length(), cap.min(128))
    assert_eq(grown[63], b'A')
  }
}
