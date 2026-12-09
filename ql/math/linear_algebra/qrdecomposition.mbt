// Ported from QuantLib v1.44 ql/math/matrixutilities/qrdecomposition.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/qrdecomposition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Klaus Spanderen

///|
pub fn qrDecomposition(
  input : Matrix,
  q : Matrix,
  r : Matrix,
  pivot~ : Bool = true,
) -> Array[Int32] raise @base.QlError {
  let m = input.rows()
  let n = input.columns()
  @base.ql_require(m >= 0 && n >= 0, "invalid matrix dimensions")
  let transposed = transpose(input)
  let ipvt = FixedArray::make(n, 0)
  let rdiag = FixedArray::make(n, 0.0)
  let wa = FixedArray::make(n, 0.0)
  qrfac(
    m,
    n,
    transposed.buffer,
    0,
    if pivot {
      1
    } else {
      0
    },
    ipvt,
    n,
    rdiag,
    rdiag,
    wa,
  )
  if r.rows() != n || r.columns() != n {
    r.assign(Matrix::new(n, n))
  }
  for i in 0..<n {
    for j in 0..<i {
      r.set((i, j), 0.0)
    }
    r.set((i, i), rdiag[i])
    if i < m {
      for j in (i + 1)..<n {
        r.set((i, j), transposed[(j, i)])
      }
    } else {
      for j in (i + 1)..<n {
        r.set((i, j), 0.0)
      }
    }
  }
  if q.rows() != m || q.columns() != n {
    q.assign(Matrix::new(m, n))
  }
  if m > n {
    for i in 0..<m {
      for j in 0..<n {
        q.set((i, j), 0.0)
      }
    }
    let u = if n < m { n } else { m }
    for i in 0..<u {
      q.set((i, i), 1.0)
    }
    let v = QlArray::new(m)
    for i = u - 1; i >= 0; i = i - 1 {
      if transposed[(i, i)].abs() > @base.QL_EPSILON {
        let tau = 1.0 / transposed[(i, i)]
        for j in 0..<i {
          v.set(j, 0.0)
        }
        for j in i..<m {
          v.set(j, transposed[(i, j)])
        }
        let w = QlArray::new(n)
        for l in 0..<n {
          let mut sum = 0.0
          for k in i..<m {
            sum = sum + v[k] * q[(k, l)]
          }
          w.set(l, sum)
        }
        for k in i..<m {
          let a = tau * v[k]
          for l in 0..<n {
            q.set((k, l), q[(k, l)] - a * w[l])
          }
        }
      }
    }
  } else {
    let w = QlArray::new(m)
    for k in 0..<m {
      for i in 0..<m {
        w.set(i, 0.0)
      }
      w.set(k, 1.0)
      let limit = if n < m { n } else { m }
      for j in 0..<limit {
        let t3 = transposed[(j, j)]
        if t3 != 0.0 {
          let mut dot = 0.0
          for i in j..<m {
            dot = dot + transposed[(j, i)] * w[i]
          }
          let t = dot / t3
          for i in j..<m {
            w.set(i, w[i] - transposed[(j, i)] * t)
          }
        }
        q.set((k, j), w[j])
      }
      for j in limit..<n {
        q.set((k, j), 0.0)
      }
    }
  }
  if pivot {
    Array::makei(n, i => ipvt[i])
  } else {
    Array::makei(n, i => i)
  }
}

///|
pub fn qrSolve(
  a : Matrix,
  b : QlArray,
  pivot~ : Bool = true,
  d? : QlArray,
) -> QlArray raise @base.QlError {
  let m = a.rows()
  let n = a.columns()
  @base.ql_require(b.length() == m, "dimensions of A and b don't match")
  let diagonal = d.unwrap_or(QlArray::new(0))
  @base.ql_require(
    diagonal.length() == n || diagonal.is_empty(),
    "dimensions of A and d don't match",
  )
  let q = Matrix::new(m, n)
  let r = Matrix::new(n, n)
  let ipvt = qrDecomposition(a, q, r, pivot~)
  let ipvt_fixed = FixedArray::from_array(ipvt)
  let rt = transpose(r)
  let sdiag = FixedArray::make(n, 0.0)
  let wa = FixedArray::make(n, 0.0)
  let ld = if diagonal.is_empty() { QlArray::new(n) } else { diagonal.copy() }
  let x = QlArray::new(n)
  let qtb = transpose(q).mul_vector(b)
  qrsolv(n, rt.buffer, n, ipvt_fixed, ld.data, qtb.data, x.data, sdiag, wa)
  x
}
