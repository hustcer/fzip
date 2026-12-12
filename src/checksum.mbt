///|
/// CRC-32 lookup table (generated from polynomial 0xEDB88320)
let crct : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let mut c = i.reinterpret_as_uint()
    for _k in 0..<8 {
      c = if (c & 1U) != 0U { 0xEDB88320U ^ (c >> 1) } else { c >> 1 }
    }
    t[i] = c
  }
  t
}

///|
/// Advance each entry by one zero byte to build the next Slice-by-16 table.
fn next_crc_table(previous : FixedArray[UInt32]) -> FixedArray[UInt32] {
  FixedArray::makei(256, i => {
    let c = previous[i]
    crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  })
}

///|
let crct1 : FixedArray[UInt32] = next_crc_table(crct)

///|
let crct2 : FixedArray[UInt32] = next_crc_table(crct1)

///|
let crct3 : FixedArray[UInt32] = next_crc_table(crct2)

///|
let crct4 : FixedArray[UInt32] = next_crc_table(crct3)

///|
let crct5 : FixedArray[UInt32] = next_crc_table(crct4)

///|
let crct6 : FixedArray[UInt32] = next_crc_table(crct5)

///|
let crct7 : FixedArray[UInt32] = next_crc_table(crct6)

///|
let crct8 : FixedArray[UInt32] = next_crc_table(crct7)

///|
let crct9 : FixedArray[UInt32] = next_crc_table(crct8)

///|
let crct10 : FixedArray[UInt32] = next_crc_table(crct9)

///|
let crct11 : FixedArray[UInt32] = next_crc_table(crct10)

///|
let crct12 : FixedArray[UInt32] = next_crc_table(crct11)

///|
let crct13 : FixedArray[UInt32] = next_crc_table(crct12)

///|
let crct14 : FixedArray[UInt32] = next_crc_table(crct13)

///|
let crct15 : FixedArray[UInt32] = next_crc_table(crct14)

///|
/// Static dispatch keeps both checksum loops specialized for each input type.
priv trait ChecksumInput {
  fn byte_at(Self, Int32) -> Byte
}

///|
impl ChecksumInput for FixedArray[Byte] with fn byte_at(self, i) {
  self[i]
}

///|
impl ChecksumInput for Bytes with fn byte_at(self, i) {
  self[i]
}

///|
/// Update an internal CRC-32 state over a byte range using Slice-by-16,
/// falling back to Slice-by-8 then a byte loop for the tail.
fn[T : ChecksumInput] crc32_update_range(
  crc : UInt32,
  data : T,
  offset : Int32,
  len : Int32,
) -> UInt32 {
  let end = offset + len
  let mut c = crc
  let mut i = offset
  while i <= end - 16 {
    c = c ^
      (
        data.byte_at(i).to_uint() |
        (data.byte_at(i + 1).to_uint() << 8) |
        (data.byte_at(i + 2).to_uint() << 16) |
        (data.byte_at(i + 3).to_uint() << 24)
      )
    let d = data.byte_at(i + 4).to_uint() |
      (data.byte_at(i + 5).to_uint() << 8) |
      (data.byte_at(i + 6).to_uint() << 16) |
      (data.byte_at(i + 7).to_uint() << 24)
    c = crct15[(c & 0xFFU).reinterpret_as_int()] ^
      crct14[((c >> 8) & 0xFFU).reinterpret_as_int()] ^
      crct13[((c >> 16) & 0xFFU).reinterpret_as_int()] ^
      crct12[(c >> 24).reinterpret_as_int()] ^
      crct11[(d & 0xFFU).reinterpret_as_int()] ^
      crct10[((d >> 8) & 0xFFU).reinterpret_as_int()] ^
      crct9[((d >> 16) & 0xFFU).reinterpret_as_int()] ^
      crct8[(d >> 24).reinterpret_as_int()] ^
      crct7[data.byte_at(i + 8).to_int()] ^
      crct6[data.byte_at(i + 9).to_int()] ^
      crct5[data.byte_at(i + 10).to_int()] ^
      crct4[data.byte_at(i + 11).to_int()] ^
      crct3[data.byte_at(i + 12).to_int()] ^
      crct2[data.byte_at(i + 13).to_int()] ^
      crct1[data.byte_at(i + 14).to_int()] ^
      crct[data.byte_at(i + 15).to_int()]
    i += 16
  }
  while i <= end - 8 {
    c = c ^
      (
        data.byte_at(i).to_uint() |
        (data.byte_at(i + 1).to_uint() << 8) |
        (data.byte_at(i + 2).to_uint() << 16) |
        (data.byte_at(i + 3).to_uint() << 24)
      )
    c = crct7[(c & 0xFFU).reinterpret_as_int()] ^
      crct6[((c >> 8) & 0xFFU).reinterpret_as_int()] ^
      crct5[((c >> 16) & 0xFFU).reinterpret_as_int()] ^
      crct4[(c >> 24).reinterpret_as_int()] ^
      crct3[data.byte_at(i + 4).to_int()] ^
      crct2[data.byte_at(i + 5).to_int()] ^
      crct1[data.byte_at(i + 6).to_int()] ^
      crct[data.byte_at(i + 7).to_int()]
    i += 8
  }
  while i < end {
    c = crct[((c ^ data.byte_at(i).to_uint()) & 0xFFU).reinterpret_as_int()] ^
      (c >> 8)
    i += 1
  }
  c
}

///|
/// Compute the CRC-32 checksum of `data`.
///
/// The returned value uses the standard reflected CRC-32 polynomial
/// `0xEDB88320`, matching the checksum stored in GZIP and ZIP records.
pub fn crc32(data : FixedArray[Byte]) -> UInt32 {
  crc32_update_range(0xFFFFFFFFU, data, 0, data.length()) ^ 0xFFFFFFFFU
}

///|
/// Compute the CRC-32 checksum of immutable bytes (`Bytes` or `BytesView`)
/// without allocating an intermediate `FixedArray[Byte]`.
///
/// The returned value uses the standard reflected CRC-32 polynomial
/// `0xEDB88320`, matching the checksum stored in GZIP and ZIP records.
///
/// ```mbt check
/// test {
///   let bytes = b"_123456789_"
///   assert_eq(@fzip.crc32_bytes(bytes[1:10]), 0xCBF43926U)
/// }
/// ```
pub fn crc32_bytes(data : BytesView) -> UInt32 {
  crc32_update_range(
    0xFFFFFFFFU,
    data.data(),
    data.start_offset(),
    data.length(),
  ) ^
  0xFFFFFFFFU
}

///|
/// Incremental CRC-32 state
priv struct CRC32State {
  mut c : UInt32
}

///|
fn CRC32State::new() -> CRC32State {
  { c: 0xFFFFFFFFU, }
}

///|
/// Feed data into the CRC-32 state (Slice-by-16)
fn CRC32State::push(self : CRC32State, data : FixedArray[Byte]) -> Unit {
  self.c = crc32_update_range(self.c, data, 0, data.length())
}

///|
/// Feed partial data into the CRC-32 state (Slice-by-16)
fn CRC32State::push_range(
  self : CRC32State,
  data : FixedArray[Byte],
  offset : Int32,
  len : Int32,
) -> Unit {
  self.c = crc32_update_range(self.c, data, offset, len)
}

///|
/// Get the final CRC-32 value
fn CRC32State::digest(self : CRC32State) -> UInt32 {
  self.c ^ 0xFFFFFFFFU
}

///|
/// Update an internal Adler-32 `(a, b)` state over a byte range.
fn[T : ChecksumInput] adler32_update_range(
  a : UInt32,
  b : UInt32,
  data : T,
  offset : Int32,
  len : Int32,
) -> (UInt32, UInt32) {
  let mut n = a
  let mut m = b
  let end = offset + len
  let mut i = offset
  while i < end {
    let e = if i < end - 2655 { i + 2655 } else { end }
    // Each byte in an eight-byte group contributes to the running sum
    // for the remaining positions in that group. Apply the weights once
    // per chunk, keeping the eight accumulators independent.
    let mut prefix = 0U
    let mut s0 = 0U
    let mut s1 = 0U
    let mut s2 = 0U
    let mut s3 = 0U
    let mut s4 = 0U
    let mut s5 = 0U
    let mut s6 = 0U
    let mut s7 = 0U
    while i <= e - 8 {
      let b0 = data.byte_at(i).to_uint()
      let b1 = data.byte_at(i + 1).to_uint()
      let b2 = data.byte_at(i + 2).to_uint()
      let b3 = data.byte_at(i + 3).to_uint()
      let b4 = data.byte_at(i + 4).to_uint()
      let b5 = data.byte_at(i + 5).to_uint()
      let b6 = data.byte_at(i + 6).to_uint()
      let b7 = data.byte_at(i + 7).to_uint()
      prefix += n
      s0 += b0
      s1 += b1
      s2 += b2
      s3 += b3
      s4 += b4
      s5 += b5
      s6 += b6
      s7 += b7
      n += b0 + b1 + b2 + b3 + b4 + b5 + b6 + b7
      i += 8
    }
    m += 8U * (prefix + s0) +
      7U * s1 +
      6U * s2 +
      5U * s3 +
      4U * s4 +
      3U * s5 +
      2U * s6 +
      s7
    while i < e {
      n = n + data.byte_at(i).to_uint()
      m = m + n
      i += 1
    }
    n = (n & 65535U) + 15U * (n >> 16)
    m = (m & 65535U) + 15U * (m >> 16)
  }
  (n, m)
}

///|
/// Finalize an internal Adler-32 `(a, b)` state into fzip's little-endian footer representation.
fn adler32_finalize(a : UInt32, b : UInt32) -> UInt32 {
  let a = a % 65521U
  let b = b % 65521U
  ((a & 0xFFU) << 24) | ((a & 0xFF00U) << 8) | ((b & 0xFFU) << 8) | (b >> 8)
}

///|
/// Compute the Adler-32 checksum of `data`.
///
/// The returned `UInt` uses fzip's little-endian footer representation, so it
/// matches the value read from Zlib streams by fzip's byte readers.
pub fn adler32(data : FixedArray[Byte]) -> UInt32 {
  let (a, b) = adler32_update_range(1U, 0U, data, 0, data.length())
  adler32_finalize(a, b)
}

///|
/// Compute the Adler-32 checksum of immutable bytes (`Bytes` or `BytesView`)
/// without allocating an intermediate `FixedArray[Byte]`.
///
/// The returned `UInt32` uses fzip's little-endian footer representation, so it
/// matches the value read from Zlib streams by fzip's byte readers.
///
/// ```mbt check
/// test {
///   assert_eq(@fzip.adler32_bytes(b"123456789"), 0xDE011E09U)
/// }
/// ```
pub fn adler32_bytes(data : BytesView) -> UInt32 {
  let (a, b) = adler32_update_range(
    1U,
    0U,
    data.data(),
    data.start_offset(),
    data.length(),
  )
  adler32_finalize(a, b)
}

///|
/// Incremental Adler-32 state
priv struct AdlerState {
  mut a : UInt32
  mut b : UInt32
}

///|
fn AdlerState::new() -> AdlerState {
  { a: 1U, b: 0U, }
}

///|
/// Feed data into the Adler-32 state
fn AdlerState::push(self : AdlerState, data : FixedArray[Byte]) -> Unit {
  let (a, b) = adler32_update_range(self.a, self.b, data, 0, data.length())
  self.a = a
  self.b = b
}

///|
/// Feed partial data into the Adler-32 state (offset and length)
fn AdlerState::push_range(
  self : AdlerState,
  data : FixedArray[Byte],
  offset : Int32,
  len : Int32,
) -> Unit {
  let (a, b) = adler32_update_range(self.a, self.b, data, offset, len)
  self.a = a
  self.b = b
}

///|
/// Get the final Adler-32 value
fn AdlerState::digest(self : AdlerState) -> UInt32 {
  adler32_finalize(self.a, self.b)
}
