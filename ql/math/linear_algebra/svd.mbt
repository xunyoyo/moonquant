// Ported from QuantLib v1.44 ql/math/matrixutilities/svd.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/svd.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Neil Firth

///|
/// Singular value decomposition using Golub and Reinsch's bidiagonal QR method.
/// Accessors return independent copies, following K0033.
pub struct SVD {
  priv left : Matrix
  priv right : Matrix
  priv values : QlArray
}

///|
pub fn SVD::new(input : Matrix) -> SVD raise @base.QlError {
  @base.ql_require(!input.is_empty(), "SVD requires a nonempty matrix")
  // Reduce a wide input through its transpose and swap the resulting factors.
  let transposed = input.rows() < input.columns()
  let a = if transposed { transpose(input) } else { input.copy() }
  let m = a.rows()
  let n = a.columns()
  let s = QlArray::new(n)
  let u = Matrix::new(m, n)
  let v = Matrix::new(n, n)
  let e = QlArray::new(n)
  let work = QlArray::new(m)
  let nct = if m - 1 < n { m - 1 } else { n }
  let nrt = if n - 2 > 0 { n - 2 } else { 0 }
  let bidiagonal_steps = if nct > nrt { nct } else { nrt }
  // Reduce to bidiagonal form with diagonal s and superdiagonal e.
  for k in 0..<bidiagonal_steps {
    if k < nct {
      s.set(k, 0.0)
      for i in k..<m {
        s.set(k, @math.hypot(s[k], a[(i, k)]))
      }
      if s[k] != 0.0 {
        if a[(k, k)] < 0.0 {
          s.set(k, -s[k])
        }
        for i in k..<m {
          a.set((i, k), a[(i, k)] / s[k])
        }
        a.set((k, k), a[(k, k)] + 1.0)
      }
      s.set(k, -s[k])
    }
    for j in (k + 1)..<n {
      if k < nct && s[k] != 0.0 {
        let mut t = 0.0
        for i in k..<m {
          t = t + a[(i, k)] * a[(i, j)]
        }
        t = -t / a[(k, k)]
        for i in k..<m {
          a.set((i, j), a[(i, j)] + t * a[(i, k)])
        }
      }
      e.set(j, a[(k, j)])
    }
    if k < nct {
      for i in k..<m {
        u.set((i, k), a[(i, k)])
      }
    }
    if k < nrt {
      e.set(k, 0.0)
      for i in (k + 1)..<n {
        e.set(k, @math.hypot(e[k], e[i]))
      }
      if e[k] != 0.0 {
        if e[k + 1] < 0.0 {
          e.set(k, -e[k])
        }
        for i in (k + 1)..<n {
          e.set(i, e[i] / e[k])
        }
        e.set(k + 1, e[k + 1] + 1.0)
      }
      e.set(k, -e[k])
      if k + 1 < m && e[k] != 0.0 {
        for i in (k + 1)..<m {
          work.set(i, 0.0)
        }
        for j in (k + 1)..<n {
          for i in (k + 1)..<m {
            work.set(i, work[i] + e[j] * a[(i, j)])
          }
        }
        for j in (k + 1)..<n {
          let t = -e[j] / e[k + 1]
          for i in (k + 1)..<m {
            a.set((i, j), a[(i, j)] + t * work[i])
          }
        }
      }
      for i in (k + 1)..<n {
        v.set((i, k), e[i])
      }
    }
  }
  if nct < n {
    s.set(nct, a[(nct, nct)])
  }
  if nrt + 1 < n {
    e.set(nrt, a[(nrt, n - 1)])
  }
  e.set(n - 1, 0.0)

  // Accumulate the left singular vectors.
  for j in nct..<n {
    for i in 0..<m {
      u.set((i, j), 0.0)
    }
    u.set((j, j), 1.0)
  }
  let mut k = nct - 1
  while k >= 0 {
    if s[k] != 0.0 {
      for j in (k + 1)..<n {
        let mut t = 0.0
        for i in k..<m {
          t = t + u[(i, k)] * u[(i, j)]
        }
        t = -t / u[(k, k)]
        for i in k..<m {
          u.set((i, j), u[(i, j)] + t * u[(i, k)])
        }
      }
      for i in k..<m {
        u.set((i, k), -u[(i, k)])
      }
      u.set((k, k), 1.0 + u[(k, k)])
      for i in 0..<(k - 1) {
        u.set((i, k), 0.0)
      }
    } else {
      for i in 0..<m {
        u.set((i, k), 0.0)
      }
      u.set((k, k), 1.0)
    }
    k = k - 1
  }

  // Accumulate the right singular vectors.
  k = n - 1
  while k >= 0 {
    if k < nrt && e[k] != 0.0 {
      for j in (k + 1)..<n {
        let mut t = 0.0
        for i in (k + 1)..<n {
          t = t + v[(i, k)] * v[(i, j)]
        }
        t = -t / v[(k + 1, k)]
        for i in (k + 1)..<n {
          v.set((i, j), v[(i, j)] + t * v[(i, k)])
        }
      }
    }
    for i in 0..<n {
      v.set((i, k), 0.0)
    }
    v.set((k, k), 1.0)
    k = k - 1
  }

  let mut p = n
  let pp = p - 1
  let eps = @base.QL_EPSILON
  // Diagonalize the bidiagonal matrix by QR iteration.
  while p > 0 {
    let mut k = p - 2
    while k >= 0 {
      if e[k].abs() <= eps * (s[k].abs() + s[k + 1].abs()) {
        e.set(k, 0.0)
        break
      }
      k = k - 1
    }
    let kase = if k == p - 2 {
      4
    } else {
      let mut ks = p - 1
      while ks > k {
        let t = (if ks != p { e[ks].abs() } else { 0.0 }) +
          (if ks != k + 1 { e[ks - 1].abs() } else { 0.0 })
        if s[ks].abs() <= eps * t {
          s.set(ks, 0.0)
          break
        }
        ks = ks - 1
      }
      if ks == k {
        3
      } else if ks == p - 1 {
        1
      } else {
        k = ks
        2
      }
    }
    k = k + 1
    if kase == 1 {
      // Deflate the last negligible singular value in the active block.
      let mut f = e[p - 2]
      e.set(p - 2, 0.0)
      let mut j = p - 2
      while j >= k {
        let t = @math.hypot(s[j], f)
        let cs = s[j] / t
        let sn = f / t
        s.set(j, t)
        if j != k {
          f = -sn * e[j - 1]
          e.set(j - 1, cs * e[j - 1])
        }
        for i in 0..<n {
          let rotated = cs * v[(i, j)] + sn * v[(i, p - 1)]
          v.set((i, p - 1), -sn * v[(i, j)] + cs * v[(i, p - 1)])
          v.set((i, j), rotated)
        }
        j = j - 1
      }
    } else if kase == 2 {
      // Split at a negligible singular value.
      let mut f = e[k - 1]
      e.set(k - 1, 0.0)
      for j in k..<p {
        let t = @math.hypot(s[j], f)
        let cs = s[j] / t
        let sn = f / t
        s.set(j, t)
        f = -sn * e[j]
        e.set(j, cs * e[j])
        for i in 0..<m {
          let rotated = cs * u[(i, j)] + sn * u[(i, k - 1)]
          u.set((i, k - 1), -sn * u[(i, j)] + cs * u[(i, k - 1)])
          u.set((i, j), rotated)
        }
      }
    } else if kase == 3 {
      // Compute the QR shift and chase the resulting bulge.
      let mut scale = s[p - 1].abs()
      if s[p - 2].abs() > scale {
        scale = s[p - 2].abs()
      }
      if e[p - 2].abs() > scale {
        scale = e[p - 2].abs()
      }
      if s[k].abs() > scale {
        scale = s[k].abs()
      }
      if e[k].abs() > scale {
        scale = e[k].abs()
      }
      let sp = s[p - 1] / scale
      let spm1 = s[p - 2] / scale
      let epm1 = e[p - 2] / scale
      let sk = s[k] / scale
      let ek = e[k] / scale
      let b = ((spm1 + sp) * (spm1 - sp) + epm1 * epm1) / 2.0
      let c = sp * epm1 * (sp * epm1)
      let mut shift = 0.0
      if b != 0.0 || c != 0.0 {
        shift = (b * b + c).sqrt()
        if b < 0.0 {
          shift = -shift
        }
        shift = c / (b + shift)
      }
      let mut f = (sk + sp) * (sk - sp) + shift
      let mut g = sk * ek
      for j in k..<(p - 1) {
        let mut t = @math.hypot(f, g)
        let mut cs = f / t
        let mut sn = g / t
        if j != k {
          e.set(j - 1, t)
        }
        f = cs * s[j] + sn * e[j]
        e.set(j, cs * e[j] - sn * s[j])
        g = sn * s[j + 1]
        s.set(j + 1, cs * s[j + 1])
        for i in 0..<n {
          t = cs * v[(i, j)] + sn * v[(i, j + 1)]
          v.set((i, j + 1), -sn * v[(i, j)] + cs * v[(i, j + 1)])
          v.set((i, j), t)
        }
        t = @math.hypot(f, g)
        cs = f / t
        sn = g / t
        s.set(j, t)
        f = cs * e[j] + sn * s[j + 1]
        s.set(j + 1, -sn * e[j] + cs * s[j + 1])
        g = sn * e[j + 1]
        e.set(j + 1, cs * e[j + 1])
        if j < m - 1 {
          for i in 0..<m {
            t = cs * u[(i, j)] + sn * u[(i, j + 1)]
            u.set((i, j + 1), -sn * u[(i, j)] + cs * u[(i, j + 1)])
            u.set((i, j), t)
          }
        }
      }
      e.set(p - 2, f)
    } else {
      // Normalize the sign and insert the converged value in descending order.
      if s[k] <= 0.0 {
        s.set(k, if s[k] < 0.0 { -s[k] } else { 0.0 })
        for i in 0..<n {
          v.set((i, k), -v[(i, k)])
        }
      }
      while k < pp {
        if s[k] >= s[k + 1] {
          break
        }
        let value = s[k]
        s.set(k, s[k + 1])
        s.set(k + 1, value)
        if k < n - 1 {
          for i in 0..<n {
            let t = v[(i, k)]
            v.set((i, k), v[(i, k + 1)])
            v.set((i, k + 1), t)
          }
        }
        if k < m - 1 {
          for i in 0..<m {
            let t = u[(i, k)]
            u.set((i, k), u[(i, k + 1)])
            u.set((i, k + 1), t)
          }
        }
        k = k + 1
      }
      p = p - 1
    }
  }
  if transposed {
    { left: v, right: u, values: s, }
  } else {
    { left: u, right: v, values: s, }
  }
}

///|
pub fn SVD::u(self : SVD) -> Matrix {
  self.left.copy()
}

///|
pub fn SVD::v(self : SVD) -> Matrix {
  self.right.copy()
}

///|
pub fn SVD::singularValues(self : SVD) -> QlArray {
  self.values.copy()
}

///|
pub fn SVD::s(self : SVD) -> Matrix raise @base.QlError {
  let n = self.values.length()
  let result = Matrix::new(n, n)
  for i in 0..<n {
    result.set((i, i), self.values[i])
  }
  result
}

///|
pub fn SVD::norm2(self : SVD) -> Double {
  self.values[0]
}

///|
pub fn SVD::cond(self : SVD) -> Double {
  self.values[0] / self.values.back()
}

///|
pub fn SVD::rank(self : SVD) -> Int32 {
  let m = self.left.rows().max(self.right.rows())
  let tolerance = m.to_double() * self.values[0] * @base.QL_EPSILON
  let mut result = 0
  for value in self.values.iter() {
    if value > tolerance {
      result = result + 1
    }
  }
  result
}

///|
pub fn SVD::solveFor(self : SVD, b : QlArray) -> QlArray raise @base.QlError {
  let n = self.values.length()
  let w = Matrix::new(n, n)
  let numerical_rank = self.rank()
  for i in 0..<numerical_rank {
    w.set((i, i), 1.0 / self.values[i])
  }
  let vw = self.right.mul_checked(w)
  let inverse = vw.mul_checked(transpose(self.left))
  inverse.mul_vector(b)
}
