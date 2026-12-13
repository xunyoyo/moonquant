// Ported from QuantLib v1.44 ql/processes/hestonslvprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/hestonslvprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
/// Heston stochastic local volatility process with a local-volatility leverage surface.
pub struct HestonSLVProcess {
  priv base : @processes.StochasticProcessBase
  priv heston_process : HestonProcess
  priv leverage_fct : &@equityfx.LocalVolTermStructure
  priv mixing_factor : Double
}

///|
pub fn HestonSLVProcess::new(
  heston_process : HestonProcess,
  leverage_fct : &@equityfx.LocalVolTermStructure,
  mixing_factor~ : Double = 1.0,
) -> HestonSLVProcess raise @base.QlError {
  let base = @processes.StochasticProcessBase::new()
  base.node().register_with(@observe.Observable::node(heston_process))
  { base, heston_process, leverage_fct, mixing_factor, }
}

///|
pub fn HestonSLVProcess::v0(self : HestonSLVProcess) -> Double {
  self.heston_process.v0()
}

///|
pub fn HestonSLVProcess::rho(self : HestonSLVProcess) -> Double {
  self.heston_process.rho()
}

///|
pub fn HestonSLVProcess::kappa(self : HestonSLVProcess) -> Double {
  self.heston_process.kappa()
}

///|
pub fn HestonSLVProcess::theta(self : HestonSLVProcess) -> Double {
  self.heston_process.theta()
}

///|
pub fn HestonSLVProcess::sigma(self : HestonSLVProcess) -> Double {
  self.heston_process.sigma()
}

///|
pub fn HestonSLVProcess::mixing_factor(self : HestonSLVProcess) -> Double {
  self.mixing_factor
}

///|
pub fn HestonSLVProcess::leverage_fct(
  self : HestonSLVProcess,
) -> &@equityfx.LocalVolTermStructure {
  self.leverage_fct
}

///|
pub fn HestonSLVProcess::s0(
  self : HestonSLVProcess,
) -> @observe.Handle[&@quotes.Quote] {
  self.heston_process.s0()
}

///|
pub fn HestonSLVProcess::dividend_yield(
  self : HestonSLVProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.heston_process.dividend_yield()
}

///|
pub fn HestonSLVProcess::risk_free_rate(
  self : HestonSLVProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.heston_process.risk_free_rate()
}

///|
fn HestonSLVProcess::mixed_sigma(self : HestonSLVProcess) -> Double {
  self.mixing_factor * self.sigma()
}

///|
fn HestonSLVProcess::forward_spread(
  self : HestonSLVProcess,
  t0 : Double,
  t1 : Double,
) -> Double raise @base.QlError {
  let risk_free = self
    .risk_free_rate()
    .get()
    .forward_rate_times(t0, t1, @curvebase.Continuous)
    .rate()
  let dividend = self
    .dividend_yield()
    .get()
    .forward_rate_times(t0, t1, @curvebase.Continuous)
    .rate()
  risk_free - dividend
}

///|
fn HestonSLVProcess::floored_volatility(
  self : HestonSLVProcess,
  t : Double,
  x : @linear_algebra.QlArray,
) -> Double raise @base.QlError {
  let vol = x.at(1).sqrt() *
    self.leverage_fct.local_vol_time(t, x.at(0), extrapolate=true)
  // A NaN product also takes the floor, as in std::max(1e-8, vol).
  1.0e-8.max(vol)
}

///|
pub impl @observe.Observable for HestonSLVProcess with fn node(self) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess for HestonSLVProcess with fn base(self) {
  self.base
}

///|
pub impl @processes.StochasticProcess for HestonSLVProcess with fn size(_self) {
  2
}

///|
pub impl @processes.StochasticProcess for HestonSLVProcess with fn factors(
  _self,
) {
  2
}

///|
pub impl @processes.StochasticProcess for HestonSLVProcess with fn initial_values(
  self,
) raise {
  self.heston_process.initial_values()
}

///|
pub impl @processes.StochasticProcess for HestonSLVProcess with fn apply(
  self,
  x0,
  dx,
) raise {
  @processes.StochasticProcess::apply(self.heston_process, x0, dx)
}

///|
pub impl @processes.StochasticProcess for HestonSLVProcess with fn drift(
  self,
  t,
  x,
) raise {
  let vol = self.floored_volatility(t, x)
  let equity_drift = self.forward_spread(t, t) - 0.5 * vol * vol
  let variance_drift = self.kappa() * (self.theta() - x.at(1))
  @linear_algebra.QlArray::from_iter([equity_drift, variance_drift].iter())
}

///|
pub impl @processes.StochasticProcess for HestonSLVProcess with fn diffusion(
  self,
  t,
  x,
) raise {
  let vol = self.floored_volatility(t, x)
  let sigma2 = self.mixed_sigma() * x.at(1).sqrt()
  let rho = self.rho()
  let sqrhov = (1.0 - rho * rho).sqrt()
  let matrix = @linear_algebra.Matrix::new(2, 2)
  matrix.set((0, 0), vol)
  matrix.set((0, 1), 0.0)
  matrix.set((1, 0), rho * sigma2)
  matrix.set((1, 1), sqrhov * sigma2)
  matrix
}

///|
pub impl @processes.StochasticProcess for HestonSLVProcess with fn evolve(
  self,
  t0,
  x0,
  dt,
  dw,
) raise {
  let kappa = self.kappa()
  let theta = self.theta()
  let mixed_sigma = self.mixed_sigma()
  let variance = x0.at(1)
  let ex = @math.exp(-kappa * dt)
  let m = theta + (variance - theta) * ex
  let s2 = variance * mixed_sigma * mixed_sigma * ex / kappa * (1.0 - ex) +
    theta * mixed_sigma * mixed_sigma / (2.0 * kappa) * (1.0 - ex) * (1.0 - ex)
  let psi = s2 / (m * m)
  let next_variance = if psi < 1.5 {
    let b2 = 2.0 / psi - 1.0 + (2.0 / psi * (2.0 / psi - 1.0)).sqrt()
    let b = b2.sqrt()
    let a = m / (1.0 + b2)
    a * (b + dw.at(1)) * (b + dw.at(1))
  } else {
    let p = (psi - 1.0) / (psi + 1.0)
    let beta = (1.0 - p) / m
    let u = @distributions.CumulativeNormalDistribution::new().evaluate(
      dw.at(1),
    )
    if u <= p {
      0.0
    } else {
      @math.ln((1.0 - p) / (1.0 - u)) / beta
    }
  }
  let mu = self.forward_spread(t0, t0 + dt)
  let rho = self.rho()
  let rho1 = (1.0 - rho * rho).sqrt()
  let spot = x0.at(0)
  let leverage = self.leverage_fct.local_vol_time(t0, spot, extrapolate=true)
  let v0 = 0.5 * (variance + next_variance) * leverage * leverage
  let next_spot = spot *
    @math.exp(
      mu * dt -
      0.5 * v0 * dt +
      rho /
      mixed_sigma *
      leverage *
      (
        next_variance -
        kappa * theta * dt +
        0.5 * (variance + next_variance) * kappa * dt -
        variance
      ) +
      rho1 * (v0 * dt).sqrt() * dw.at(0),
    )
  @linear_algebra.QlArray::from_iter([next_spot, next_variance].iter())
}

///|
pub impl @processes.StochasticProcess for HestonSLVProcess with fn time(
  self,
  date,
) raise {
  @processes.StochasticProcess::time(self.heston_process, date)
}

///|
pub impl @processes.StochasticProcess for HestonSLVProcess with fn update(self) {
  // Parameters are pulled from the underlying Heston process on use (K0046).
  self.base.node().touch()
}
