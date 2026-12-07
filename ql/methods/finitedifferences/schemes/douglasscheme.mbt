// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/douglasscheme.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/douglasscheme.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Klaus Spanderen

///|
/// Douglas ADI scheme for a composite finite-difference operator.
pub struct DouglasScheme {
  priv mut dt : Double
  priv theta : Double
  priv map : &@grid.FdmLinearOpComposite
  priv bc_set : BoundaryConditionSchemeHelper
}

///|
pub fn DouglasScheme::new(
  theta : Double,
  map : &@grid.FdmLinearOpComposite,
  bc_set~ : @grid.FdmBoundaryConditionSet = [],
) -> DouglasScheme {
  {
    dt: @base.null(),
    theta,
    map,
    bc_set: BoundaryConditionSchemeHelper::new(bc_set),
  }
}

///|
pub fn DouglasScheme::set_step(self : DouglasScheme, dt : Double) -> Unit {
  self.dt = dt
}

///|
pub fn DouglasScheme::step(
  self : DouglasScheme,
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
  let y = a + @grid.FdmLinearOp::apply(self.map, a).mul_scalar(self.dt)
  self.bc_set.apply_after_applying(y)
  let mut y = y
  for i in 0..<self.map.size() {
    let rhs = y -
      self.map.apply_direction(i, a).mul_scalar(self.theta * self.dt)
    y = self.map.solve_splitting(i, rhs, -self.theta * self.dt)
  }
  self.bc_set.apply_after_solving(y)
  for i in 0..<a.length() {
    a.set(i, y[i])
  }
}
