// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/hundsdorferscheme.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/hundsdorferscheme.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Klaus Spanderen

///|
/// Hundsdorfer ADI scheme for a composite finite-difference operator.
pub struct HundsdorferScheme {
  priv mut dt : Double
  priv theta : Double
  priv mu : Double
  priv map : &@grid.FdmLinearOpComposite
  priv bc_set : BoundaryConditionSchemeHelper
}

///|
pub fn HundsdorferScheme::new(
  theta : Double,
  mu : Double,
  map : &@grid.FdmLinearOpComposite,
  bc_set~ : @grid.FdmBoundaryConditionSet = [],
) -> HundsdorferScheme {
  {
    dt: @base.null(),
    theta,
    mu,
    map,
    bc_set: BoundaryConditionSchemeHelper::new(bc_set),
  }
}

///|
pub fn HundsdorferScheme::set_step(
  self : HundsdorferScheme,
  dt : Double,
) -> Unit {
  self.dt = dt
}

///|
pub fn HundsdorferScheme::step(
  self : HundsdorferScheme,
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
  let yt = y0 +
    @grid.FdmLinearOp::apply(self.map, y - a).mul_scalar(self.mu * self.dt)
  self.bc_set.apply_after_applying(yt)
  let mut yt = yt
  for i in 0..<self.map.size() {
    yt = self.map.solve_splitting(
      i,
      yt - self.map.apply_direction(i, y).mul_scalar(self.theta * self.dt),
      -self.theta * self.dt,
    )
  }
  self.bc_set.apply_after_solving(yt)
  for i in 0..<a.length() {
    a.set(i, yt[i])
  }
}
