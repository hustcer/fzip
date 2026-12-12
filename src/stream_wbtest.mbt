///|
test "DeflateStream - basic usage" {
  let stream = DeflateStream::new()
  let output : Array[FixedArray[Byte]] = []
  stream.ondata = Some(FlateStreamHandler((data, _) => output.push(data)))
  let data1 : FixedArray[Byte] = [1, 2, 3, 4, 5]
  let data2 : FixedArray[Byte] = [6, 7, 8, 9, 10]
  stream.push(data1, final_=false)
  stream.push(data2, final_=true)
  assert_true(output.length() > 0)
}

///|
test "InflateStream - basic usage" {
  let data : FixedArray[Byte] = [1, 2, 3, 4, 5]
  let compressed = deflate_sync(data)
  let stream = InflateStream::new()
  let output : Array[FixedArray[Byte]] = []
  stream.ondata = Some(FlateStreamHandler((data, _) => output.push(data)))
  stream.push(compressed, final_=true)
  assert_true(output.length() > 0)
  let result = output[0]
  assert_eq(result.length(), 5)
}

///|
test "GzipStream - basic usage" {
  let stream = GzipStream::new()
  let output : Array[FixedArray[Byte]] = []
  stream.ondata = Some(FlateStreamHandler((data, _) => output.push(data)))
  let data : FixedArray[Byte] = [1, 2, 3]
  stream.push(data, final_=true)
  assert_true(output.length() > 0)
}

///|
test "GunzipStream - basic usage" {
  let data : FixedArray[Byte] = [1, 2, 3]
  let compressed = gzip_sync(data)
  let stream = GunzipStream::new()
  let output : Array[FixedArray[Byte]] = []
  stream.ondata = Some(FlateStreamHandler((data, _) => output.push(data)))
  stream.push(compressed, final_=true)
  assert_true(output.length() > 0)
}

///|
test "ZlibStream - basic usage" {
  let stream = ZlibStream::new()
  let output : Array[FixedArray[Byte]] = []
  stream.ondata = Some(FlateStreamHandler((data, _) => output.push(data)))
  let data : FixedArray[Byte] = [1, 2, 3]
  stream.push(data, final_=true)
  assert_true(output.length() > 0)
}

///|
test "UnzlibStream - basic usage" {
  let data : FixedArray[Byte] = [1, 2, 3]
  let compressed = zlib_sync(data)
  let stream = UnzlibStream::new()
  let output : Array[FixedArray[Byte]] = []
  stream.ondata = Some(FlateStreamHandler((data, _) => output.push(data)))
  stream.push(compressed, final_=true)
  assert_true(output.length() > 0)
}

///|
test "DecompressStream - basic usage" {
  let data : FixedArray[Byte] = [1, 2, 3]
  let compressed = gzip_sync(data)
  let stream = DecompressStream::new()
  let output : Array[FixedArray[Byte]] = []
  stream.ondata = Some(FlateStreamHandler((data, _) => output.push(data)))
  stream.push(compressed, final_=true)
  assert_true(output.length() > 0)
}

///|
test "decompression streams clear buffered chunks on error and recover" {
  let payload = str_to_u8("recovered")
  // InflateStream
  let inf = InflateStream::new()
  let inf_out : Array[FixedArray[Byte]] = []
  inf.ondata = Some(FlateStreamHandler((d, _) => inf_out.push(d)))
  let bad_inf = fzip_result(() => inf.push([b'\xFF', b'\xFF'], final_=true))
  assert_true(bad_inf is Err(FzipError(code=InvalidBlockType, ..)))
  inf.push(deflate_sync(payload), final_=true)
  assert_eq(inf_out.length(), 1)
  assert_eq(str_from_u8(inf_out[0]), "recovered")
  // GunzipStream
  let gz = GunzipStream::new()
  let gz_out : Array[FixedArray[Byte]] = []
  gz.ondata = Some(FlateStreamHandler((d, _) => gz_out.push(d)))
  let bad_gz = fzip_result(() => gz.push([b'\x00', b'\x01'], final_=true))
  assert_true(bad_gz is Err(FzipError(code=InvalidHeader, ..)))
  gz.push(gzip_sync(payload), final_=true)
  assert_eq(gz_out.length(), 1)
  assert_eq(str_from_u8(gz_out[0]), "recovered")
  // UnzlibStream
  let uz = UnzlibStream::new()
  let uz_out : Array[FixedArray[Byte]] = []
  uz.ondata = Some(FlateStreamHandler((d, _) => uz_out.push(d)))
  let bad_uz = fzip_result(() => uz.push([b'\x00', b'\x01'], final_=true))
  assert_true(bad_uz is Err(FzipError(code=InvalidHeader, ..)))
  uz.push(zlib_sync(payload), final_=true)
  assert_eq(uz_out.length(), 1)
  assert_eq(str_from_u8(uz_out[0]), "recovered")
  // DecompressStream
  let dec = DecompressStream::new()
  let dec_out : Array[FixedArray[Byte]] = []
  dec.ondata = Some(FlateStreamHandler((d, _) => dec_out.push(d)))
  let bad_dec = fzip_result(() => dec.push([b'\xFF'], final_=true))
  assert_true(bad_dec is Err(FzipError(code=InvalidBlockType, ..)))
  dec.push(gzip_sync(payload), final_=true)
  assert_eq(dec_out.length(), 1)
  assert_eq(str_from_u8(dec_out[0]), "recovered")
}

///|
test "decompression streams enforce max_input_size before merging chunks" {
  let stream = InflateStream::new(opts={
    ..InflateOptions::default(),
    max_input_size: 4,
  })
  stream.push([b'\x01', b'\x02', b'\x03'], final_=false)
  let res = fzip_result(() => stream.push([b'\x04', b'\x05'], final_=true))
  guard res is Err(FzipError(code=InvalidZipData, message~)) else {
    fail("expected InvalidZipData when merged chunks exceed max_input_size")
  }
  assert_true(message.contains("max_input_size"))
  // Buffer must be cleared even after size-limit failure
  assert_eq(stream.chunks.length(), 0)
}

///|
test "concat_chunks and concat_chunks_checked single-chunk zero-copy fast path" {
  let single : FixedArray[Byte] = [b'\x01', b'\x02', b'\x03', b'\x04']
  let merged = concat_chunks([single])
  assert_true(physical_equal(merged, single))
  let checked = concat_chunks_checked([single], 4)
  assert_true(physical_equal(checked, single))
  let oversized = fzip_result(() => concat_chunks_checked([single], 3))
  guard oversized is Err(FzipError(code=InvalidZipData, message~)) else {
    fail("expected InvalidZipData when single chunk exceeds max_input_size")
  }
  assert_true(message.contains("max_input_size"))
}

///|
test "detach_aliased_input copies aliased buffers only" {
  let input : FixedArray[Byte] = [1, 2, 3]
  let other = input.copy()
  let same = detach_aliased_input(input, Some(input))
  assert_false(physical_equal(same, input))
  assert_eq(same, input)
  let distinct = detach_aliased_input(input, Some(other))
  assert_true(physical_equal(distinct, input))
  let none_out = detach_aliased_input(input, None)
  assert_true(physical_equal(none_out, input))
}
