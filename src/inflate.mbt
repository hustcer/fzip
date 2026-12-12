///|
/// Internal inflate state
priv struct InflateState {
  mut lm : FixedArray[Int32]? // length map
  mut dm : FixedArray[Int32]? // distance map
  mut lbt : Int32 // length bits
  mut dbt : Int32 // distance bits
  mut final_ : Int32 // final block flag
  mut pos : Int64 // absolute bit position, including the input prefix
  mut bt : Int32 // byte count (output position)
  i : Int32 // state info (0=streaming, 2=one-shot)
}

///|
fn InflateState::new(i : Int32) -> InflateState {
  { lm: None, dm: None, lbt: 0, dbt: 0, final_: 0, pos: 0L, bt: 0, i, }
}

///|
/// Byte just after the decoded stream, including padding in the last byte.
fn InflateState::end_byte(self : InflateState) -> Int32 {
  ((self.pos + 7L) >> 3).to_int()
}

///|
/// Choose an initial one-shot output buffer size.
fn initial_inflate_size(
  sl : Int32,
  max_output_size : Int32,
) -> Int32 raise FzipError {
  let max_safe = max_output_size / 3
  if sl > max_safe {
    raise fzip_err(InvalidZipData, msg="input too large for safe allocation")
  }
  let base = sl * 3
  if sl >= 512 && sl < 2048 {
    // Small inputs in this range are frequently highly compressible (runs,
    // periodic data, sparse buffers) and expand by well over 100x. fzip's
    // periodic encoder packs 100 KiB into ~700 bytes (~140x), so a smaller
    // multiplier would force a mid-decode realloc + buffer copy. Estimate
    // generously here (the buffer is trimmed to the exact length afterwards)
    // so these streams decode in a single allocation.
    let expanded = sl * 160
    if expanded > max_output_size {
      max_output_size
    } else {
      expanded
    }
  } else {
    base
  }
}

///|
/// Copy input bytes when a caller passes the same buffer as both input and `out`.
fn detach_aliased_input(
  data : FixedArray[Byte],
  out : FixedArray[Byte]?,
) -> FixedArray[Byte] {
  if out is Some(buf) && physical_equal(buf, data) {
    data.copy()
  } else {
    data
  }
}

///|
/// Core DEFLATE decompression with 32-bit bit buffer.
/// Instead of calling bits()/bits16() per read (each doing p/8 division +
/// 2-3 array accesses + boundary checks), we maintain a bit accumulator
/// (bbuf/bcnt) and refill from dat[bpos] only when needed. This reduces
/// array accesses from ~8-12 to ~3-4 per decoded symbol.
fn inflt(
  dat : FixedArray[Byte],
  st : InflateState,
  buf : FixedArray[Byte]?,
  dict : FixedArray[Byte]?,
  max_input_size : Int32,
  max_output_size : Int32,
  dat_off~ : Int32 = 0,
  dat_end~ : Int32 = dat.length(),
  crc_state~ : CRC32State? = None,
  adler_state~ : AdlerState? = None,
) -> (FixedArray[Byte], Int32) raise FzipError {
  if dat_off < 0 || dat_end < dat_off || dat_end > dat.length() {
    raise fzip_err(InvalidZipData, msg="invalid inflate input range")
  }
  if max_output_size < 0 {
    raise fzip_err(InvalidZipData, msg="negative max_output_size")
  }
  let sl = dat_end - dat_off
  // Check input size against configured limit (before any processing)
  if sl > max_input_size {
    raise fzip_err(InvalidZipData, msg="input exceeds max_input_size")
  }
  let dl = match dict {
    Some(d) => d.length()
    None => 0
  }
  if sl == 0 || (st.final_ != 0 && st.lm is None) {
    return match buf {
      Some(b) => (b, st.bt)
      None => (FixedArray::make(0, b'\x00'), 0)
    }
  }
  let dat = detach_aliased_input(dat, buf)
  let no_buf = buf is None
  let resize = no_buf || st.i != 2
  let no_st = st.i
  let mut buf = match buf {
    Some(b) => b
    None => {
      let initial_size = initial_inflate_size(sl, max_output_size)
      FixedArray::make(initial_size, b'\x00')
    }
  }
  let mut out_limit = buf.length().min(max_output_size)
  // Scale buffer growth headroom based on input size to avoid
  // over-allocation for small data (was hardcoded 131072 = 128KB)
  let grow = if sl < 43690 { // 131072 / 3
    let safe_grow = sl * 3
    if safe_grow < 131072 {
      safe_grow + 512
    } else {
      131072
    }
  } else {
    131072
  }
  let mut final_ = st.final_
  // Initialize 32-bit bit buffer from saved state position
  let mut bpos = if st.pos == 0L { dat_off } else { (st.pos >> 3).to_int() }
  let mut bbuf = 0 // accumulated bits (lowest bits = next to consume)
  let mut bcnt = 0 // number of valid bits in bbuf
  let boff = (st.pos & 7L).to_int()
  if boff > 0 && bpos < dat_end {
    bbuf = dat[bpos].to_int() >> boff
    bcnt = 8 - boff
    bpos += 1
  }
  let mut bt = st.bt
  let mut cksum_bt = bt
  let mut lm = st.lm
  let mut dm = st.dm
  let mut lbt = st.lbt
  let mut dbt = st.dbt
  // main loop over blocks
  let mut continue_loop = true
  while continue_loop {
    if lm is None {
      // If we already read the final block, stop
      if final_ != 0 {
        break
      }
      // read BFINAL (1 bit) + BTYPE (2 bits) = 3 bits total
      while bcnt < 3 && bpos < dat_end {
        bbuf = bbuf | (dat[bpos].to_int() << bcnt)
        bpos += 1
        bcnt += 8
      }
      if bcnt < 3 {
        if no_st != 0 {
          raise fzip_err(UnexpectedEOF)
        }
        break
      }
      final_ = bbuf & 1
      let btype = (bbuf >> 1) & 3
      bbuf = bbuf >> 3
      bcnt -= 3
      if btype == 0 {
        // Stored block: align to byte boundary, reset bit buffer
        // Discard padding, keeping any whole bytes read ahead.
        let header = bpos - (bcnt >> 3)
        bbuf = 0
        // Check if we have enough bytes for the stored block header (4 bytes)
        if header > dat_end - 4 {
          if no_st != 0 {
            raise fzip_err(UnexpectedEOF)
          }
          break
        }
        bcnt = 0
        let s = header + 4
        let l = dat[s - 4].to_int() | (dat[s - 3].to_int() << 8)
        let nlen = dat[s - 2].to_int() | (dat[s - 1].to_int() << 8)
        if (l ^ nlen) != 0xFFFF {
          raise fzip_err(InvalidZipData, msg="stored block LEN/NLEN mismatch")
        }
        if l > dat_end - s {
          if no_st != 0 {
            raise fzip_err(UnexpectedEOF)
          }
          break
        }
        if l > out_limit - bt {
          if l > max_output_size - bt {
            raise fzip_err(
              InvalidZipData,
              msg="uncompressed size exceeds max_output_size",
            )
          }
          if resize {
            buf = ensure_buf(buf, bt + l, max_output_size)
            out_limit = buf.length().min(max_output_size)
          } else {
            raise fzip_err(InvalidZipData, msg="output buffer too small")
          }
        }
        dat.blit_to(buf, len=l, src_offset=s, dst_offset=bt)
        match crc_state {
          Some(cs) => cs.push_range(buf, bt, l)
          None => ()
        }
        match adler_state {
          Some(a_s) => a_s.push_range(buf, bt, l)
          None => ()
        }
        st.bt = {
          bt += l
          bt
        }
        cksum_bt = bt
        bpos = s + l
        st.pos = bpos.to_int64() * 8L
        st.final_ = final_
        continue
      } else if btype == 1 {
        lm = Some(flrm)
        dm = Some(fdrm)
        lbt = 9
        dbt = 5
      } else if btype == 2 {
        // Dynamic Huffman: read 14-bit header (HLIT + HDIST + HCLEN)
        while bcnt < 14 && bpos < dat_end {
          bbuf = bbuf | (dat[bpos].to_int() << bcnt)
          bpos += 1
          bcnt += 8
        }
        if bcnt < 14 {
          if no_st != 0 {
            raise fzip_err(UnexpectedEOF)
          }
          break
        }
        let h_lit = (bbuf & 31) + 257
        let tl = h_lit + ((bbuf >> 5) & 31) + 1
        let hc_len = ((bbuf >> 10) & 15) + 4
        bbuf = bbuf >> 14
        bcnt -= 14
        // RFC 1951 §3.2.7: the length/literal alphabet has only 286 symbols
        // (sym 0..285) and the distance alphabet has only 30 (sym 0..29).
        // HLIT > 286 or HDIST > 30 is malformed and would let a crafted
        // dynamic-Huffman block reach `fl[29..30]` / `fd[30]` — derived
        // freb values that are either spec-meaningless or out of bounds
        // (`fd` has length 31, so `dsym=31` traps on `fd[31]`). Reject
        // before we allocate the trees.
        if h_lit > 286 {
          raise fzip_err(
            InvalidLengthLiteral,
            msg="HLIT exceeds 286-symbol length/literal alphabet",
          )
        }
        if tl - h_lit > 30 {
          raise fzip_err(
            InvalidDistance,
            msg="HDIST exceeds 30-symbol distance alphabet",
          )
        }
        // length+distance tree
        let ldt : FixedArray[Byte] = FixedArray::make(tl, b'\x00')
        // code length tree
        let clt_arr : FixedArray[Byte] = FixedArray::make(19, b'\x00')
        // Read code length code lengths (3 bits each)
        for i in 0..<hc_len {
          while bcnt < 3 && bpos < dat_end {
            bbuf = bbuf | (dat[bpos].to_int() << bcnt)
            bpos += 1
            bcnt += 8
          }
          if bcnt < 3 {
            bcnt -= 3
            break
          }
          clt_arr[clim[i].to_int()] = (bbuf & 7).to_byte()
          bbuf = bbuf >> 3
          bcnt -= 3
        }
        if bcnt < 0 {
          if no_st != 0 {
            raise fzip_err(UnexpectedEOF)
          }
          break
        }
        let clb = max_val(clt_arr)
        let clbmsk = (1 << clb) - 1
        let clm = h_map_decode(clt_arr, clb, require_complete=true)
        // Decode the combined length+distance code length tree
        let mut i = 0
        while i < tl {
          while bcnt < clb && bpos < dat_end {
            bbuf = bbuf | (dat[bpos].to_int() << bcnt)
            bpos += 1
            bcnt += 8
          }
          let r = clm[bbuf & clbmsk]
          if r == 0 {
            if bpos >= dat_end && bcnt < clb {
              raise fzip_err(UnexpectedEOF)
            }
            raise fzip_err(InvalidLengthLiteral)
          }
          let rbits = r & 15
          bbuf = bbuf >> rbits
          bcnt -= rbits
          if bcnt < 0 {
            break
          }
          let s = r >> 4
          if s < 16 {
            ldt[i] = s.to_byte()
            i += 1
          } else {
            let mut c = 0
            let mut n = 0
            if s == 16 {
              if i == 0 {
                raise fzip_err(InvalidLengthLiteral)
              }
              while bcnt < 2 && bpos < dat_end {
                bbuf = bbuf | (dat[bpos].to_int() << bcnt)
                bpos += 1
                bcnt += 8
              }
              n = 3 + (bbuf & 3)
              bbuf = bbuf >> 2
              bcnt -= 2
              c = ldt[i - 1].to_int()
            } else if s == 17 {
              while bcnt < 3 && bpos < dat_end {
                bbuf = bbuf | (dat[bpos].to_int() << bcnt)
                bpos += 1
                bcnt += 8
              }
              n = 3 + (bbuf & 7)
              bbuf = bbuf >> 3
              bcnt -= 3
            } else if s == 18 {
              while bcnt < 7 && bpos < dat_end {
                bbuf = bbuf | (dat[bpos].to_int() << bcnt)
                bpos += 1
                bcnt += 8
              }
              n = 11 + (bbuf & 127)
              bbuf = bbuf >> 7
              bcnt -= 7
            }
            if bcnt < 0 {
              break
            }
            if n > tl - i {
              raise fzip_err(InvalidLengthLiteral)
            }
            while n > 0 {
              ldt[i] = c.to_byte()
              i += 1
              n -= 1
            }
          }
        }
        if bcnt < 0 {
          if no_st != 0 {
            raise fzip_err(UnexpectedEOF)
          }
          break
        }
        // split into length tree and distance tree
        let lt : FixedArray[Byte] = FixedArray::make(h_lit, b'\x00')
        let dt : FixedArray[Byte] = FixedArray::make(tl - h_lit, b'\x00')
        ldt.blit_to(lt, len=h_lit, src_offset=0, dst_offset=0)
        ldt.blit_to(dt, len=tl - h_lit, src_offset=h_lit, dst_offset=0)
        if lt[256] == b'\x00' {
          raise fzip_err(InvalidLengthLiteral, msg="missing end-of-block code")
        }
        lbt = max_val(lt)
        dbt = max_val(dt)
        lm = Some(h_map_decode(lt, lbt, err_code=InvalidLengthLiteral))
        dm = Some(h_map_decode(dt, dbt, err_code=InvalidDistance))
      } else {
        raise fzip_err(InvalidBlockType)
      }
    }
    // decode symbols using bit buffer
    if resize {
      let growth_target = if grow > max_output_size - bt {
        max_output_size
      } else {
        bt + grow
      }
      buf = ensure_buf(buf, growth_target, max_output_size)
      out_limit = buf.length().min(max_output_size)
    }
    let lms = (1 << lbt) - 1
    let dms = (1 << dbt) - 1
    let lm_arr = match lm {
      Some(a) => a
      None => FixedArray::make(0, 0) // should not happen
    }
    let dm_arr = match dm {
      Some(a) => a
      None => FixedArray::make(0, 0)
    }
    let mut break_outer = false
    while true {
      // Fill and lookup length/literal Huffman code
      while bcnt < lbt && bpos < dat_end {
        bbuf = bbuf | (dat[bpos].to_int() << bcnt)
        bpos += 1
        bcnt += 8
      }
      let c = lm_arr[bbuf & lms]
      let sym = c >> 4
      let cbits = c & 15
      bbuf = bbuf >> cbits
      bcnt -= cbits
      if bcnt < 0 {
        if no_st != 0 {
          raise fzip_err(UnexpectedEOF)
        }
        break_outer = true
        break
      }
      if c == 0 {
        raise fzip_err(InvalidLengthLiteral)
      }
      if sym < 256 {
        if bt >= out_limit {
          if bt >= max_output_size {
            raise fzip_err(
              InvalidZipData,
              msg="uncompressed size exceeds max_output_size",
            )
          }
          if resize {
            buf = ensure_buf(buf, bt + 1, max_output_size)
            out_limit = buf.length().min(max_output_size)
          } else {
            raise fzip_err(InvalidZipData, msg="output buffer too small")
          }
        }
        buf[bt] = sym.to_byte()
        bt += 1
      } else if sym == 256 {
        if bt > cksum_bt {
          match crc_state {
            Some(cs) => cs.push_range(buf, cksum_bt, bt - cksum_bt)
            None => ()
          }
          match adler_state {
            Some(a_s) => a_s.push_range(buf, cksum_bt, bt - cksum_bt)
            None => ()
          }
          cksum_bt = bt
        }
        lm = None
        break
      } else {
        if sym > 285 {
          raise fzip_err(InvalidLengthLiteral)
        }
        let mut add = sym - 254
        if sym > 264 {
          let idx = sym - 257
          let b = fleb[idx].to_int()
          // Fill for extra length bits
          while bcnt < b && bpos < dat_end {
            bbuf = bbuf | (dat[bpos].to_int() << bcnt)
            bpos += 1
            bcnt += 8
          }
          add = (bbuf & ((1 << b) - 1)) + fl[idx]
          bbuf = bbuf >> b
          bcnt -= b
        }
        // distance Huffman lookup
        while bcnt < dbt && bpos < dat_end {
          bbuf = bbuf | (dat[bpos].to_int() << bcnt)
          bpos += 1
          bcnt += 8
        }
        let d = dm_arr[bbuf & dms]
        let dsym = d >> 4
        let dbits = d & 15
        bbuf = bbuf >> dbits
        bcnt -= dbits
        if bcnt < 0 {
          if no_st != 0 {
            raise fzip_err(UnexpectedEOF)
          }
          break_outer = true
          break
        }
        if d == 0 || dsym > 29 {
          raise fzip_err(InvalidDistance)
        }
        let mut dt_val = fd[dsym]
        if dsym > 3 {
          let b = fdeb[dsym].to_int()
          // Fill for extra distance bits
          while bcnt < b && bpos < dat_end {
            bbuf = bbuf | (dat[bpos].to_int() << bcnt)
            bpos += 1
            bcnt += 8
          }
          dt_val += bbuf & ((1 << b) - 1)
          bbuf = bbuf >> b
          bcnt -= b
        }
        if bcnt < 0 {
          if no_st != 0 {
            raise fzip_err(UnexpectedEOF)
          }
          break_outer = true
          break
        }
        if add > out_limit - bt {
          if add > max_output_size - bt {
            raise fzip_err(
              InvalidZipData,
              msg="uncompressed size exceeds max_output_size",
            )
          }
          if resize {
            let growth_target = if grow > max_output_size - bt {
              max_output_size
            } else {
              bt + grow
            }
            let target = if bt + add > growth_target {
              bt + add
            } else {
              growth_target
            }
            buf = ensure_buf(buf, target, max_output_size)
            out_limit = buf.length().min(max_output_size)
          } else {
            raise fzip_err(InvalidZipData, msg="output buffer too small")
          }
        }
        let end = bt + add
        // dictionary reference: fill from the preset dictionary when the
        // back-reference distance reaches into the dictionary region. Stops at
        // `min(dt_val, end)` so the writer never overruns the requested length.
        if bt < dt_val {
          let shift = dl - dt_val
          let dend = if dt_val < end { dt_val } else { end }
          if shift + bt < 0 {
            raise fzip_err(InvalidDistance)
          }
          match dict {
            Some(dict_arr) =>
              while bt < dend {
                buf[bt] = dict_arr[shift + bt]
                bt += 1
              }
            None => raise fzip_err(InvalidDistance)
          }
        }
        // Copy the remaining bytes from the output buffer (LZ77 back-reference).
        // Skip when the dict branch already produced all `add` bytes — otherwise
        // `bt - dt_val` would be negative (when `dt_val > end`) and `blit_to`
        // would trap on a negative `src_offset`. Using `need = end - bt`
        // (instead of the original `add`) keeps the slice math correct after
        // the dict branch advanced `bt`.
        if bt < end {
          let need = end - bt
          if dt_val == 1 {
            // RLE: fill with single repeated byte
            buf.fill(buf[bt - 1], start=bt, end~)
            bt = end
          } else if dt_val >= need {
            // Non-overlapping: block copy
            buf.blit_to(buf, len=need, src_offset=bt - dt_val, dst_offset=bt)
            bt = end
          } else {
            // Overlapping pattern: copy with doubling strategy
            buf.blit_to(buf, len=dt_val, src_offset=bt - dt_val, dst_offset=bt)
            let copied = for copied = dt_val; copied + copied <= need; {
              buf.blit_to(
                buf,
                len=copied,
                src_offset=bt,
                dst_offset=bt + copied,
              )
              continue copied + copied
            } nobreak {
              copied
            }
            if copied < need {
              buf.blit_to(
                buf,
                len=need - copied,
                src_offset=bt,
                dst_offset=bt + copied,
              )
            }
            bt = end
          }
        }
      }
    }
    if break_outer {
      break
    }
    st.lm = lm
    st.pos = bpos.to_int64() * 8L - bcnt.to_int64()
    st.bt = bt
    st.final_ = final_
    if !(lm is None) {
      final_ = 1
      st.lbt = lbt
      st.dm = dm
      st.dbt = dbt
    }
    if final_ != 0 {
      continue_loop = false
    }
  }
  if bt > cksum_bt {
    match crc_state {
      Some(cs) => cs.push_range(buf, cksum_bt, bt - cksum_bt)
      None => ()
    }
    match adler_state {
      Some(a_s) => a_s.push_range(buf, cksum_bt, bt - cksum_bt)
      None => ()
    }
  }
  (buf, bt)
}

///|
/// Ensure buffer has at least `need` capacity
fn ensure_buf(
  buf : FixedArray[Byte],
  need : Int32,
  max_size : Int32,
) -> FixedArray[Byte] raise FzipError {
  let bl = buf.length()
  if need > bl {
    // Check against configured maximum output size
    if need > max_size || need < 0 {
      raise fzip_err(
        InvalidZipData,
        msg="uncompressed size exceeds max_output_size",
      )
    }
    // Keep geometric growth up to the cap. Growing by only the requested
    // increment above half the limit repeatedly copies the entire output.
    let new_size = if bl > max_size - bl {
      max_size
    } else {
      (bl * 2).max(need)
    }
    let nbuf = FixedArray::make(new_size, b'\x00')
    buf.blit_to(nbuf, len=bl, src_offset=0, dst_offset=0)
    nbuf
  } else {
    buf
  }
}

///|
/// Decompress a raw DEFLATE stream.
///
/// The input must be raw DEFLATE data without a GZIP or Zlib wrapper. Use
/// `decompress_sync` when the format is unknown. `InflateOptions` can provide a
/// preset dictionary, a caller-owned output buffer, and input/output size
/// limits for defensive decompression.
pub fn inflate_sync(
  data : FixedArray[Byte],
  opts~ : InflateOptions = InflateOptions::default(),
) -> FixedArray[Byte] raise FzipError {
  if data.length() == 0 {
    raise fzip_err(UnexpectedEOF, msg="empty DEFLATE stream")
  }
  let (buf, len) = inflt(
    data,
    InflateState::new(2),
    opts.out,
    opts.dictionary,
    opts.max_input_size,
    opts.max_output_size,
  )
  trim_buf(buf, len)
}
