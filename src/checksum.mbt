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
/// Slice-by-4 CRC-32 table 1 (one extra CRC step from crct)
let crct1 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
/// Slice-by-4 CRC-32 table 2 (two extra CRC steps from crct)
let crct2 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct1[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
/// Slice-by-4 CRC-32 table 3 (three extra CRC steps from crct)
let crct3 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct2[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
/// Slice-by-8 CRC-32 table 4 (four extra CRC steps from crct)
let crct4 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct3[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
/// Slice-by-8 CRC-32 table 5 (five extra CRC steps from crct)
let crct5 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct4[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
/// Slice-by-8 CRC-32 table 6 (six extra CRC steps from crct)
let crct6 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct5[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
/// Slice-by-8 CRC-32 table 7 (seven extra CRC steps from crct)
let crct7 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct6[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
/// Slice-by-16 CRC-32 tables 8..15 (each adds one more CRC step).
/// Extending the slice-by-8 ladder to 16 bytes/iteration halves the loop trip
/// count for large buffers.
let crct8 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct7[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
let crct9 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct8[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
let crct10 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct9[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
let crct11 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct10[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
let crct12 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct11[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
let crct13 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct12[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
let crct14 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct13[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
let crct15 : FixedArray[UInt32] = {
  let t : FixedArray[UInt32] = FixedArray::make(256, 0U)
  for i in 0..<256 {
    let c = crct14[i]
    t[i] = crct[(c & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
  }
  t
}

///|
/// Update an internal CRC-32 state over a byte range using Slice-by-16,
/// falling back to Slice-by-8 then a byte loop for the tail.
fn crc32_update_range(
  crc : UInt32,
  data : FixedArray[Byte],
  offset : Int32,
  len : Int32,
) -> UInt32 {
  let end = offset + len
  let mut c = crc
  let mut i = offset
  while i + 15 < end {
    c = c ^
      (
        data[i].to_uint() |
        (data[i + 1].to_uint() << 8) |
        (data[i + 2].to_uint() << 16) |
        (data[i + 3].to_uint() << 24)
      )
    let d = data[i + 4].to_uint() |
      (data[i + 5].to_uint() << 8) |
      (data[i + 6].to_uint() << 16) |
      (data[i + 7].to_uint() << 24)
    c = crct15[(c & 0xFFU).reinterpret_as_int()] ^
      crct14[((c >> 8) & 0xFFU).reinterpret_as_int()] ^
      crct13[((c >> 16) & 0xFFU).reinterpret_as_int()] ^
      crct12[(c >> 24).reinterpret_as_int()] ^
      crct11[(d & 0xFFU).reinterpret_as_int()] ^
      crct10[((d >> 8) & 0xFFU).reinterpret_as_int()] ^
      crct9[((d >> 16) & 0xFFU).reinterpret_as_int()] ^
      crct8[(d >> 24).reinterpret_as_int()] ^
      crct7[data[i + 8].to_int()] ^
      crct6[data[i + 9].to_int()] ^
      crct5[data[i + 10].to_int()] ^
      crct4[data[i + 11].to_int()] ^
      crct3[data[i + 12].to_int()] ^
      crct2[data[i + 13].to_int()] ^
      crct1[data[i + 14].to_int()] ^
      crct[data[i + 15].to_int()]
    i += 16
  }
  while i + 7 < end {
    c = c ^
      (
        data[i].to_uint() |
        (data[i + 1].to_uint() << 8) |
        (data[i + 2].to_uint() << 16) |
        (data[i + 3].to_uint() << 24)
      )
    c = crct7[(c & 0xFFU).reinterpret_as_int()] ^
      crct6[((c >> 8) & 0xFFU).reinterpret_as_int()] ^
      crct5[((c >> 16) & 0xFFU).reinterpret_as_int()] ^
      crct4[(c >> 24).reinterpret_as_int()] ^
      crct3[data[i + 4].to_int()] ^
      crct2[data[i + 5].to_int()] ^
      crct1[data[i + 6].to_int()] ^
      crct[data[i + 7].to_int()]
    i += 8
  }
  while i < end {
    c = crct[((c ^ data[i].to_uint()) & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
    i += 1
  }
  c
}

///|
/// Update an internal CRC-32 state over an immutable `BytesView` using
/// Slice-by-16, falling back to Slice-by-8 then a byte loop for the tail.
fn crc32_update_bytes_view(crc : UInt32, data : BytesView) -> UInt32 {
  let end = data.length()
  let mut c = crc
  let mut i = 0
  while i + 15 < end {
    c = c ^
      (
        data[i].to_uint() |
        (data[i + 1].to_uint() << 8) |
        (data[i + 2].to_uint() << 16) |
        (data[i + 3].to_uint() << 24)
      )
    let d = data[i + 4].to_uint() |
      (data[i + 5].to_uint() << 8) |
      (data[i + 6].to_uint() << 16) |
      (data[i + 7].to_uint() << 24)
    c = crct15[(c & 0xFFU).reinterpret_as_int()] ^
      crct14[((c >> 8) & 0xFFU).reinterpret_as_int()] ^
      crct13[((c >> 16) & 0xFFU).reinterpret_as_int()] ^
      crct12[(c >> 24).reinterpret_as_int()] ^
      crct11[(d & 0xFFU).reinterpret_as_int()] ^
      crct10[((d >> 8) & 0xFFU).reinterpret_as_int()] ^
      crct9[((d >> 16) & 0xFFU).reinterpret_as_int()] ^
      crct8[(d >> 24).reinterpret_as_int()] ^
      crct7[data[i + 8].to_int()] ^
      crct6[data[i + 9].to_int()] ^
      crct5[data[i + 10].to_int()] ^
      crct4[data[i + 11].to_int()] ^
      crct3[data[i + 12].to_int()] ^
      crct2[data[i + 13].to_int()] ^
      crct1[data[i + 14].to_int()] ^
      crct[data[i + 15].to_int()]
    i += 16
  }
  while i + 7 < end {
    c = c ^
      (
        data[i].to_uint() |
        (data[i + 1].to_uint() << 8) |
        (data[i + 2].to_uint() << 16) |
        (data[i + 3].to_uint() << 24)
      )
    c = crct7[(c & 0xFFU).reinterpret_as_int()] ^
      crct6[((c >> 8) & 0xFFU).reinterpret_as_int()] ^
      crct5[((c >> 16) & 0xFFU).reinterpret_as_int()] ^
      crct4[(c >> 24).reinterpret_as_int()] ^
      crct3[data[i + 4].to_int()] ^
      crct2[data[i + 5].to_int()] ^
      crct1[data[i + 6].to_int()] ^
      crct[data[i + 7].to_int()]
    i += 8
  }
  while i < end {
    c = crct[((c ^ data[i].to_uint()) & 0xFFU).reinterpret_as_int()] ^ (c >> 8)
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
pub fn crc32_bytes(data : BytesView) -> UInt32 {
  crc32_update_bytes_view(0xFFFFFFFFU, data) ^ 0xFFFFFFFFU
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
/// Feed data into the CRC-32 state (Slice-by-8)
fn CRC32State::push(self : CRC32State, data : FixedArray[Byte]) -> Unit {
  self.c = crc32_update_range(self.c, data, 0, data.length())
}

///|
/// Feed partial data into the CRC-32 state (Slice-by-8)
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
/// Compute the Adler-32 checksum of `data`.
///
/// The returned `UInt` uses fzip's little-endian footer representation, so it
/// matches the value read from Zlib streams by fzip's byte readers.
pub fn adler32(data : FixedArray[Byte]) -> UInt32 {
  let mut a : UInt32 = 1U
  let mut b : UInt32 = 0U
  let l = data.length()
  let mut i = 0
  while i < l {
    let e = if i + 2655 < l { i + 2655 } else { l }
    while i + 7 < e {
      let b0 = data[i].to_uint()
      let b1 = data[i + 1].to_uint()
      let b2 = data[i + 2].to_uint()
      let b3 = data[i + 3].to_uint()
      let b4 = data[i + 4].to_uint()
      let b5 = data[i + 5].to_uint()
      let b6 = data[i + 6].to_uint()
      let b7 = data[i + 7].to_uint()
      a = a + b0
      b = b + a
      a = a + b1
      b = b + a
      a = a + b2
      b = b + a
      a = a + b3
      b = b + a
      a = a + b4
      b = b + a
      a = a + b5
      b = b + a
      a = a + b6
      b = b + a
      a = a + b7
      b = b + a
      i += 8
    }
    while i < e {
      a = a + data[i].to_uint()
      b = b + a
      i += 1
    }
    a = (a & 65535U) + 15U * (a >> 16)
    b = (b & 65535U) + 15U * (b >> 16)
  }
  a = a % 65521U
  b = b % 65521U
  ((a & 0xFFU) << 24) | ((a & 0xFF00U) << 8) | ((b & 0xFFU) << 8) | (b >> 8)
}

///|
/// Compute the Adler-32 checksum of immutable bytes (`Bytes` or `BytesView`)
/// without allocating an intermediate `FixedArray[Byte]`.
///
/// The returned `UInt32` uses fzip's little-endian footer representation, so it
/// matches the value read from Zlib streams by fzip's byte readers.
pub fn adler32_bytes(data : BytesView) -> UInt32 {
  let mut a : UInt32 = 1U
  let mut b : UInt32 = 0U
  let l = data.length()
  let mut i = 0
  while i < l {
    let e = if i + 2655 < l { i + 2655 } else { l }
    while i + 7 < e {
      let b0 = data[i].to_uint()
      let b1 = data[i + 1].to_uint()
      let b2 = data[i + 2].to_uint()
      let b3 = data[i + 3].to_uint()
      let b4 = data[i + 4].to_uint()
      let b5 = data[i + 5].to_uint()
      let b6 = data[i + 6].to_uint()
      let b7 = data[i + 7].to_uint()
      a = a + b0
      b = b + a
      a = a + b1
      b = b + a
      a = a + b2
      b = b + a
      a = a + b3
      b = b + a
      a = a + b4
      b = b + a
      a = a + b5
      b = b + a
      a = a + b6
      b = b + a
      a = a + b7
      b = b + a
      i += 8
    }
    while i < e {
      a = a + data[i].to_uint()
      b = b + a
      i += 1
    }
    a = (a & 65535U) + 15U * (a >> 16)
    b = (b & 65535U) + 15U * (b >> 16)
  }
  a = a % 65521U
  b = b % 65521U
  ((a & 0xFFU) << 24) | ((a & 0xFF00U) << 8) | ((b & 0xFFU) << 8) | (b >> 8)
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
  let mut n = self.a
  let mut m = self.b
  let l = data.length()
  let mut i = 0
  while i < l {
    let e = if i + 2655 < l { i + 2655 } else { l }
    while i + 7 < e {
      let b0 = data[i].to_uint()
      let b1 = data[i + 1].to_uint()
      let b2 = data[i + 2].to_uint()
      let b3 = data[i + 3].to_uint()
      let b4 = data[i + 4].to_uint()
      let b5 = data[i + 5].to_uint()
      let b6 = data[i + 6].to_uint()
      let b7 = data[i + 7].to_uint()
      n = n + b0
      m = m + n
      n = n + b1
      m = m + n
      n = n + b2
      m = m + n
      n = n + b3
      m = m + n
      n = n + b4
      m = m + n
      n = n + b5
      m = m + n
      n = n + b6
      m = m + n
      n = n + b7
      m = m + n
      i += 8
    }
    while i < e {
      n = n + data[i].to_uint()
      m = m + n
      i += 1
    }
    n = (n & 65535U) + 15U * (n >> 16)
    m = (m & 65535U) + 15U * (m >> 16)
  }
  self.a = n
  self.b = m
}

///|
/// Feed partial data into the Adler-32 state (offset and length)
fn AdlerState::push_range(
  self : AdlerState,
  data : FixedArray[Byte],
  offset : Int32,
  len : Int32,
) -> Unit {
  let mut n = self.a
  let mut m = self.b
  let end = offset + len
  let mut i = offset
  while i < end {
    let e = if i + 2655 < end { i + 2655 } else { end }
    while i + 7 < e {
      let b0 = data[i].to_uint()
      let b1 = data[i + 1].to_uint()
      let b2 = data[i + 2].to_uint()
      let b3 = data[i + 3].to_uint()
      let b4 = data[i + 4].to_uint()
      let b5 = data[i + 5].to_uint()
      let b6 = data[i + 6].to_uint()
      let b7 = data[i + 7].to_uint()
      n = n + b0
      m = m + n
      n = n + b1
      m = m + n
      n = n + b2
      m = m + n
      n = n + b3
      m = m + n
      n = n + b4
      m = m + n
      n = n + b5
      m = m + n
      n = n + b6
      m = m + n
      n = n + b7
      m = m + n
      i += 8
    }
    while i < e {
      n = n + data[i].to_uint()
      m = m + n
      i += 1
    }
    n = (n & 65535U) + 15U * (n >> 16)
    m = (m & 65535U) + 15U * (m >> 16)
  }
  self.a = n
  self.b = m
}

///|
/// Get the final Adler-32 value
fn AdlerState::digest(self : AdlerState) -> UInt32 {
  let a = self.a % 65521U
  let b = self.b % 65521U
  ((a & 0xFFU) << 24) | ((a & 0xFF00U) << 8) | ((b & 0xFFU) << 8) | (b >> 8)
}
