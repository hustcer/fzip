///|
/// From extra bits, generate base values and reverse index map
/// Returns (b: base values array of 31, r: reverse map)
fn freb(
  eb : FixedArray[Byte],
  start : Int32,
) -> (FixedArray[Int32], FixedArray[Int32]) {
  let b : FixedArray[Int32] = FixedArray::make(31, 0)
  let mut s = start
  for i in 0..<31 {
    // In JS: b[i] = start += 1 << eb[i - 1]
    // eb[-1] is undefined in JS, so 1 << undefined = 1
    let shift = if i > 0 { eb[i - 1].to_int() } else { 0 }
    s = s + (1 << shift)
    b[i] = s
  }
  // numbers here are at max 18 bits
  let r : FixedArray[Int32] = FixedArray::make(b[30], 0)
  for i in 1..<30 {
    for j in b[i]..<b[i + 1] {
      r[j] = ((j - b[i]) << 5) | i
    }
  }
  (b, r)
}

///|
/// Create Huffman code mapping from code lengths
/// cd: code lengths, mb: max bits, r: 0=encode, 1=decode
fn h_map(cd : FixedArray[Byte], mb : Int32, r : Int32) -> FixedArray[Int32] {
  let s = cd.length()
  // count codes of each length
  let l : FixedArray[Int32] = FixedArray::make(mb, 0)
  for i in 0..<s {
    if cd[i].to_int() != 0 {
      l[cd[i].to_int() - 1] = l[cd[i].to_int() - 1] + 1
    }
  }
  // minimum code for each length
  let le : FixedArray[Int32] = FixedArray::make(mb, 0)
  for i in 1..<mb {
    le[i] = (le[i - 1] + l[i - 1]) << 1
  }
  let co : FixedArray[Int32] = if r != 0 {
    let co2 = FixedArray::make(1 << mb, 0)
    let rvb = 15 - mb
    for i in 0..<s {
      if cd[i].to_int() != 0 {
        let sv = (i << 4) | cd[i].to_int()
        let rb = mb - cd[i].to_int()
        let mut v = le[cd[i].to_int() - 1] << rb
        le[cd[i].to_int() - 1] = le[cd[i].to_int() - 1] + 1
        let m = v | ((1 << rb) - 1)
        while v <= m {
          co2[rev[v] >> rvb] = sv
          v += 1
        }
      }
    }
    co2
  } else {
    let co2 = FixedArray::make(s, 0)
    for i in 0..<s {
      if cd[i].to_int() != 0 {
        co2[i] = rev[le[cd[i].to_int() - 1]] >> (15 - cd[i].to_int())
        le[cd[i].to_int() - 1] = le[cd[i].to_int() - 1] + 1
      }
    }
    co2
  }
  co
}

///|
/// Create a validated Huffman decode mapping from untrusted code lengths.
/// Rejects oversubscribed trees (where the Kraft sum exceeds 2^mb) and
/// out-of-range bit lengths before indexing `rev` or the decode table.
fn h_map_decode(
  cd : FixedArray[Byte],
  mb : Int32,
  err_code~ : FzipErrorCode = InvalidLengthLiteral,
) -> FixedArray[Int32] raise FzipError {
  if mb < 0 || mb > 15 {
    raise fzip_err(err_code, msg="invalid Huffman max bit length")
  }
  if mb == 0 {
    return FixedArray::make(1, 0)
  }
  let s = cd.length()
  let l : FixedArray[Int32] = FixedArray::make(mb, 0)
  for i in 0..<s {
    let cl = cd[i].to_int()
    if cl > mb {
      raise fzip_err(err_code, msg="Huffman code length exceeds max bits")
    }
    if cl != 0 {
      l[cl - 1] = l[cl - 1] + 1
    }
  }
  // Verify Kraft inequality: sum(l[k] * 2^(mb - 1 - k)) <= 2^mb
  let mut left = 1
  for i in 0..<mb {
    left = (left << 1) - l[i]
    if left < 0 {
      raise fzip_err(err_code, msg="oversubscribed Huffman tree")
    }
  }
  let le : FixedArray[Int32] = FixedArray::make(mb, 0)
  for i in 1..<mb {
    le[i] = (le[i - 1] + l[i - 1]) << 1
  }
  let co2 = FixedArray::make(1 << mb, 0)
  let rvb = 15 - mb
  for i in 0..<s {
    let cl = cd[i].to_int()
    if cl != 0 {
      let sv = (i << 4) | cl
      let rb = mb - cl
      let mut v = le[cl - 1] << rb
      le[cl - 1] = le[cl - 1] + 1
      let m = v | ((1 << rb) - 1)
      while v <= m {
        co2[rev[v] >> rvb] = sv
        v += 1
      }
    }
  }
  co2
}

///|
/// Recursively get max depth and assign code lengths using implicit array tree
fn ln_node(
  node_idx : Int32,
  s_arr : FixedArray[Int32],
  l_arr : FixedArray[Int32],
  r_arr : FixedArray[Int32],
  lengths : FixedArray[Int32],
  d : Int32,
) -> Int32 {
  if s_arr[node_idx] == -1 {
    let left = l_arr[node_idx]
    let right = r_arr[node_idx]
    let left_max = if left != -1 {
      ln_node(left, s_arr, l_arr, r_arr, lengths, d + 1)
    } else {
      d
    }
    let right_max = if right != -1 {
      ln_node(right, s_arr, l_arr, r_arr, lengths, d + 1)
    } else {
      d
    }
    if left_max > right_max {
      left_max
    } else {
      right_max
    }
  } else {
    lengths[s_arr[node_idx]] = d
    d
  }
}

///|
let h_tree_s_pool : Array[FixedArray[Int32]] = []

///|
let h_tree_f_pool : Array[FixedArray[Int32]] = []

///|
let h_tree_l_pool : Array[FixedArray[Int32]] = []

///|
let h_tree_r_pool : Array[FixedArray[Int32]] = []

///|
/// Create code lengths from a frequency table
/// d: frequency table, mb: max allowed bits
/// Returns (t: code lengths, l: max bits used)
fn h_tree(d : FixedArray[Int32], mb : Int32) -> (FixedArray[Byte], Int32) {
  let et : FixedArray[Byte] = FixedArray::make(0, b'\x00')
  let s_arr = match h_tree_s_pool.pop() {
    Some(arr) => arr
    None => FixedArray::make(600, 0)
  }
  let f_arr = match h_tree_f_pool.pop() {
    Some(arr) => arr
    None => FixedArray::make(600, 0)
  }
  let l_arr = match h_tree_l_pool.pop() {
    Some(arr) => arr
    None => FixedArray::make(600, -1)
  }
  let r_arr = match h_tree_r_pool.pop() {
    Some(arr) => arr
    None => FixedArray::make(600, -1)
  }
  let nodes : Array[Int32] = []
  let mut next_node_idx = 0
  for i in 0..<d.length() {
    if d[i] != 0 {
      s_arr[next_node_idx] = i
      f_arr[next_node_idx] = d[i]
      l_arr[next_node_idx] = -1
      r_arr[next_node_idx] = -1
      nodes.push(next_node_idx)
      next_node_idx += 1
    }
  }
  let s = nodes.length()
  let t2 : Array[Int32] = []
  for i in 0..<s {
    t2.push(nodes[i])
  }
  if s == 0 {
    h_tree_s_pool.push(s_arr)
    h_tree_f_pool.push(f_arr)
    h_tree_l_pool.push(l_arr)
    h_tree_r_pool.push(r_arr)
    return (et, 0)
  }
  if s == 1 {
    let node_idx = nodes[0]
    let symbol = s_arr[node_idx]
    let v : FixedArray[Byte] = FixedArray::make(symbol + 1, b'\x00')
    v[symbol] = b'\x01'
    h_tree_s_pool.push(s_arr)
    h_tree_f_pool.push(f_arr)
    h_tree_l_pool.push(l_arr)
    h_tree_r_pool.push(r_arr)
    return (v, 1)
  }
  // Sort by frequency
  nodes.sort_by(fn(a, b) { f_arr[a] - f_arr[b] })
  // sentinel (must exceed any possible merged frequency, including large RLE/periodic blocks)
  s_arr[next_node_idx] = -1
  f_arr[next_node_idx] = max_int_val()
  l_arr[next_node_idx] = -1
  r_arr[next_node_idx] = -1
  nodes.push(next_node_idx)
  next_node_idx += 1
  let l_node_idx = nodes[0]
  let r_node_idx = nodes[1]
  s_arr[next_node_idx] = -1
  f_arr[next_node_idx] = f_arr[l_node_idx] + f_arr[r_node_idx]
  l_arr[next_node_idx] = l_node_idx
  r_arr[next_node_idx] = r_node_idx
  nodes[0] = next_node_idx
  next_node_idx += 1
  let mut i0 = 0
  let mut i1 = 1
  let mut i2 = 2
  while i1 != s - 1 {
    let left = if f_arr[nodes[i0]] < f_arr[nodes[i2]] {
      let n = nodes[i0]
      i0 += 1
      n
    } else {
      let n = nodes[i2]
      i2 += 1
      n
    }
    let right = if i0 != i1 && f_arr[nodes[i0]] < f_arr[nodes[i2]] {
      let n = nodes[i0]
      i0 += 1
      n
    } else {
      let n = nodes[i2]
      i2 += 1
      n
    }
    s_arr[next_node_idx] = -1
    f_arr[next_node_idx] = f_arr[left] + f_arr[right]
    l_arr[next_node_idx] = left
    r_arr[next_node_idx] = right
    nodes[i1] = next_node_idx
    next_node_idx += 1
    i1 += 1
  }
  // Find max symbol
  let mut max_sym = s_arr[t2[0]]
  for i in 1..<s {
    if s_arr[t2[i]] > max_sym {
      max_sym = s_arr[t2[i]]
    }
  }
  // Compute code lengths
  let tr : FixedArray[Int32] = FixedArray::make(max_sym + 1, 0)
  let mut mbt = ln_node(nodes[i1 - 1], s_arr, l_arr, r_arr, tr, 0)
  if mbt > mb {
    // Limit code lengths to mb
    let mut i = 0
    let mut dt = 0
    let lft = mbt - mb
    let cst = 1 << lft
    // Sort by code length desc, then frequency asc
    t2.sort_by(fn(a, b) {
      if tr[s_arr[b]] != tr[s_arr[a]] {
        tr[s_arr[b]] - tr[s_arr[a]]
      } else {
        f_arr[a] - f_arr[b]
      }
    })
    while i < s {
      let i2v = s_arr[t2[i]]
      if tr[i2v] > mb {
        dt += cst - (1 << (mbt - tr[i2v]))
        tr[i2v] = mb
        i += 1
      } else {
        break
      }
    }
    dt = dt >> lft
    while dt > 0 {
      let i2v = s_arr[t2[i]]
      if tr[i2v] < mb {
        dt -= 1 << (mb - tr[i2v] - 1)
        tr[i2v] = tr[i2v] + 1
      } else {
        i += 1
      }
    }
    // i >= 0 check
    while i > 0 && dt < 0 {
      i -= 1
      let i2v = s_arr[t2[i]]
      if tr[i2v] == mb {
        tr[i2v] = tr[i2v] - 1
        dt += 1
      }
    }
    mbt = mb
  }
  h_tree_s_pool.push(s_arr)
  h_tree_f_pool.push(f_arr)
  h_tree_l_pool.push(l_arr)
  h_tree_r_pool.push(r_arr)
  // Convert to byte array
  let result : FixedArray[Byte] = FixedArray::make(max_sym + 1, b'\x00')
  for i in 0..<=max_sym {
    result[i] = tr[i].to_byte()
  }
  (result, mbt)
}

///|
/// Generate length codes from a code length array
/// Returns (codes array, count of meaningful entries)
fn lc_gen(c : FixedArray[Byte]) -> (FixedArray[Int32], Int32) {
  let mut s = c.length()
  // Find last nonzero
  while s > 0 && c[s - 1] == b'\x00' {
    s -= 1
  }
  if s == 0 {
    // Return a single zero-length code entry (represents 1 symbol with length 0)
    return (FixedArray::make(1, 0), 1)
  }
  let cl : FixedArray[Int32] = FixedArray::make(s * 3, 0)
  let mut cli = 0
  let mut cln = c[0].to_int()
  let mut cls = 1
  for i in 1..<=s {
    if i < s && c[i].to_int() == cln {
      cls += 1
    } else {
      if cln == 0 && cls > 2 {
        while cls > 138 {
          cl[cli] = 32754
          cli += 1
          cls -= 138
        }
        if cls > 2 {
          if cls > 10 {
            cl[cli] = ((cls - 11) << 5) | 28690
          } else {
            cl[cli] = ((cls - 3) << 5) | 12305
          }
          cli += 1
          cls = 0
        }
      } else if cls > 3 {
        cl[cli] = cln
        cli += 1
        cls -= 1
        while cls > 6 {
          cl[cli] = 8304
          cli += 1
          cls -= 6
        }
        if cls > 2 {
          cl[cli] = ((cls - 3) << 5) | 8208
          cli += 1
          cls = 0
        }
      }
      while cls > 0 {
        cl[cli] = cln
        cli += 1
        cls -= 1
      }
      cls = 1
      if i < s {
        cln = c[i].to_int()
      }
    }
  }
  // Return slice of used portion
  let result : FixedArray[Int32] = FixedArray::make(cli, 0)
  for i in 0..<cli {
    result[i] = cl[i]
  }
  (result, s)
}

///|
/// Calculate output bit length from frequency and code length tables
fn clen(cf : FixedArray[Int32], cl : FixedArray[Byte]) -> Int32 {
  let mut l = 0
  for i in 0..<cl.length() {
    if i < cf.length() {
      l += cf[i] * cl[i].to_int()
    }
  }
  l
}

///|
// Derived constants from freb
let fl : FixedArray[Int32] = {
  let (b, _) = freb(fleb, 2)
  b[28] = 258
  b
}

///|
let revfl : FixedArray[Int32] = {
  let (_, r) = freb(fleb, 2)
  r[258] = 28
  r
}

///|
let fd : FixedArray[Int32] = {
  let (b, _) = freb(fdeb, 0)
  b
}

///|
let revfd : FixedArray[Int32] = {
  let (_, r) = freb(fdeb, 0)
  r
}

///|
/// Fixed length encoding map
let flm : FixedArray[Int32] = h_map(flt, 9, 0)

///|
/// Fixed length decoding map
let flrm : FixedArray[Int32] = h_map(flt, 9, 1)

///|
/// Fixed distance encoding map
let fdm : FixedArray[Int32] = h_map(fdt, 5, 0)

///|
/// Fixed distance decoding map
let fdrm : FixedArray[Int32] = h_map(fdt, 5, 1)
