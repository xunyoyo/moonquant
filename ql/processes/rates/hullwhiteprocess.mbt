// Ported from QuantLib v1.44 ql/processes/hullwhiteprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/hullwhiteprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Banca Profilo S.p.A.

///|
/// Hull-White one-factor process fitted to a yield curve.
pub struct HullWhiteProcess {
  priv base : @processes.StochasticProcess1DBase
  priv ou : @core.OrnsteinUhlenbeckProcess
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
  priv a : Double
  priv sigma : Double
}

///|
/// Hull-White process under a T-forward measure.
pub struct HullWhiteForwardProcess {
  priv base : ForwardMeasureProcess1DBase
  priv ou : @core.OrnsteinUhlenbeckProcess
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
  priv a : Double
  priv sigma : Double
}

///|
pub fn HullWhiteProcess::new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  a : Double,
  sigma : Double,
) -> HullWhiteProcess raise @base.QlError {
  @base.ql_require(a >= 0.0, "negative a given")
  @base.ql_require(sigma >= 0.0, "negative sigma given")
  let forward = hw_forward(term_structure, 0.0)
  {
    base: @processes.StochasticProcess1DBase::new(),
    ou: @core.OrnsteinUhlenbeckProcess::new(a, sigma, x0=forward),
    term_structure,
    a,
    sigma,
  }
}

///|
pub fn HullWhiteForwardProcess::new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  a : Double,
  sigma : Double,
) -> HullWhiteForwardProcess raise @base.QlError {
  let forward = hw_forward(term_structure, 0.0)
  {
    base: ForwardMeasureProcess1DBase::new(),
    ou: @core.OrnsteinUhlenbeckProcess::new(a, sigma, x0=forward),
    term_structure,
    a,
    sigma,
  }
}

///|
fn hw_forward(
  curve : @observe.Handle[&@yield.YieldTermStructure],
  t : Double,
) -> Double raise @base.QlError {
  @yield.YieldTermStructure::forward_rate_times(
    curve.get(),
    t,
    t,
    @curvebase.Continuous,
  ).rate()
}

///|
fn hw_alpha(
  self_a : Double,
  self_sigma : Double,
  curve : @observe.Handle[&@yield.YieldTermStructure],
  t : Double,
) -> Double raise @base.QlError {
  let ratio = if self_a > @base.QL_EPSILON {
    self_sigma / self_a * (1.0 - @math.exp(-self_a * t))
  } else {
    self_sigma * t
  }
  0.5 * ratio * ratio + hw_forward(curve, t)
}

///|
fn hw_drift(
  self_a : Double,
  self_sigma : Double,
  curve : @observe.Handle[&@yield.YieldTermStructure],
  t : Double,
  x : Double,
) -> Double raise @base.QlError {
  let shift = 0.0001
  let f = hw_forward(curve, t)
  let f_up = hw_forward(curve, t + shift)
  let alpha_drift = self_sigma *
    self_sigma /
    (2.0 * self_a) *
    (1.0 - @math.exp(-2.0 * self_a * t)) +
    self_a * f +
    (f_up - f) / shift
  -self_a * x + alpha_drift
}

///|
pub impl @observe.Observable for HullWhiteProcess with fn node(self) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteProcess with fn base_1d(
  self,
) {
  self.base
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteProcess with fn x0(self) raise @base.QlError {
  @processes.StochasticProcess1D::x0(self.ou)
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteProcess with fn drift(
  self,
  t,
  x,
) raise @base.QlError {
  hw_drift(self.a, self.sigma, self.term_structure, t, x)
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteProcess with fn diffusion(
  self,
  t,
  x,
) raise @base.QlError {
  @processes.StochasticProcess1D::diffusion(self.ou, t, x)
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteProcess with fn expectation(
  self,
  t0,
  x0,
  dt,
) raise @base.QlError {
  @processes.StochasticProcess1D::expectation(self.ou, t0, x0, dt) +
  hw_alpha(self.a, self.sigma, self.term_structure, t0 + dt) -
  hw_alpha(self.a, self.sigma, self.term_structure, t0) *
  @math.exp(-self.a * dt)
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteProcess with fn std_deviation(
  self,
  t0,
  x0,
  dt,
) raise @base.QlError {
  @processes.StochasticProcess1D::std_deviation(self.ou, t0, x0, dt)
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteProcess with fn variance(
  self,
  t0,
  x0,
  dt,
) raise @base.QlError {
  @processes.StochasticProcess1D::variance(self.ou, t0, x0, dt)
}

///|
pub fn HullWhiteProcess::a(self : HullWhiteProcess) -> Double {
  self.a
}

///|
pub fn HullWhiteProcess::sigma(self : HullWhiteProcess) -> Double {
  self.sigma
}

///|
pub fn HullWhiteProcess::alpha(
  self : HullWhiteProcess,
  t : Double,
) -> Double raise @base.QlError {
  hw_alpha(self.a, self.sigma, self.term_structure, t)
}

///|
pub impl @observe.Observable for HullWhiteForwardProcess with fn node(self) {
  @processes.StochasticProcess1DBase::node(self.base.process_base())
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteForwardProcess with fn base_1d(
  self,
) {
  self.base.process_base()
}

///|
pub impl ForwardMeasureProcess1D for HullWhiteForwardProcess with fn forward_measure_base(
  self,
) {
  self.base
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteForwardProcess with fn x0(
  self,
) raise @base.QlError {
  @processes.StochasticProcess1D::x0(self.ou)
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteForwardProcess with fn drift(
  self,
  t,
  x,
) raise @base.QlError {
  hw_drift(self.a, self.sigma, self.term_structure, t, x) -
  self.b(t, self.base.forward_measure_time) * self.sigma * self.sigma
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteForwardProcess with fn diffusion(
  self,
  t,
  x,
) raise @base.QlError {
  @processes.StochasticProcess1D::diffusion(self.ou, t, x)
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteForwardProcess with fn expectation(
  self,
  t0,
  x0,
  dt,
) raise @base.QlError {
  @processes.StochasticProcess1D::expectation(self.ou, t0, x0, dt) +
  hw_alpha(self.a, self.sigma, self.term_structure, t0 + dt) -
  hw_alpha(self.a, self.sigma, self.term_structure, t0) *
  @math.exp(-self.a * dt) -
  self.m_t(t0, t0 + dt, self.base.forward_measure_time)
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteForwardProcess with fn std_deviation(
  self,
  t0,
  x0,
  dt,
) raise @base.QlError {
  @processes.StochasticProcess1D::std_deviation(self.ou, t0, x0, dt)
}

///|
pub impl @processes.StochasticProcess1D for HullWhiteForwardProcess with fn variance(
  self,
  t0,
  x0,
  dt,
) raise @base.QlError {
  @processes.StochasticProcess1D::variance(self.ou, t0, x0, dt)
}

///|
pub fn HullWhiteForwardProcess::a(self : HullWhiteForwardProcess) -> Double {
  self.a
}

///|
pub fn HullWhiteForwardProcess::sigma(self : HullWhiteForwardProcess) -> Double {
  self.sigma
}

///|
pub fn HullWhiteForwardProcess::alpha(
  self : HullWhiteForwardProcess,
  t : Double,
) -> Double raise @base.QlError {
  hw_alpha(self.a, self.sigma, self.term_structure, t)
}

///|
#alias(M_T)
pub fn HullWhiteForwardProcess::m_t(
  self : HullWhiteForwardProcess,
  s : Double,
  t : Double,
  maturity : Double,
) -> Double {
  if self.a > @base.QL_EPSILON {
    let coeff = self.sigma * self.sigma / (self.a * self.a)
    let exp1 = @math.exp(-self.a * (t - s))
    let exp2 = @math.exp(-self.a * (maturity - t))
    let exp3 = @math.exp(-self.a * (maturity + t - 2.0 * s))
    coeff * (1.0 - exp1) - 0.5 * coeff * (exp2 - exp3)
  } else {
    0.5 * self.sigma * self.sigma * (t - s) * (2.0 * maturity - t - s)
  }
}

///|
#alias(B)
pub fn HullWhiteForwardProcess::b(
  self : HullWhiteForwardProcess,
  t : Double,
  maturity : Double,
) -> Double {
  if self.a > @base.QL_EPSILON {
    (1.0 - @math.exp(-self.a * (maturity - t))) / self.a
  } else {
    maturity - t
  }
}
