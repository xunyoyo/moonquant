// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/ninepointlinearop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/ninepointlinearop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Nine-point stencil operator on two dimensions of an FDM mesher.
pub struct NinePointLinearOp {
  priv mut d0_ : Int32
  priv mut d1_ : Int32
  priv mut mesher_ : &FdmMesher
  priv mut indices_ : Array[Array[Int32]]
  priv mut coefficients_ : Array[Array[Double]]
}

///|
pub fn NinePointLinearOp::new(
  d0 : Int32,
  d1 : Int32,
  mesher : &FdmMesher,
) -> NinePointLinearOp raise @base.QlError {
  let dimensions = mesher.layout().dim()
  @base.ql_require(
    d0 != d1 &&
    d0 >= 0 &&
    d1 >= 0 &&
    d0 < dimensions.length() &&
    d1 < dimensions.length(),
    "inconsistent derivative directions",
  )
  let size = mesher.layout().size()
  let indices : Array[Array[Int32]] = []
  let coefficients : Array[Array[Double]] = []
  for _ in 0..<9 {
    indices.push(Array::make(size, 0))
    coefficients.push(Array::make(size, 0.0))
  }
  let layout = mesher.layout()
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    let i = iter.index()
    indices[0][i] = layout.neighbourhood_2d(iter, d0, -1, d1, -1)
    indices[1][i] = layout.neighbourhood(iter, d0, -1)
    indices[2][i] = layout.neighbourhood_2d(iter, d0, -1, d1, 1)
    indices[3][i] = layout.neighbourhood(iter, d1, -1)
    indices[4][i] = i
    indices[5][i] = layout.neighbourhood(iter, d1, 1)
    indices[6][i] = layout.neighbourhood_2d(iter, d0, 1, d1, -1)
    indices[7][i] = layout.neighbourhood(iter, d0, 1)
    indices[8][i] = layout.neighbourhood_2d(iter, d0, 1, d1, 1)
    iter.next()
  }
  {
    d0_: d0,
    d1_: d1,
    mesher_: mesher,
    indices_: indices,
    coefficients_: coefficients,
  }
}

///|
/// Sets a stencil coefficient. C++ exposes these arrays to derived classes as protected state.
pub fn NinePointLinearOp::set_coefficient(
  self : NinePointLinearOp,
  stencil : Int32,
  index : Int32,
  value : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(stencil >= 0 && stencil < 9, "stencil index out of range")
  @base.ql_require(
    index >= 0 && index < self.coefficients_[stencil].length(),
    "grid index out of range",
  )
  self.coefficients_[stencil][index] = value
}

///|
/// Copies the stencil arrays while retaining the shared mesher.
pub fn NinePointLinearOp::copy(self : NinePointLinearOp) -> NinePointLinearOp {
  {
    d0_: self.d0_,
    d1_: self.d1_,
    mesher_: self.mesher_,
    indices_: self.indices_.map(fn(indices) { indices.copy() }),
    coefficients_: self.coefficients_.map(fn(values) { values.copy() }),
  }
}

///|
/// Assigns an independent copy of another operator's stencil arrays.
pub fn NinePointLinearOp::assign(
  self : NinePointLinearOp,
  other : NinePointLinearOp,
) -> Unit {
  self.d0_ = other.d0_
  self.d1_ = other.d1_
  self.mesher_ = other.mesher_
  self.indices_ = other.indices_.map(fn(indices) { indices.copy() })
  self.coefficients_ = other.coefficients_.map(fn(values) { values.copy() })
}

///|
pub fn NinePointLinearOp::apply(
  self : NinePointLinearOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let size = self.mesher_.layout().size()
  @base.ql_require(values.length() == size, "inconsistent length of r")
  let result = @linear_algebra.QlArray::new(size)
  for i in 0..<size {
    let mut value = self.coefficients_[0][i] * values[self.indices_[0][i]]
    for stencil in 1..<9 {
      value += self.coefficients_[stencil][i] *
        values[self.indices_[stencil][i]]
    }
    result[i] = value
  }
  result
}

///|
pub fn NinePointLinearOp::mult(
  self : NinePointLinearOp,
  values : @linear_algebra.QlArray,
) -> NinePointLinearOp raise @base.QlError {
  let size = self.mesher_.layout().size()
  @base.ql_require(values.length() >= size, "inconsistent length of multiplier")
  let result = NinePointLinearOp::new(self.d0_, self.d1_, self.mesher_)
  for stencil in 0..<9 {
    for i in 0..<size {
      result.coefficients_[stencil][i] = self.coefficients_[stencil][i] *
        values[i]
    }
  }
  result
}

///|
pub fn NinePointLinearOp::swap(
  self : NinePointLinearOp,
  other : NinePointLinearOp,
) -> Unit {
  let d0 = self.d0_
  self.d0_ = other.d0_
  other.d0_ = d0
  let d1 = self.d1_
  self.d1_ = other.d1_
  other.d1_ = d1
  let mesher = self.mesher_
  self.mesher_ = other.mesher_
  other.mesher_ = mesher
  let indices = self.indices_
  self.indices_ = other.indices_
  other.indices_ = indices
  let coefficients = self.coefficients_
  self.coefficients_ = other.coefficients_
  other.coefficients_ = coefficients
}

///|
pub fn NinePointLinearOp::to_matrix(
  self : NinePointLinearOp,
) -> @linear_algebra.SparseMatrix raise @base.QlError {
  let size = self.mesher_.layout().size()
  let matrix = @linear_algebra.SparseMatrix::new(size, size)
  for row in 0..<size {
    for stencil in 0..<9 {
      let column = self.indices_[stencil][row]
      let previous = match matrix.values.get((row, column)) {
        Some(value) => value
        None => 0.0
      }
      matrix.set(row, column, previous + self.coefficients_[stencil][row])
    }
  }
  matrix
}

///|
pub impl FdmLinearOp for NinePointLinearOp with fn apply(self, values) {
  self.apply(values)
}

///|
pub impl FdmLinearOp for NinePointLinearOp with fn to_matrix(self) {
  self.to_matrix()
}
