///|
test "immutable checksum helpers use the exact view and fzip footer byte order" {
  let bytes = b"<123456789>"
  let digits = bytes[1:10]
  assert_eq(@fzip.crc32_bytes(digits), 0xCBF43926U)
  assert_eq(@fzip.adler32_bytes(digits), 0xDE011E09U)
  assert_eq(@fzip.crc32_bytes(bytes[2:2]), 0U)
  assert_eq(@fzip.adler32_bytes(bytes[2:2]), 0x01000000U)
}
