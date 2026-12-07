// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/expliciteulerscheme.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/expliciteulerscheme.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Klaus Spanderen

///|
/// Explicit Euler scheme for a composite finite-difference operator.
pub struct ExplicitEulerScheme {
  priv mut dt : Double
  priv map : &@grid.FdmLinearOpComposite
  priv bc_set : BoundaryConditionSchemeHelper
}

///|
pub fn ExplicitEulerScheme::new(
  map : &@grid.FdmLinearOpComposite,
  bc_set~ : @grid.FdmBoundaryConditionSet = [],
) -> ExplicitEulerScheme {
  { dt: @base.null(), map, bc_set: BoundaryConditionSchemeHelper::new(bc_set), }
}

///|
pub fn ExplicitEulerScheme::set_step(
  self : ExplicitEulerScheme,
  dt : Double,
) -> Unit {
  self.dt = dt
}

///|
pub fn ExplicitEulerScheme::step(
  self : ExplicitEulerScheme,
  a : @linear_algebra.QlArray,
  t : Double,
) -> Unit raise {
  @base.ql_require(
    t - self.dt > -0.00000001,
    "a step towards negative time given",
  )
  let start = (t - self.dt).max(0.0)
  self.map.set_time(start, t)
  self.bc_set.set_time(start)
  self.bc_set.apply_before_applying(self.map)
  a.add_assign(@grid.FdmLinearOp::apply(self.map, a).mul_scalar(self.dt))
  self.bc_set.apply_after_applying(a)
}
