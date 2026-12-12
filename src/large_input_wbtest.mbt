///|
/// Run with moon test src/large_input_wbtest.mbt --include-skipped --target native --release
#skip
test "a small DEFLATE entry beyond a 256 MiB ZIP prefix can be extracted" {
  let raw = str_to_u8("archive")
  let compact = zip_sync([("a", raw)])
  let prefix = 256 * 1024 * 1024
  let zip = FixedArray::make(prefix + compact.length(), b'\x00')
  compact.blit_to(zip, len=compact.length(), dst_offset=prefix)
  // Relocate the central directory and the local header it points to.
  let eocd = zip.length() - 22
  let central = prefix + b4(zip, eocd + 16).reinterpret_as_int()
  w4(zip, eocd + 16, central.reinterpret_as_uint())
  w4(zip, central + 42, prefix.reinterpret_as_uint())
  assert_eq(unzip_list(zip).length(), 1)
  assert_eq(unzip_sync(zip, opts={ verify_checksum: true, })[0].1, raw)
}
