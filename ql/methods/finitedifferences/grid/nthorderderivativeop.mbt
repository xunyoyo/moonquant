// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/nthorderderivativeop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/nthorderderivativeop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Klaus Spanderen

///|
/// Sparse finite-difference operator for an arbitrary derivative order.
pub struct NthOrderDerivativeOp {
  priv matrix_ : @linear_algebra.SparseMatrix
}

///|
pub fn NthOrderDerivativeOp::new(
  direction : Int32,
  order : Int32,
  number_of_points : Int32,
  mesher : &FdmMesher,
) -> NthOrderDerivativeOp raise @base.QlError {
  let layout = mesher.layout()
  let dimensions = layout.dim()
  @base.ql_require(
    direction >= 0 && direction < dimensions.length(),
    "derivative direction out of range",
  )
  let values = mesher.locations(direction).iter().collect()
  values.sort()
  let unique : Array[Double] = []
  for value in values {
    if unique.length() == 0 || unique[unique.length() - 1] != value {
      unique.push(value)
    }
  }
  let nx = dimensions[direction]
  @base.ql_require(
    unique.length() == nx,
    "inconsistent set of grid values in direction",
  )
  @base.ql_require(
    number_of_points > 1 && number_of_points <= nx,
    "inconsistent number of points",
  )
  let half_points = number_of_points / 2
  let is_even = number_of_points == 2 * half_points
  let matrix = @linear_algebra.SparseMatrix::new(layout.size(), layout.size())
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    let ix = iter.coordinates()[direction]
    let offset = max_int(0, half_points - ix) -
      max_int(0, half_points - (nx - (if is_even { 0 } else { 1 }) - ix))
    let first = ix - half_points + offset
    let x_offsets = @linear_algebra.QlArray::new(number_of_points)
    for j in 0..<number_of_points {
      x_offsets[j] = unique[first + j] - unique[ix]
    }
    let weights = NumericalDifferentiation::new(fn(x) { x }, order, x_offsets).weights()
    for j in 0..<number_of_points {
      let column = layout.neighbourhood(iter, direction, first - ix + j)
      matrix.set(iter.index(), column, weights[j])
    }
    iter.next()
  }
  { matrix_: matrix, }
}

///|
fn max_int(left : Int32, right : Int32) -> Int32 {
  if left > right {
    left
  } else {
    right
  }
}

///|
pub impl FdmLinearOp for NthOrderDerivativeOp with fn apply(self, values) {
  @linear_algebra.prod(self.matrix_, values)
}

///|
pub impl FdmLinearOp for NthOrderDerivativeOp with fn to_matrix(self) {
  let matrix = @linear_algebra.SparseMatrix::new(
    self.matrix_.rows,
    self.matrix_.columns,
  )
  for (row, column), value in self.matrix_.values {
    matrix.set(row, column, value)
  }
  matrix
}

///|
pub extend NthOrderDerivativeOp with FdmLinearOp::{apply, to_matrix}
