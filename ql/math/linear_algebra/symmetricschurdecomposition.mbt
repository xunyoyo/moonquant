// Ported from QuantLib v1.44 ql/math/matrixutilities/symmetricschurdecomposition.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/symmetricschurdecomposition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
pub struct SymmetricSchurDecomposition {
  diagonal : QlArray
  eigen_vectors : Matrix
}

///|
pub fn SymmetricSchurDecomposition::new(
  s : Matrix,
) -> SymmetricSchurDecomposition raise @base.QlError {
  let size = s.rows()
  @base.ql_require(size > 0 && s.columns() > 0, "null matrix given")
  @base.ql_require(size == s.columns(), "input matrix must be square")
  let diagonal = QlArray::new(size)
  let vectors = Matrix::new(size, size)
  for i in 0..<size {
    diagonal.set(i, s[(i, i)])
    vectors.set((i, i), 1.0)
  }
  let ss = s.copy()
  let tmp_diag = diagonal.copy()
  let accumulate = QlArray::new(size)
  let mut iteration = 1
  let mut looping = true
  while iteration <= 100 && looping {
    let mut sum = 0.0
    for a in 0..<(size - 1) {
      for b in (a + 1)..<size {
        sum = sum + ss[(a, b)].abs()
      }
    }
    if sum == 0.0 {
      looping = false
    } else {
      let threshold = if iteration < 5 {
        0.2 * sum / (size * size).to_double()
      } else {
        0.0
      }
      for j in 0..<(size - 1) {
        for k in (j + 1)..<size {
          let smll = ss[(j, k)].abs()
          if iteration > 5 &&
            smll < 1.0e-15 * diagonal[j].abs() &&
            smll < 1.0e-15 * diagonal[k].abs() {
            ss.set((j, k), 0.0)
          } else if smll > threshold {
            let mut heig = diagonal[k] - diagonal[j]
            let tang = if smll < 1.0e-15 * heig.abs() {
              ss[(j, k)] / heig
            } else {
              let beta = 0.5 * heig / ss[(j, k)]
              let magnitude = 1.0 / (beta.abs() + (1.0 + beta * beta).sqrt())
              if beta < 0.0 {
                -magnitude
              } else {
                magnitude
              }
            }
            let cosin = 1.0 / (1.0 + tang * tang).sqrt()
            let sine = tang * cosin
            let rho = sine / (1.0 + cosin)
            heig = tang * ss[(j, k)]
            accumulate.set(j, accumulate[j] - heig)
            accumulate.set(k, accumulate[k] + heig)
            diagonal.set(j, diagonal[j] - heig)
            diagonal.set(k, diagonal[k] + heig)
            ss.set((j, k), 0.0)
            for l in 0..<j {
              jacobi_rotate(ss, rho, sine, l, j, l, k)
            }
            for l in (j + 1)..<k {
              jacobi_rotate(ss, rho, sine, j, l, l, k)
            }
            for l in (k + 1)..<size {
              jacobi_rotate(ss, rho, sine, j, l, k, l)
            }
            for l in 0..<size {
              jacobi_rotate(vectors, rho, sine, l, j, l, k)
            }
          }
        }
      }
      for k in 0..<size {
        tmp_diag.set(k, tmp_diag[k] + accumulate[k])
        diagonal.set(k, tmp_diag[k])
        accumulate.set(k, 0.0)
      }
    }
    iteration += 1
  }
  @base.ql_ensure(iteration <= 100, "Too many iterations (100) reached")
  let order = Array::makei(size, i => i)
  order.sort_by((i, j) => {
    if diagonal[i] > diagonal[j] {
      -1
    } else if diagonal[i] < diagonal[j] {
      1
    } else {
      0
    }
  })
  let sorted = QlArray::new(size)
  let sorted_vectors = Matrix::new(size, size)
  let max_ev = diagonal[order[0]]
  for col in 0..<size {
    let old = order[col]
    let value = diagonal[old]
    sorted.set(col, if (value / max_ev).abs() < 1.0e-16 { 0.0 } else { value })
    let sign = if vectors[(0, old)] < 0.0 { -1.0 } else { 1.0 }
    for row in 0..<size {
      sorted_vectors.set((row, col), sign * vectors[(row, old)])
    }
  }
  { diagonal: sorted, eigen_vectors: sorted_vectors, }
}

///|
fn jacobi_rotate(
  m : Matrix,
  rot : Double,
  dil : Double,
  j1 : Int32,
  k1 : Int32,
  j2 : Int32,
  k2 : Int32,
) -> Unit {
  let x1 = m[(j1, k1)]
  let x2 = m[(j2, k2)]
  m.set((j1, k1), x1 - dil * (x2 + x1 * rot))
  m.set((j2, k2), x2 + dil * (x1 - x2 * rot))
}

///|
pub fn SymmetricSchurDecomposition::eigenvalues(
  self : SymmetricSchurDecomposition,
) -> QlArray {
  self.diagonal.copy()
}

///|
pub fn SymmetricSchurDecomposition::eigenvectors(
  self : SymmetricSchurDecomposition,
) -> Matrix {
  self.eigen_vectors.copy()
}
