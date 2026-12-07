// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/uniformgridmesher.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/uniformgridmesher.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Uniform grid over a multidimensional layout.
pub struct UniformGridMesher {
  priv base_ : FdmMesherBase
  priv dx_ : Array[Double]
  priv locations_ : Array[Array[Double]]
}

///|
pub fn UniformGridMesher::new(
  layout : FdmLinearOpLayout,
  boundaries : Array[(Double, Double)],
) -> UniformGridMesher raise @base.QlError {
  let dimensions = layout.dim()
  @base.ql_require(
    boundaries.length() == dimensions.length(),
    "inconsistent boundaries given",
  )
  let dx = Array::make(dimensions.length(), 0.0)
  let locations = Array::make(dimensions.length(), [])
  for direction in 0..<dimensions.length() {
    let (start, end) = boundaries[direction]
    dx[direction] = (end - start) / (dimensions[direction] - 1).to_double()
    locations[direction] = Array::make(dimensions[direction], 0.0)
    for i in 0..<dimensions[direction] {
      locations[direction][i] = start + i.to_double() * dx[direction]
    }
  }
  { base_: FdmMesherBase::new(layout), dx_: dx, locations_: locations, }
}

///|
pub impl FdmMesher for UniformGridMesher with fn base(self) {
  self.base_
}

///|
pub extend UniformGridMesher with FdmMesher::{
  dplus,
  dminus,
  location,
  locations,
  layout,
}

///|
pub impl FdmMesher for UniformGridMesher with fn dplus(self, _iter, direction) {
  self.dx_[direction]
}

///|
pub impl FdmMesher for UniformGridMesher with fn dminus(self, _iter, direction) {
  self.dx_[direction]
}

///|
pub impl FdmMesher for UniformGridMesher with fn location(self, iter, direction) {
  self.locations_[direction][iter.coordinates()[direction]]
}

///|
pub impl FdmMesher for UniformGridMesher with fn locations(self, direction) {
  let layout = self.base_.layout()
  let result = FixedArray::make(layout.size(), 0.0)
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    result[iter.index()] = self.locations_[direction][iter.coordinates()[direction]]
    iter.next()
  }
  @linear_algebra.QlArray::from_buffer(result)
}
