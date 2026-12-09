// Ported from QuantLib v1.44 ql/processes/batesprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/batesprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Klaus Spanderen

///|
/// Heston stochastic volatility with compound Poisson log-normal jumps.
pub struct BatesProcess {
  heston : HestonProcess
  lambda : Double
  nu : Double
  delta : Double
  jump_mean_correction : Double
}

///|
pub fn BatesProcess::new(
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  s0 : @observe.Handle[&@quotes.Quote],
  v0 : Double,
  kappa : Double,
  theta : Double,
  sigma : Double,
  rho : Double,
  lambda : Double,
  nu : Double,
  delta : Double,
  discretization~ : Discretization = FullTruncation,
) -> BatesProcess raise @base.QlError {
  {
    heston: HestonProcess::new(
      risk_free_rate,
      dividend_yield,
      s0,
      v0,
      kappa,
      theta,
      sigma,
      rho,
      discretization~,
    ),
    lambda,
    nu,
    delta,
    jump_mean_correction: @math.exp(nu + 0.5 * delta * delta) - 1.0,
  }
}

///|
pub fn BatesProcess::lambda(self : BatesProcess) -> Double {
  self.lambda
}

///|
pub fn BatesProcess::nu(self : BatesProcess) -> Double {
  self.nu
}

///|
pub fn BatesProcess::delta(self : BatesProcess) -> Double {
  self.delta
}

///|
pub fn BatesProcess::v0(self : BatesProcess) -> Double {
  self.heston.v0()
}

///|
pub fn BatesProcess::rho(self : BatesProcess) -> Double {
  self.heston.rho()
}

///|
pub fn BatesProcess::kappa(self : BatesProcess) -> Double {
  self.heston.kappa()
}

///|
pub fn BatesProcess::theta(self : BatesProcess) -> Double {
  self.heston.theta()
}

///|
pub fn BatesProcess::sigma(self : BatesProcess) -> Double {
  self.heston.sigma()
}

///|
pub fn BatesProcess::s0(self : BatesProcess) -> @observe.Handle[&@quotes.Quote] {
  self.heston.s0()
}

///|
pub fn BatesProcess::dividend_yield(
  self : BatesProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.heston.dividend_yield()
}

///|
pub fn BatesProcess::risk_free_rate(
  self : BatesProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.heston.risk_free_rate()
}

///|
pub fn BatesProcess::pdf(
  self : BatesProcess,
  x : Double,
  v : Double,
  t : Double,
  eps~ : Double = 0.001,
) -> Double raise @base.QlError {
  self.heston.pdf(x, v, t, eps~)
}

///|
impl @observe.Observable for BatesProcess with fn node(self) {
  @observe.Observable::node(self.heston)
}

///|
pub impl @processes.StochasticProcess for BatesProcess with fn base(self) {
  @processes.StochasticProcess::base(self.heston)
}

///|
pub impl @processes.StochasticProcess for BatesProcess with fn size(self) {
  @processes.StochasticProcess::size(self.heston)
}

///|
pub impl @processes.StochasticProcess for BatesProcess with fn factors(self) {
  @processes.StochasticProcess::factors(self.heston) + 2
}

///|
pub impl @processes.StochasticProcess for BatesProcess with fn initial_values(
  self,
) raise {
  @processes.StochasticProcess::initial_values(self.heston)
}

///|
pub impl @processes.StochasticProcess for BatesProcess with fn drift(self, t, x) raise {
  let result = @processes.StochasticProcess::drift(self.heston, t, x)
  result.set(0, result.at(0) - self.lambda * self.jump_mean_correction)
  result
}

///|
pub impl @processes.StochasticProcess for BatesProcess with fn diffusion(
  self,
  t,
  x,
) raise {
  @processes.StochasticProcess::diffusion(self.heston, t, x)
}

///|
pub impl @processes.StochasticProcess for BatesProcess with fn apply(
  self,
  x0,
  dx,
) raise {
  @processes.StochasticProcess::apply(self.heston, x0, dx)
}

///|
pub impl @processes.StochasticProcess for BatesProcess with fn evolve(
  self,
  t0,
  x0,
  dt,
  dw,
) raise {
  let heston_factors = @processes.StochasticProcess::factors(self.heston)
  let raw_probability = @distributions.CumulativeNormalDistribution::new().evaluate(
    dw.at(heston_factors),
  )
  let probability = if raw_probability < 0.0 {
    0.0
  } else if raw_probability >= 1.0 {
    1.0 - @base.QL_EPSILON
  } else {
    raw_probability
  }
  let jumps = @distributions.InverseCumulativePoisson::new(
    lambda=self.lambda * dt,
  ).evaluate(probability)
  let result = @processes.StochasticProcess::evolve(self.heston, t0, x0, dt, dw)
  result.set(
    0,
    result.at(0) *
    @math.exp(
      -self.lambda * self.jump_mean_correction * dt +
      self.nu * jumps +
      self.delta * jumps.sqrt() * dw.at(heston_factors + 1),
    ),
  )
  result
}

///|
pub impl @processes.StochasticProcess for BatesProcess with fn time(self, date) raise {
  @processes.StochasticProcess::time(self.heston, date)
}

///|
pub impl @processes.StochasticProcess for BatesProcess with fn update(self) {
  @processes.StochasticProcess::update(self.heston)
}
