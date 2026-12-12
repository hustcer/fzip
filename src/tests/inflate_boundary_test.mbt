///|
/// Run explicitly with moon test src/tests/inflate_boundary_test.mbt --include-skipped --target native --release
/// to keep the default multi-backend suite below the memory cost of these fixtures.
#skip
test "256 MiB RLE and periodic inputs round-trip without a stored block overflow" {
  let size = 256 * 1024 * 1024
  let raw = FixedArray::make(size, b'A')
  let out = FixedArray::make(size, b'\x00')
  let opts = {
    ..@fzip.InflateOptions::default(),
    max_output_size: size,
    out: Some(out),
  }
  for (period, level) in [(1, 6), (64, 6), (256, 0)] {
    if period > 1 {
      for i in 0..<size {
        raw[i] = (i % period).to_byte()
      }
    }
    let compressed = @fzip.deflate_sync(raw, opts={
      ..@fzip.DeflateOptions::default(),
      level,
    })
    assert_true(@fzip.inflate_sync(compressed, opts~) == raw)
  }
}

///|
test "fixed output respects max_output_size for stored, literal and match writes" {
  let raw = @fzip.str_to_u8("xy")
  let repeated = FixedArray::make(20, b'A')
  let stored = @fzip.deflate_sync(raw, opts={
    ..@fzip.DeflateOptions::default(),
    level: 0,
  })
  for
    pair in [
      (stored, raw),
      (@fzip.deflate_sync(raw), raw),
      (@fzip.deflate_sync(repeated), repeated),
    ] {
    let (data, expected) = pair
    let out = FixedArray::make(expected.length(), b'!')
    let opts = {
      ..@fzip.InflateOptions::default(),
      out: Some(out),
      max_output_size: expected.length() - 1,
    }
    try @fzip.inflate_sync(data, opts~) catch {
      FzipError(code~, ..) => assert_eq(code, InvalidZipData)
    } noraise {
      _ => fail("output exceeded max_output_size")
    }
    assert_eq(out[expected.length() - 1], b'!')
    assert_eq(
      @fzip.inflate_sync(data, opts={
        ..opts,
        max_output_size: expected.length(),
      }),
      expected,
    )
  }
}

///|
test "dynamic code-length trees must be complete even when no unused code is read" {
  // Symbols 1 and 18 have length 2 in the malformed tree, 1 in the valid tree.
  let incomplete : FixedArray[Byte] = [
    5, 192, 1, 1, 0, 0, 0, 0, 32, 255, 174, 1,
  ]
  let complete : FixedArray[Byte] = [
    5, 192, 1, 5, 0, 0, 0, 0, 160, 255, 175, 11,
  ]
  try @fzip.inflate_sync(incomplete) catch {
    FzipError(code~, ..) => assert_eq(code, InvalidLengthLiteral)
  } noraise {
    _ => fail("expected an incomplete code-length tree to fail")
  }
  assert_eq(@fzip.inflate_sync(complete).length(), 0)
}
