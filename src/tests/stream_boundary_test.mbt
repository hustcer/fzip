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
