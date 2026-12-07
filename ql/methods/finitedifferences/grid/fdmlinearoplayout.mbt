// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmlinearoplayout.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmlinearoplayout.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Memory layout for a multidimensional finite-difference operator.
pub struct FdmLinearOpLayout {
  priv dim_ : Array[Int32]
  priv spacing_ : Array[Int32]
  priv size_ : Int32
}

///|
pub fn FdmLinearOpLayout::new(dimensions : Array[Int32]) -> FdmLinearOpLayout {
  let spacing = Array::make(dimensions.length(), 0)
  if dimensions.length() > 0 {
    spacing[0] = 1
    for i in 1..<dimensions.length() {
      spacing[i] = spacing[i - 1] * dimensions[i - 1]
    }
  }
  let size = if dimensions.length() == 0 {
    0
  } else {
    spacing[dimensions.length() - 1] * dimensions[dimensions.length() - 1]
  }
  { dim_: dimensions.copy(), spacing_: spacing, size_: size, }
}

///|
/// Returns a copy of dimensions so callers cannot mutate layout state (K0033).
pub fn FdmLinearOpLayout::dim(self : FdmLinearOpLayout) -> Array[Int32] {
  self.dim_.copy()
}

///|
/// Returns a copy of spacing so callers cannot mutate layout state (K0033).
pub fn FdmLinearOpLayout::spacing(self : FdmLinearOpLayout) -> Array[Int32] {
  self.spacing_.copy()
}

///|
pub fn FdmLinearOpLayout::size(self : FdmLinearOpLayout) -> Int32 {
  self.size_
}

///|
pub fn FdmLinearOpLayout::index(
  self : FdmLinearOpLayout,
  coordinates : Array[Int32],
) -> Int32 {
  let mut result = 0
  for i in 0..<coordinates.length() {
    result += coordinates[i] * self.spacing_[i]
  }
  result
}

///|
pub fn FdmLinearOpLayout::neighbourhood(
  self : FdmLinearOpLayout,
  iterator : FdmLinearOpIterator,
  dimension : Int32,
  offset : Int32,
) -> Int32 {
  let coordinates = iterator.coordinates()
  let base = iterator.index() -
    coordinates[dimension] * self.spacing_[dimension]
  let mut shifted = coordinates[dimension] + offset
  if shifted < 0 {
    shifted = -shifted
  } else if shifted >= self.dim_[dimension] {
    shifted = 2 * (self.dim_[dimension] - 1) - shifted
  }
  base + shifted * self.spacing_[dimension]
}

///|
pub fn FdmLinearOpLayout::neighbourhood_2d(
  self : FdmLinearOpLayout,
  iterator : FdmLinearOpIterator,
  first_dimension : Int32,
  first_offset : Int32,
  second_dimension : Int32,
  second_offset : Int32,
) -> Int32 {
  let coordinates = iterator.coordinates()
  let base = iterator.index() -
    coordinates[first_dimension] * self.spacing_[first_dimension] -
    coordinates[second_dimension] * self.spacing_[second_dimension]
  let mut first = coordinates[first_dimension] + first_offset
  if first < 0 {
    first = -first
  } else if first >= self.dim_[first_dimension] {
    first = 2 * (self.dim_[first_dimension] - 1) - first
  }
  let mut second = coordinates[second_dimension] + second_offset
  if second < 0 {
    second = -second
  } else if second >= self.dim_[second_dimension] {
    second = 2 * (self.dim_[second_dimension] - 1) - second
  }
  base +
  first * self.spacing_[first_dimension] +
  second * self.spacing_[second_dimension]
}

///|
pub fn FdmLinearOpLayout::iter_neighbourhood(
  self : FdmLinearOpLayout,
  iterator : FdmLinearOpIterator,
  dimension : Int32,
  offset : Int32,
) -> FdmLinearOpIterator {
  let coordinates = iterator.coordinates()
  let mut shifted = coordinates[dimension] + offset
  if shifted < 0 {
    shifted = -shifted
  } else if shifted >= self.dim_[dimension] {
    shifted = 2 * (self.dim_[dimension] - 1) - shifted
  }
  coordinates[dimension] = shifted
  FdmLinearOpIterator::with_state(
    self.dim_.copy(),
    coordinates,
    self.index(coordinates),
  )
}

///|
pub fn FdmLinearOpLayout::begin(
  self : FdmLinearOpLayout,
) -> FdmLinearOpIterator {
  FdmLinearOpIterator::with_dimensions(self.dim_.copy())
}

///|
pub fn FdmLinearOpLayout::end(self : FdmLinearOpLayout) -> FdmLinearOpIterator {
  FdmLinearOpIterator::new(index=self.size_)
}
