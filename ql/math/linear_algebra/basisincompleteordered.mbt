// Ported from QuantLib v1.44 ql/math/matrixutilities/basisincompleteordered.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/basisincompleteordered.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2008 Mark Joshi

///|
pub struct BasisIncompleteOrdered {
  basis : Array[QlArray]
  euclidean_dimension : Int32
  workspace : QlArray
}

///|
pub fn BasisIncompleteOrdered::new(
  euclidean_dimension : Int32,
) -> BasisIncompleteOrdered raise @base.QlError {
  {
    basis: [],
    euclidean_dimension,
    workspace: QlArray::new(euclidean_dimension),
  }
}

///|
pub fn BasisIncompleteOrdered::add_vector(
  self : BasisIncompleteOrdered,
  new_vector : QlArray,
) -> Bool raise @base.QlError {
  @base.ql_require(
    new_vector.length() == self.euclidean_dimension,
    "missized vector passed to BasisIncompleteOrdered::addVector",
  )
  for i in 0..<self.euclidean_dimension {
    self.workspace.set(i, new_vector[i])
  }
  if self.basis.length() == self.euclidean_dimension {
    return false
  }
  for vector in self.basis {
    let mut inner = 0.0
    for k in 0..<self.euclidean_dimension {
      inner = inner + self.workspace[k] * vector[k]
    }
    for k in 0..<self.euclidean_dimension {
      self.workspace.set(k, self.workspace[k] - inner * vector[k])
    }
  }
  let mut norm_squared = 0.0
  for k in 0..<self.euclidean_dimension {
    norm_squared = norm_squared + self.workspace[k] * self.workspace[k]
  }
  let norm = norm_squared.sqrt()
  if norm < 1.0e-12 {
    return false
  }
  for k in 0..<self.euclidean_dimension {
    self.workspace.set(k, self.workspace[k] / norm)
  }
  self.basis.push(self.workspace.copy())
  true
}

///|
pub fn BasisIncompleteOrdered::basis_size(
  self : BasisIncompleteOrdered,
) -> Int32 {
  self.basis.length()
}

///|
pub fn BasisIncompleteOrdered::euclidean_dimension(
  self : BasisIncompleteOrdered,
) -> Int32 {
  self.euclidean_dimension
}

///|
pub fn BasisIncompleteOrdered::get_basis_as_rows_in_matrix(
  self : BasisIncompleteOrdered,
) -> Matrix raise @base.QlError {
  let result = Matrix::new(self.basis.length(), self.euclidean_dimension)
  for i in 0..<self.basis.length() {
    for j in 0..<self.euclidean_dimension {
      result.set((i, j), self.basis[i][j])
    }
  }
  result
}

///|
pub struct OrthogonalProjections {
  valid : Array[Bool]
  projected : Array[Array[Double]]
  number_valid : Int32
}

///|
pub fn OrthogonalProjections::new(
  original_vectors : Matrix,
  multiplier_cutoff : Double,
  tolerance : Double,
) -> OrthogonalProjections raise @base.QlError {
  let count = original_vectors.rows()
  let dimension = original_vectors.columns()
  let valid = Array::make(count, true)
  let projected = Array::makei(count, _ => Array::make(dimension, 0.0))
  let ortho = Matrix::new(count, dimension)
  for j in 0..<count {
    if valid[j] {
      for k in 0..<count {
        for m in 0..<dimension {
          ortho.set((k, m), original_vectors[(k, m)])
        }
        if k != j && valid[k] {
          for l in 0..<k {
            if valid[l] && l != j {
              let mut dot = 0.0
              for n in 0..<dimension {
                dot = dot + ortho[(k, n)] * ortho[(l, n)]
              }
              for n in 0..<dimension {
                ortho.set((k, n), ortho[(k, n)] - dot * ortho[(l, n)])
              }
            }
          }
          let mut norm2 = 0.0
          for m in 0..<dimension {
            norm2 = norm2 + ortho[(k, m)] * ortho[(k, m)]
          }
          let norm = norm2.sqrt()
          if norm < tolerance {
            valid[k] = false
          } else {
            for m in 0..<dimension {
              ortho.set((k, m), ortho[(k, m)] / norm)
            }
          }
        }
      }
      let mut previous_norm2 = 0.0
      for m in 0..<dimension {
        previous_norm2 = previous_norm2 +
          original_vectors[(j, m)] * original_vectors[(j, m)]
      }
      for r in 0..<count {
        if valid[r] && r != j {
          let mut dot = 0.0
          for s in 0..<dimension {
            dot = dot + ortho[(j, s)] * ortho[(r, s)]
          }
          for s in 0..<dimension {
            ortho.set((j, s), ortho[(j, s)] - dot * ortho[(r, s)])
          }
        }
      }
      let mut projection = 0.0
      for s in 0..<dimension {
        projection = projection + original_vectors[(j, s)] * ortho[(j, s)]
      }
      let multiplier = previous_norm2 / projection
      if multiplier.abs() < multiplier_cutoff {
        for t in 0..<dimension {
          projected[j][t] = ortho[(j, t)] * multiplier
        }
      } else {
        valid[j] = false
      }
    }
  }
  let mut number_valid = 0
  for flag in valid {
    if flag {
      number_valid += 1
    }
  }
  { valid, projected, number_valid, }
}

///|
pub fn OrthogonalProjections::valid_vectors(
  self : OrthogonalProjections,
) -> Array[Bool] {
  self.valid.copy()
}

///|
pub fn OrthogonalProjections::get_vector(
  self : OrthogonalProjections,
  index : Int32,
) -> Array[Double] {
  self.projected[index].copy()
}

///|
pub fn OrthogonalProjections::number_valid_vectors(
  self : OrthogonalProjections,
) -> Int32 {
  self.number_valid
}
