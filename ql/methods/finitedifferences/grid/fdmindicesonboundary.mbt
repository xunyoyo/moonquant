// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmindicesonboundary.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmindicesonboundary.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Selects the flattened layout indices on one side of a coordinate boundary.
pub struct FdmIndicesOnBoundary {
  priv indices_ : Array[Int32]
}

///|
pub fn FdmIndicesOnBoundary::new(
  layout : FdmLinearOpLayout,
  direction : Int32,
  side : @legacy.Side,
) -> FdmIndicesOnBoundary raise @base.QlError {
  let dimensions = layout.dim()
  @base.ql_require(
    direction >= 0 && direction < dimensions.length(),
    "boundary direction out of range",
  )
  let mut hyper_size = 1
  for i in 0..<dimensions.length() {
    if i != direction {
      hyper_size *= dimensions[i]
    }
  }
  let indices = Array::make(hyper_size, 0)
  let mut i = 0
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    let coordinate = iter.coordinates()[direction]
    let on_side = match side {
      @legacy.Lower => coordinate == 0
      @legacy.Upper => coordinate == dimensions[direction] - 1
      @legacy.None => false
    }
    if on_side {
      @base.ql_require(hyper_size > i, "index missmatch")
      indices[i] = iter.index()
      i += 1
    }
    iter.next()
  }
  { indices_: indices, }
}

///|
/// Returns an independent copy of the selected indices (K0033).
pub fn FdmIndicesOnBoundary::get_indices(
  self : FdmIndicesOnBoundary,
) -> Array[Int32] {
  self.indices_.copy()
}
