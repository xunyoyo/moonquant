// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/predefined1dmesher.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Klaus Spanderen

///|
/// One-dimensional mesher built from the supplied points.
pub struct Predefined1dMesher {
  base_ : Fdm1dMesherBase
}

///|
pub fn Predefined1dMesher::new(
  points : Array[Double],
) -> Predefined1dMesher raise @base.QlError {
  @base.ql_require(points.length() > 0, "grid points must not be empty")
  let base = Fdm1dMesherBase::new(points.length())
  for i in 0..<points.length() {
    base.set_location(i, points[i])
  }
  base.set_dplus(points.length() - 1, @base.null())
  base.set_dminus(0, @base.null())
  for i in 0..<(points.length() - 1) {
    let spacing = points[i + 1] - points[i]
    base.set_dplus(i, spacing)
    base.set_dminus(i + 1, spacing)
  }
  { base_: base, }
}

///|
pub impl Fdm1dMesher for Predefined1dMesher with fn base(self) {
  self.base_
}
