// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/modifiedcraigsneydscheme.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/modifiedcraigsneydscheme.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Klaus Spanderen

///|
/// Modified Craig–Sneyd ADI scheme for a composite finite-difference operator.
pub struct ModifiedCraigSneydScheme {
  priv mut dt : Double
  priv theta : Double
  priv mu : Double
  priv map : &@grid.FdmLinearOpComposite
  priv bc_set : BoundaryConditionSchemeHelper
}

///|
pub fn ModifiedCraigSneydScheme::new(
  theta : Double,
  mu : Double,
  map : &@grid.FdmLinearOpComposite,
  bc_set~ : @grid.FdmBoundaryConditionSet = [],
) -> ModifiedCraigSneydScheme {
  {
    dt: @base.null(),
    theta,
    mu,
    map,
    bc_set: BoundaryConditionSchemeHelper::new(bc_set),
  }
}

///|
pub fn ModifiedCraigSneydScheme::set_step(
  self : ModifiedCraigSneydScheme,
  dt : Double,
) -> Unit {
  self.dt = dt
}

///|
pub fn ModifiedCraigSneydScheme::step(
  self : ModifiedCraigSneydScheme,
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
  let y0 = y.copy()
  let mut y = y
  for i in 0..<self.map.size() {
    y = self.map.solve_splitting(
      i,
      y - self.map.apply_direction(i, a).mul_scalar(self.theta * self.dt),
      -self.theta * self.dt,
    )
  }
  self.bc_set.apply_before_applying(self.map)
  let diff = y - a
  let yt = y0 +
    self.map.apply_mixed(diff).mul_scalar(self.mu * self.dt) +
    @grid.FdmLinearOp::apply(self.map, diff).mul_scalar(
      (0.5 - self.mu) * self.dt,
    )
  self.bc_set.apply_after_applying(yt)
  let mut yt = yt
  for i in 0..<self.map.size() {
    yt = self.map.solve_splitting(
      i,
      yt - self.map.apply_direction(i, a).mul_scalar(self.theta * self.dt),
      -self.theta * self.dt,
    )
  }
  self.bc_set.apply_after_solving(yt)
  for i in 0..<a.length() {
    a.set(i, yt[i])
  }
}
