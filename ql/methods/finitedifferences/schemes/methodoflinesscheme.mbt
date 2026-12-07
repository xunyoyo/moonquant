// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/methodoflinesscheme.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/methodoflinesscheme.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Klaus Spanderen

///|
/// Method of lines scheme using adaptive Runge–Kutta integration.
pub struct MethodOfLinesScheme {
  priv mut dt : Double
  priv eps : Double
  priv rel_init_step_size : Double
  priv map : &@grid.FdmLinearOpComposite
  priv bc_set : BoundaryConditionSchemeHelper
}

///|
pub fn MethodOfLinesScheme::new(
  eps : Double,
  rel_init_step_size : Double,
  map : &@grid.FdmLinearOpComposite,
  bc_set~ : @grid.FdmBoundaryConditionSet = [],
) -> MethodOfLinesScheme {
  {
    dt: @base.null(),
    eps,
    rel_init_step_size,
    map,
    bc_set: BoundaryConditionSchemeHelper::new(bc_set),
  }
}

///|
pub fn MethodOfLinesScheme::set_step(
  self : MethodOfLinesScheme,
  dt : Double,
) -> Unit {
  self.dt = dt
}

///|
pub fn MethodOfLinesScheme::step(
  self : MethodOfLinesScheme,
  a : @linear_algebra.QlArray,
  t : Double,
) -> Unit raise {
  @base.ql_require(
    t - self.dt > -0.00000001,
    "a step towards negative time given",
  )
  let derivative : @ode.OdeFct[Double] = (time, values) => {
    self.map.set_time(time, time + 0.0001)
    self.bc_set.apply_before_applying(self.map)
    let result = @grid.FdmLinearOp::apply(
      self.map,
      @linear_algebra.QlArray::from_iter(values.iter()),
    )
    result.mul_scalar(-1.0).iter().to_array()
  }
  let solution = @ode.AdaptiveRungeKutta::new(
    eps=self.eps,
    h1=self.rel_init_step_size * self.dt,
  ).evaluate(derivative, a.iter().to_array(), t, (t - self.dt).max(0.0))
  let result = @linear_algebra.QlArray::from_iter(solution.iter())
  self.bc_set.apply_after_solving(result)
  for i in 0..<a.length() {
    a.set(i, result[i])
  }
}
