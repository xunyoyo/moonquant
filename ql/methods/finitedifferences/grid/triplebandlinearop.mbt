// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/triplebandlinearop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/triplebandlinearop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen
// Copyright (C) 2014 Johannes Göttker-Schnetmann

///|
/// State shared by TripleBandLinearOp and its C++ subclasses.
/// The arrays correspond to protected members in QuantLib.
pub struct TripleBandLinearOpBase {
  priv direction_ : Int32
  priv i0_ : Array[Int32]
  priv i2_ : Array[Int32]
  priv reverse_index_ : Array[Int32]
  priv lower_ : Array[Double]
  priv diag_ : Array[Double]
  priv upper_ : Array[Double]
  priv temp_ : Array[Double]
  priv mesher_ : &FdmMesher
}

///|
/// Tridiagonal operator along one direction of a multidimensional mesher.
pub struct TripleBandLinearOp {
  priv mut base_ : TripleBandLinearOpBase
}

///|
pub fn TripleBandLinearOpBase::new(
  direction : Int32,
  mesher : &FdmMesher,
) -> TripleBandLinearOpBase {
  let layout = mesher.layout()
  let size = layout.size()
  let dimensions = layout.dim()
  let reordered_dimensions = dimensions.copy()
  reordered_dimensions.swap(0, direction)
  let reordered_spacing = FdmLinearOpLayout::new(reordered_dimensions).spacing()
  reordered_spacing.swap(0, direction)
  let i0 = Array::make(size, 0)
  let i2 = Array::make(size, 0)
  let reverse_index = Array::make(size, 0)
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    let index = iter.index()
    i0[index] = layout.neighbourhood(iter, direction, -1)
    i2[index] = layout.neighbourhood(iter, direction, 1)
    let coordinates = iter.coordinates()
    let mut reordered_index = 0
    for i in 0..<coordinates.length() {
      reordered_index += coordinates[i] * reordered_spacing[i]
    }
    reverse_index[reordered_index] = index
    iter.next()
  }
  {
    direction_: direction,
    i0_: i0,
    i2_: i2,
    reverse_index_: reverse_index,
    lower_: Array::make(size, 0.0),
    diag_: Array::make(size, 0.0),
    upper_: Array::make(size, 0.0),
    temp_: Array::make(size, 0.0),
    mesher_: mesher,
  }
}

///|
pub fn TripleBandLinearOp::new(
  direction : Int32,
  mesher : &FdmMesher,
) -> TripleBandLinearOp {
  { base_: TripleBandLinearOpBase::new(direction, mesher), }
}

///|
/// Creates an independent coefficient and workspace copy while sharing the mesher.
pub fn TripleBandLinearOp::copy(
  self : TripleBandLinearOp,
) -> TripleBandLinearOp {
  let base = self.base_
  {
    base_: {
      direction_: base.direction_,
      i0_: base.i0_.copy(),
      i2_: base.i2_.copy(),
      reverse_index_: base.reverse_index_.copy(),
      lower_: base.lower_.copy(),
      diag_: base.diag_.copy(),
      upper_: base.upper_.copy(),
      temp_: Array::make(base.temp_.length(), 0.0),
      mesher_: base.mesher_,
    },
  }
}

///|
/// Replaces the operator state with an independent copy of another operator.
pub fn TripleBandLinearOp::assign(
  self : TripleBandLinearOp,
  other : TripleBandLinearOp,
) -> Unit {
  self.base_ = other.copy().base_
}

///|
pub fn TripleBandLinearOp::base(
  self : TripleBandLinearOp,
) -> TripleBandLinearOpBase {
  self.base_
}

///|
pub fn TripleBandLinearOpBase::direction(
  self : TripleBandLinearOpBase,
) -> Int32 {
  self.direction_
}

///|
pub fn TripleBandLinearOpBase::mesher(
  self : TripleBandLinearOpBase,
) -> &FdmMesher {
  self.mesher_
}

///|
pub fn TripleBandLinearOpBase::lower(
  self : TripleBandLinearOpBase,
) -> Array[Double] {
  self.lower_.copy()
}

///|
pub fn TripleBandLinearOpBase::diag(
  self : TripleBandLinearOpBase,
) -> Array[Double] {
  self.diag_.copy()
}

///|
pub fn TripleBandLinearOpBase::upper(
  self : TripleBandLinearOpBase,
) -> Array[Double] {
  self.upper_.copy()
}

///|
pub fn TripleBandLinearOpBase::i0(
  self : TripleBandLinearOpBase,
) -> Array[Int32] {
  self.i0_.copy()
}

///|
pub fn TripleBandLinearOpBase::i2(
  self : TripleBandLinearOpBase,
) -> Array[Int32] {
  self.i2_.copy()
}

///|
pub fn TripleBandLinearOpBase::reverse_index(
  self : TripleBandLinearOpBase,
) -> Array[Int32] {
  self.reverse_index_.copy()
}

///|
pub fn TripleBandLinearOpBase::temp(
  self : TripleBandLinearOpBase,
) -> Array[Double] {
  self.temp_.copy()
}

///|
pub fn TripleBandLinearOpBase::set_lower(
  self : TripleBandLinearOpBase,
  index : Int32,
  value : Double,
) -> Unit {
  self.lower_[index] = value
}

///|
pub fn TripleBandLinearOpBase::set_diag(
  self : TripleBandLinearOpBase,
  index : Int32,
  value : Double,
) -> Unit {
  self.diag_[index] = value
}

///|
pub fn TripleBandLinearOpBase::set_upper(
  self : TripleBandLinearOpBase,
  index : Int32,
  value : Double,
) -> Unit {
  self.upper_[index] = value
}

///|
pub fn TripleBandLinearOpBase::set_temp(
  self : TripleBandLinearOpBase,
  index : Int32,
  value : Double,
) -> Unit {
  self.temp_[index] = value
}

///|
pub fn TripleBandLinearOp::swap(
  self : TripleBandLinearOp,
  other : TripleBandLinearOp,
) -> Unit {
  let base = self.base_
  self.base_ = other.base_
  other.base_ = base
}

///|
pub fn TripleBandLinearOp::axpyb(
  self : TripleBandLinearOp,
  a : @linear_algebra.QlArray,
  x : TripleBandLinearOp,
  y : TripleBandLinearOp,
  b : @linear_algebra.QlArray,
) -> Unit {
  let size = self.base_.mesher_.layout().size()
  let a_increment = if a.is_empty() || a.length() == 1 { 0 } else { 1 }
  let b_increment = if b.is_empty() || b.length() == 1 { 0 } else { 1 }
  if a.is_empty() {
    if b.is_empty() {
      for i in 0..<size {
        self.base_.diag_[i] = y.base_.diag_[i]
        self.base_.lower_[i] = y.base_.lower_[i]
        self.base_.upper_[i] = y.base_.upper_[i]
      }
    } else {
      for i in 0..<size {
        self.base_.diag_[i] = y.base_.diag_[i] + b[i * b_increment]
        self.base_.lower_[i] = y.base_.lower_[i]
        self.base_.upper_[i] = y.base_.upper_[i]
      }
    }
  } else if b.is_empty() {
    for i in 0..<size {
      let scale = a[i * a_increment]
      self.base_.diag_[i] = y.base_.diag_[i] + scale * x.base_.diag_[i]
      self.base_.lower_[i] = y.base_.lower_[i] + scale * x.base_.lower_[i]
      self.base_.upper_[i] = y.base_.upper_[i] + scale * x.base_.upper_[i]
    }
  } else {
    for i in 0..<size {
      let scale = a[i * a_increment]
      self.base_.diag_[i] = y.base_.diag_[i] +
        scale * x.base_.diag_[i] +
        b[i * b_increment]
      self.base_.lower_[i] = y.base_.lower_[i] + scale * x.base_.lower_[i]
      self.base_.upper_[i] = y.base_.upper_[i] + scale * x.base_.upper_[i]
    }
  }
}

///|
pub fn TripleBandLinearOp::add(
  self : TripleBandLinearOp,
  other : TripleBandLinearOp,
) -> TripleBandLinearOp {
  let result = TripleBandLinearOp::new(
    self.base_.direction_,
    self.base_.mesher_,
  )
  let size = self.base_.mesher_.layout().size()
  for i in 0..<size {
    result.base_.lower_[i] = self.base_.lower_[i] + other.base_.lower_[i]
    result.base_.diag_[i] = self.base_.diag_[i] + other.base_.diag_[i]
    result.base_.upper_[i] = self.base_.upper_[i] + other.base_.upper_[i]
  }
  result
}

///|
pub fn TripleBandLinearOp::mult(
  self : TripleBandLinearOp,
  values : @linear_algebra.QlArray,
) -> TripleBandLinearOp {
  let result = TripleBandLinearOp::new(
    self.base_.direction_,
    self.base_.mesher_,
  )
  let size = self.base_.mesher_.layout().size()
  for i in 0..<size {
    let scale = values[i]
    result.base_.lower_[i] = self.base_.lower_[i] * scale
    result.base_.diag_[i] = self.base_.diag_[i] * scale
    result.base_.upper_[i] = self.base_.upper_[i] * scale
  }
  result
}

///|
/// Multiplies on the right by a diagonal matrix.
pub fn TripleBandLinearOp::multR(
  self : TripleBandLinearOp,
  values : @linear_algebra.QlArray,
) -> TripleBandLinearOp raise @base.QlError {
  let size = self.base_.mesher_.layout().size()
  @base.ql_require(values.length() == size, "inconsistent size of rhs")
  let result = TripleBandLinearOp::new(
    self.base_.direction_,
    self.base_.mesher_,
  )
  for i in 0..<size {
    let lower_scale = if i > 0 { values[i - 1] } else { 1.0 }
    let diagonal_scale = values[i]
    let upper_scale = if i < size - 1 { values[i + 1] } else { 1.0 }
    result.base_.lower_[i] = self.base_.lower_[i] * lower_scale
    result.base_.diag_[i] = self.base_.diag_[i] * diagonal_scale
    result.base_.upper_[i] = self.base_.upper_[i] * upper_scale
  }
  result
}

///|
pub fn TripleBandLinearOp::add_diagonal(
  self : TripleBandLinearOp,
  values : @linear_algebra.QlArray,
) -> TripleBandLinearOp {
  let result = TripleBandLinearOp::new(
    self.base_.direction_,
    self.base_.mesher_,
  )
  let size = self.base_.mesher_.layout().size()
  for i in 0..<size {
    result.base_.lower_[i] = self.base_.lower_[i]
    result.base_.diag_[i] = self.base_.diag_[i] + values[i]
    result.base_.upper_[i] = self.base_.upper_[i]
  }
  result
}

///|
pub fn TripleBandLinearOp::apply(
  self : TripleBandLinearOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let size = self.base_.mesher_.layout().size()
  @base.ql_require(values.length() == size, "inconsistent length of r")
  let result = @linear_algebra.QlArray::new(size)
  for i in 0..<size {
    result[i] = values[self.base_.i0_[i]] * self.base_.lower_[i] +
      values[i] * self.base_.diag_[i] +
      values[self.base_.i2_[i]] * self.base_.upper_[i]
  }
  result
}

///|
pub fn TripleBandLinearOp::to_matrix(
  self : TripleBandLinearOp,
) -> @linear_algebra.SparseMatrix raise @base.QlError {
  let size = self.base_.mesher_.layout().size()
  let result = @linear_algebra.SparseMatrix::new(size, size)
  for i in 0..<size {
    let lower_column = self.base_.i0_[i]
    let lower_previous = result.values.get((i, lower_column)).unwrap_or(0.0)
    result.set(i, lower_column, lower_previous + self.base_.lower_[i])
    let diagonal_previous = result.values.get((i, i)).unwrap_or(0.0)
    result.set(i, i, diagonal_previous + self.base_.diag_[i])
    let upper_column = self.base_.i2_[i]
    let upper_previous = result.values.get((i, upper_column)).unwrap_or(0.0)
    result.set(i, upper_column, upper_previous + self.base_.upper_[i])
  }
  result
}

///|
pub fn TripleBandLinearOp::solve_splitting(
  self : TripleBandLinearOp,
  rhs : @linear_algebra.QlArray,
  a : Double,
  b~ : Double = 1.0,
) -> @linear_algebra.QlArray raise @base.QlError {
  let size = self.base_.mesher_.layout().size()
  @base.ql_require(rhs.length() == size, "inconsistent size of rhs")
  let result = @linear_algebra.QlArray::new(size)
  let index = if self.base_.direction_ == 0 {
    fn(i) { i }
  } else {
    fn(i) { self.base_.reverse_index_[i] }
  }
  let first = index(0)
  let mut beta = a * self.base_.diag_[first] + b
  @base.ql_require(beta != 0.0, "division by zero")
  beta = 1.0 / beta
  result[first] = rhs[first] * beta
  let mut previous = first
  for j in 1..<size {
    let current = index(j)
    self.base_.temp_[j] = a * self.base_.upper_[previous] * beta
    beta = b +
      a *
      (
        self.base_.diag_[current] -
        self.base_.temp_[j] * self.base_.lower_[current]
      )
    @base.ql_ensure(beta != 0.0, "division by zero")
    beta = 1.0 / beta
    result[current] = (
        rhs[current] - a * self.base_.lower_[current] * result[previous]
      ) *
      beta
    previous = current
  }
  for j in 1..<(size - 1) {
    let reverse_j = size - 1 - j
    result[index(reverse_j)] -= self.base_.temp_[reverse_j + 1] *
      result[index(reverse_j + 1)]
  }
  result[index(0)] -= self.base_.temp_[1] * result[index(1)]
  result
}

///|
pub impl FdmLinearOp for TripleBandLinearOp with fn apply(self, values) {
  self.apply(values)
}

///|
pub impl FdmLinearOp for TripleBandLinearOp with fn to_matrix(self) {
  self.to_matrix()
}
