// Ported from QuantLib v1.44 `ql/math/richardsonextrapolation.hpp` and `.cpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Klaus Spanderen

///|
/// Extrapolates a function to a zero step size using Richardson's method.
pub struct RichardsonExtrapolation {
  function : (Double) -> Double raise
  delta_h : Double
  f_delta_h : Double
  order : Double
}

///|
pub fn RichardsonExtrapolation::new(
  function : (Double) -> Double raise,
  delta_h : Double,
  order~ : Double = @base.null(),
) -> RichardsonExtrapolation raise {
  { function, delta_h, f_delta_h: function(delta_h), order, }
}

///|
pub fn RichardsonExtrapolation::evaluate_known_order(
  self : RichardsonExtrapolation,
  t~ : Double = 2.0,
) -> Double raise {
  @base.ql_require(t > 1.0, "scaling factor must be greater than 1")
  @base.ql_require(
    !@base.is_null(self.order),
    "order of convergence must be known",
  )
  let tk = @core_math.pow(t, self.order)
  (tk * (self.function)(self.delta_h / t) - self.f_delta_h) / (tk - 1.0)
}

///|
pub fn RichardsonExtrapolation::evaluate_unknown_order(
  self : RichardsonExtrapolation,
  t : Double,
  s : Double,
) -> Double raise {
  @base.ql_require(t > 1.0 && s > 1.0, "scaling factors must be greater than 1")
  @base.ql_require(t > s, "t must be greater than s")
  let ft = (self.function)(self.delta_h / t)
  let fs = (self.function)(self.delta_h / s)
  let equation = RichardsonEquation::{
    f_h: self.f_delta_h,
    f_t: ft,
    f_s: fs,
    t,
    s,
  }
  let step = 0.1
  let mut left = 0.05
  let mut fr = SolverFunction::value(equation, left + step)
  let mut fl = SolverFunction::value(equation, left)
  while fr * fl > 0.0 && left < 15.1 {
    left += step
    fl = fr
    fr = SolverFunction::value(equation, left + step)
  }
  @base.ql_require(left < 15.1, "could not estimate the order of convergence")
  let equation_function : &SolverFunction = equation
  let order = Brent::new().solve_with_bracket(
    equation_function,
    1.0e-8,
    left + 0.5 * step,
    left,
    left + step,
  )
  let ts = @core_math.pow(s, order)
  (ts * fs - self.f_delta_h) / (ts - 1.0)
}

///|
priv struct RichardsonEquation {
  f_h : Double
  f_t : Double
  f_s : Double
  t : Double
  s : Double
}

///|
impl SolverFunction for RichardsonEquation with fn value(self, k) {
  self.f_t +
  (self.f_t - self.f_h) / (@core_math.pow(self.t, k) - 1.0) -
  self.f_s -
  (self.f_s - self.f_h) / (@core_math.pow(self.s, k) - 1.0)
}

///|
impl SolverFunction for RichardsonEquation with fn derivative(_, _) {
  None
}
