// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdmmesher.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Base state for multidimensional FDM meshers.
/// C++ shared_ptr ownership is represented by a value field. MoonBit has no
/// shared ownership semantics, so callers needing an independent copy copy it.
pub struct FdmMesherBase {
  priv layout_ : FdmLinearOpLayout
}

///|
pub fn FdmMesherBase::new(layout : FdmLinearOpLayout) -> FdmMesherBase {
  { layout_: layout, }
}

///|
/// Returns a copy of the layout value (K0033). Its API exposes no mutators.
pub fn FdmMesherBase::layout(self : FdmMesherBase) -> FdmLinearOpLayout {
  self.layout_
}

///|
pub(open) trait FdmMesher {
  fn base(Self) -> FdmMesherBase
  fn dplus(Self, FdmLinearOpIterator, Int32) -> Double
  fn dminus(Self, FdmLinearOpIterator, Int32) -> Double
  fn location(Self, FdmLinearOpIterator, Int32) -> Double
  fn locations(Self, Int32) -> @linear_algebra.QlArray
  fn layout(Self) -> FdmLinearOpLayout = _
}

///|
impl FdmMesher with fn layout(self) {
  self.base().layout()
}
