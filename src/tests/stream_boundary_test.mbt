///|
test "a single compressed chunk may also serve as the output buffer" {
  let source = FixedArray::make(20, b'A')
  let gz = @fzip.gzip_sync(source)
  assert_true(gz.length() >= source.length())
  let stream = @fzip.GunzipStream::new(opts={
    ..@fzip.GunzipOptions::default(),
    out: Some(gz),
  })
  let results : Array[FixedArray[Byte]] = []
  stream.ondata = Some(FlateStreamHandler((data, _) => results.push(data)))
  stream.push(gz, final_=true)
  assert_eq(results.length(), 1)
  assert_eq(results[0], source)
  // The first block expands over the header of the final stored block.
  let raw : FixedArray[Byte] = [0x72, 0x84, 1, 0x40, 0, 0, 0, 255, 255]
  let inflater = @fzip.InflateStream::new(opts={
    ..@fzip.InflateOptions::default(),
    out: Some(raw),
  })
  inflater.push(raw, final_=true)
  assert_eq(raw, FixedArray::make(9, b'A'))
}

///|
test "synchronous decoders protect aliased input and output buffers" {
  let source = FixedArray::make(20, b'A')
  // Raw DEFLATE: first block expands over the header of the final stored block.
  let raw : FixedArray[Byte] = [0x72, 0x84, 1, 0x40, 0, 0, 0, 255, 255]
  assert_eq(
    @fzip.inflate_sync(raw, opts={
      ..@fzip.InflateOptions::default(),
      out: Some(raw),
    }),
    FixedArray::make(9, b'A'),
  )
  // GZIP single-member (output overwrites compressed body and CRC/ISIZE footer).
  let gz = @fzip.gzip_sync(source)
  assert_true(gz.length() >= source.length())
  assert_eq(
    @fzip.gunzip_sync(gz, opts={
      ..@fzip.GunzipOptions::default(),
      out: Some(gz),
    }),
    source,
  )
  // GZIP multi-member fallback with aliased output buffer.
  let part1 = @fzip.gzip_sync(@fzip.str_to_u8("hello "))
  let part2 = @fzip.gzip_sync(@fzip.str_to_u8("world"))
  let multi = FixedArray::make(part1.length() + part2.length(), b'\x00')
  part1.blit_to(multi, len=part1.length(), src_offset=0, dst_offset=0)
  part2.blit_to(
    multi,
    len=part2.length(),
    src_offset=0,
    dst_offset=part1.length(),
  )
  assert_eq(
    @fzip.gunzip_sync(multi, opts={
      ..@fzip.GunzipOptions::default(),
      out: Some(multi),
    }),
    @fzip.str_to_u8("hello world"),
  )
  // Zlib (output overwrites compressed body and Adler-32 footer).
  let zl_src = @fzip.str_to_u8("hi")
  let zl = @fzip.zlib_sync(zl_src)
  assert_true(zl.length() >= zl_src.length())
  assert_eq(
    @fzip.unzlib_sync(zl, opts={
      ..@fzip.UnzlibOptions::default(),
      out: Some(zl),
    }),
    zl_src,
  )
  // Auto-detecting decompress_sync across GZIP, Zlib, and raw DEFLATE.
  let gz2 = @fzip.gzip_sync(source)
  assert_eq(
    @fzip.decompress_sync(gz2, opts={
      ..@fzip.InflateOptions::default(),
      out: Some(gz2),
    }),
    source,
  )
  let zl2 = @fzip.zlib_sync(zl_src)
  assert_eq(
    @fzip.decompress_sync(zl2, opts={
      ..@fzip.InflateOptions::default(),
      out: Some(zl2),
    }),
    zl_src,
  )
  let raw2 : FixedArray[Byte] = [0x72, 0x84, 1, 0x40, 0, 0, 0, 255, 255]
  assert_eq(
    @fzip.decompress_sync(raw2, opts={
      ..@fzip.InflateOptions::default(),
      out: Some(raw2),
    }),
    FixedArray::make(9, b'A'),
  )
}

///|
test "Zlib input budgets include the full wrapper with or without DICTID" {
  let data = @fzip.str_to_u8("hello")
  for dictionary in [None, Some(@fzip.str_to_u8("hello dictionary"))] {
    let compressed = @fzip.zlib_sync(data, opts={
      ..@fzip.ZlibOptions::default(),
      dictionary,
    })
    let size = compressed.length()
    let exact = {
      ..@fzip.UnzlibOptions::default(),
      dictionary,
      max_input_size: size,
    }
    assert_eq(@fzip.unzlib_sync(compressed, opts=exact), data)
    let stream = @fzip.UnzlibStream::new(opts=exact)
    let output : Array[FixedArray[Byte]] = []
    stream.ondata = Some(FlateStreamHandler((d, _) => output.push(d)))
    stream.push(compressed, final_=true)
    assert_eq(output[0], data)
    let short = { ..exact, max_input_size: size - 1, }
    try @fzip.unzlib_sync(compressed, opts=short) catch {
      FzipError(code~, ..) => assert_eq(code, InvalidZipData)
    } noraise {
      _ => fail("synchronous decoder accepted excess input")
    }
    let limited = @fzip.UnzlibStream::new(opts=short)
    try limited.push(compressed, final_=true) catch {
      FzipError(code~, ..) => assert_eq(code, InvalidZipData)
    } noraise {
      _ => fail("stream decoder accepted excess input")
    }
  }
}
