// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmlinearopiterator.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Iterator over a multidimensional FDM layout in dimension-zero-fastest order.
pub struct FdmLinearOpIterator {
  priv mut index_ : Int32
  priv mut dim_ : Array[Int32]
  priv mut coordinates_ : Array[Int32]
}

///|
pub fn FdmLinearOpIterator::new(index~ : Int32 = 0) -> FdmLinearOpIterator {
  { index_: index, dim_: [], coordinates_: [], }
}

///|
pub fn FdmLinearOpIterator::with_dimensions(
  dimensions : Array[Int32],
) -> FdmLinearOpIterator {
  {
    index_: 0,
    dim_: dimensions.copy(),
    coordinates_: Array::make(dimensions.length(), 0),
  }
}

///|
pub fn FdmLinearOpIterator::with_state(
  dimensions : Array[Int32],
  coordinates : Array[Int32],
  index : Int32,
) -> FdmLinearOpIterator {
  { index_: index, dim_: dimensions.copy(), coordinates_: coordinates.copy(), }
}

///|
pub fn FdmLinearOpIterator::index(self : FdmLinearOpIterator) -> Int32 {
  self.index_
}

///|
/// Compares linear indices, including for end iterators.
pub impl Eq for FdmLinearOpIterator with fn equal(self, other) {
  self.index_ == other.index_
}

///|
/// Returns a copy of coordinates so callers cannot mutate iterator state (K0033).
pub fn FdmLinearOpIterator::coordinates(
  self : FdmLinearOpIterator,
) -> Array[Int32] {
  self.coordinates_.copy()
}

///|
pub fn FdmLinearOpIterator::next(self : FdmLinearOpIterator) -> Unit {
  self.index_ += 1
  for i in 0..<self.dim_.length() {
    self.coordinates_[i] += 1
    if self.coordinates_[i] == self.dim_[i] {
      self.coordinates_[i] = 0
    } else {
      break
    }
  }
}

///|
pub fn FdmLinearOpIterator::swap(
  self : FdmLinearOpIterator,
  other : FdmLinearOpIterator,
) -> Unit {
  let index = self.index_
  self.index_ = other.index_
  other.index_ = index
  let dimensions = self.dim_
  self.dim_ = other.dim_
  other.dim_ = dimensions
  let coordinates = self.coordinates_
  self.coordinates_ = other.coordinates_
  other.coordinates_ = coordinates
}
