// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/uniform1dmesher.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// One-dimensional uniform grid mesher.
pub struct Uniform1dMesher {
  base_ : Fdm1dMesherBase
}

///|
pub fn Uniform1dMesher::new(
  start : Double,
  end : Double,
  size : Int32,
) -> Uniform1dMesher raise @base.QlError {
  @base.ql_require(end > start, "end must be larger than start")
  @base.ql_require(size > 0, "grid size must be positive")
  let base = Fdm1dMesherBase::new(size)
  let dx = (end - start) / (size - 1).to_double()
  for i in 0..<(size - 1) {
    base.set_location(i, start + i.to_double() * dx)
    base.set_dplus(i, dx)
    base.set_dminus(i + 1, dx)
  }
  base.set_location(size - 1, end)
  base.set_dplus(size - 1, @base.null())
  base.set_dminus(0, @base.null())
  { base_: base, }
}

///|
pub impl Fdm1dMesher for Uniform1dMesher with fn base(self) {
  self.base_
}
