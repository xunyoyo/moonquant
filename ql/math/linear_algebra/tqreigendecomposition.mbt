// Ported from QuantLib v1.44 ql/math/matrixutilities/tqreigendecomposition.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/tqreigendecomposition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Klaus Spanderen

///|
#derive(Eq)
pub(all) enum EigenVectorCalculation {
  WithEigenVector
  WithoutEigenVector
  OnlyFirstRowEigenVector
}

///|
#derive(Eq)
pub(all) enum ShiftStrategy {
  NoShift
  Overrelaxation
  CloseEigenValue
}

///|
pub struct TqrEigenDecomposition {
  iter : Int32
  d : QlArray
  ev : Matrix
}

///|
pub fn TqrEigenDecomposition::new(
  diag : QlArray,
  sub : QlArray,
  calc~ : EigenVectorCalculation = WithEigenVector,
  strategy~ : ShiftStrategy = CloseEigenValue,
) -> TqrEigenDecomposition raise @base.QlError {
  let n = diag.length()
  @base.ql_require(n == sub.length() + 1, "Wrong dimensions")
  let d = diag.copy()
  let rows = match calc {
    WithEigenVector => n
    WithoutEigenVector => 0
    OnlyFirstRowEigenVector => 1
  }
  let ev = Matrix::new(rows, n)
  for i in 0..<rows {
    ev.set((i, i), 1.0)
  }
  let e = QlArray::new(n)
  for i in 0..<sub.length() {
    e.set(i + 1, sub[i])
  }
  let mut iterations = 0
  let mut k = n - 1
  while k >= 1 {
    while !off_diag_is_zero(d, k, e) {
      let mut l = k
      while l > 0 && !off_diag_is_zero(d, l, e) {
        l = l - 1
      }
      iterations += 1
      let mut q = d[l]
      if strategy != NoShift {
        let t1 = (0.25 * (d[k] * d[k] + d[k - 1] * d[k - 1]) -
        0.5 * d[k - 1] * d[k] +
        e[k] * e[k]).sqrt()
        let t2 = 0.5 * (d[k] + d[k - 1])
        let lambda = if (t2 + t1 - d[k]).abs() < (t2 - t1 - d[k]).abs() {
          t2 + t1
        } else {
          t2 - t1
        }
        let shift = if strategy == CloseEigenValue {
          lambda
        } else {
          (if k == n - 1 { 1.25 } else { 1.0 }) * lambda
        }
        q = q - shift
      }
      let mut sine = 1.0
      let mut cosine = 1.0
      let mut u = 0.0
      let mut recover_underflow = false
      for i in (l + 1)..<=k {
        if !recover_underflow {
          let h = cosine * e[i]
          let p = sine * e[i]
          e.set(i - 1, (p * p + q * q).sqrt())
          if e[i - 1] != 0.0 {
            sine = p / e[i - 1]
            cosine = q / e[i - 1]
            let g = d[i - 1] - u
            let t = (d[i] - g) * sine + 2.0 * cosine * h
            u = sine * t
            d.set(i - 1, g + u)
            q = cosine * t - h
            for j in 0..<rows {
              let tmp = ev[(j, i - 1)]
              ev.set((j, i - 1), sine * ev[(j, i)] + cosine * tmp)
              ev.set((j, i), cosine * ev[(j, i)] - sine * tmp)
            }
          } else {
            d.set(i - 1, d[i - 1] - u)
            e.set(l, 0.0)
            recover_underflow = true
          }
        }
      }
      if !recover_underflow {
        d.set(k, d[k] - u)
        e.set(k, q)
        e.set(l, 0.0)
      }
    }
    k = k - 1
  }
  let order = Array::makei(n, i => i)
  for i in 1..<n {
    let mut j = i
    while j > 0 && d[order[j]] > d[order[j - 1]] {
      let previous = order[j - 1]
      order[j - 1] = order[j]
      order[j] = previous
      j = j - 1
    }
  }
  let sorted_values = QlArray::new(n)
  let sorted_vectors = Matrix::new(rows, n)
  for j in 0..<n {
    let old = order[j]
    sorted_values.set(j, d[old])
    let sign = if rows > 0 && ev[(0, old)] < 0.0 { -1.0 } else { 1.0 }
    for i in 0..<rows {
      sorted_vectors.set((i, j), sign * ev[(i, old)])
    }
  }
  { iter: iterations, d: sorted_values, ev: sorted_vectors, }
}

///|
fn off_diag_is_zero(d : QlArray, k : Int32, e : QlArray) -> Bool {
  d[k - 1].abs() + d[k].abs() == d[k - 1].abs() + d[k].abs() + e[k].abs()
}

///|
pub fn TqrEigenDecomposition::eigenvalues(
  self : TqrEigenDecomposition,
) -> QlArray {
  self.d.copy()
}

///|
pub fn TqrEigenDecomposition::eigenvectors(
  self : TqrEigenDecomposition,
) -> Matrix {
  self.ev.copy()
}

///|
pub fn TqrEigenDecomposition::iterations(self : TqrEigenDecomposition) -> Int32 {
  self.iter
}
