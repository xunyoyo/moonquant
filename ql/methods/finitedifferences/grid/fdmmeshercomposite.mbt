// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdmmeshercomposite.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdmmeshercomposite.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Composite multidimensional mesher backed by one one-dimensional mesher per axis.
pub struct FdmMesherComposite {
  priv base_ : FdmMesherBase
  priv meshers_ : Array[&Fdm1dMesher]
}

///|
pub fn FdmMesherComposite::new(
  meshers : Array[&Fdm1dMesher],
) -> FdmMesherComposite {
  let dimensions = meshers.map(fn(mesher) { mesher.size() })
  {
    base_: FdmMesherBase::new(FdmLinearOpLayout::new(dimensions)),
    meshers_: meshers.copy(),
  }
}

///|
pub fn FdmMesherComposite::with_layout(
  layout : FdmLinearOpLayout,
  meshers : Array[&Fdm1dMesher],
) -> FdmMesherComposite raise @base.QlError {
  let dimensions = layout.dim()
  @base.ql_require(
    meshers.length() <= dimensions.length(),
    "too many meshers for layout",
  )
  for i in 0..<meshers.length() {
    @base.ql_require(
      meshers[i].size() == dimensions[i],
      "size of 1d mesher \{i} does not fit to layout",
    )
  }
  { base_: FdmMesherBase::new(layout), meshers_: meshers.copy(), }
}

///|
pub fn FdmMesherComposite::one(mesher : &Fdm1dMesher) -> FdmMesherComposite {
  FdmMesherComposite::new([mesher])
}

///|
pub fn FdmMesherComposite::two(
  first : &Fdm1dMesher,
  second : &Fdm1dMesher,
) -> FdmMesherComposite {
  FdmMesherComposite::new([first, second])
}

///|
pub fn FdmMesherComposite::three(
  first : &Fdm1dMesher,
  second : &Fdm1dMesher,
  third : &Fdm1dMesher,
) -> FdmMesherComposite {
  FdmMesherComposite::new([first, second, third])
}

///|
pub fn FdmMesherComposite::four(
  first : &Fdm1dMesher,
  second : &Fdm1dMesher,
  third : &Fdm1dMesher,
  fourth : &Fdm1dMesher,
) -> FdmMesherComposite {
  FdmMesherComposite::new([first, second, third, fourth])
}

///|
/// Returns a copy of the mesher list (K0033).
pub fn FdmMesherComposite::get_fdm1d_meshers(
  self : FdmMesherComposite,
) -> Array[&Fdm1dMesher] {
  self.meshers_.copy()
}

///|
pub impl FdmMesher for FdmMesherComposite with fn base(self) {
  self.base_
}

///|
pub extend FdmMesherComposite with FdmMesher::{
  dplus,
  dminus,
  location,
  locations,
  layout,
}

///|
pub impl FdmMesher for FdmMesherComposite with fn dplus(self, iter, direction) {
  self.meshers_[direction].dplus(iter.coordinates()[direction])
}

///|
pub impl FdmMesher for FdmMesherComposite with fn dminus(self, iter, direction) {
  self.meshers_[direction].dminus(iter.coordinates()[direction])
}

///|
pub impl FdmMesher for FdmMesherComposite with fn location(
  self,
  iter,
  direction,
) {
  self.meshers_[direction].location(iter.coordinates()[direction])
}

///|
pub impl FdmMesher for FdmMesherComposite with fn locations(self, direction) {
  let layout = self.base_.layout()
  let result = FixedArray::make(layout.size(), 0.0)
  let iter = layout.begin()
  let end = layout.end()
  if iter == end {
    return @linear_algebra.QlArray::from_buffer(result)
  }
  let points = self.meshers_[direction].locations()
  while iter != end {
    result[iter.index()] = points[iter.coordinates()[direction]]
    iter.next()
  }
  @linear_algebra.QlArray::from_buffer(result)
}
