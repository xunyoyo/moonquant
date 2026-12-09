// Ported from QuantLib v1.44 ql/processes/gjrgarchprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/gjrgarchprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Yee Man Chan

///|
#derive(Eq)
pub(all) enum GJRGARCHDiscretization {
  GJRPartialTruncation
  GJRFullTruncation
  GJRReflection
}

///|
/// Stochastic volatility GJR-GARCH(1,1) process.
pub struct GJRGARCHProcess {
  base : @processes.StochasticProcessBase
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure]
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure]
  s0 : @observe.Handle[&@quotes.Quote]
  initial_variance : Double
  omega : Double
  alpha : Double
  beta : Double
  gamma : Double
  lambda : Double
  days_per_year : Double
  discretization : GJRGARCHDiscretization
}

///|
pub fn GJRGARCHProcess::new(
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  s0 : @observe.Handle[&@quotes.Quote],
  v0 : Double,
  omega : Double,
  alpha : Double,
  beta : Double,
  gamma : Double,
  lambda : Double,
  days_per_year~ : Double = 252.0,
  discretization~ : GJRGARCHDiscretization = GJRFullTruncation,
) -> GJRGARCHProcess raise @base.QlError {
  let base = @processes.StochasticProcessBase::new(
    discretization=Some(@core.EulerDiscretization::new()),
  )
  base.node().register_with(@observe.Observable::node(risk_free_rate))
  base.node().register_with(@observe.Observable::node(dividend_yield))
  base.node().register_with(@observe.Observable::node(s0))
  {
    base,
    risk_free_rate,
    dividend_yield,
    s0,
    initial_variance: v0,
    omega,
    alpha,
    beta,
    gamma,
    lambda,
    days_per_year,
    discretization,
  }
}

///|
pub fn GJRGARCHProcess::v0(self : GJRGARCHProcess) -> Double {
  self.initial_variance
}

///|
pub fn GJRGARCHProcess::omega(self : GJRGARCHProcess) -> Double {
  self.omega
}

///|
pub fn GJRGARCHProcess::alpha(self : GJRGARCHProcess) -> Double {
  self.alpha
}

///|
pub fn GJRGARCHProcess::beta(self : GJRGARCHProcess) -> Double {
  self.beta
}

///|
pub fn GJRGARCHProcess::gamma(self : GJRGARCHProcess) -> Double {
  self.gamma
}

///|
pub fn GJRGARCHProcess::lambda(self : GJRGARCHProcess) -> Double {
  self.lambda
}

///|
pub fn GJRGARCHProcess::daysPerYear(self : GJRGARCHProcess) -> Double {
  self.days_per_year
}

///|
pub fn GJRGARCHProcess::s0(
  self : GJRGARCHProcess,
) -> @observe.Handle[&@quotes.Quote] {
  self.s0
}

///|
pub fn GJRGARCHProcess::dividendYield(
  self : GJRGARCHProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.dividend_yield
}

///|
pub fn GJRGARCHProcess::riskFreeRate(
  self : GJRGARCHProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.risk_free_rate
}

///|
impl @observe.Observable for GJRGARCHProcess with fn node(self) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess for GJRGARCHProcess with fn base(self) {
  self.base
}

///|
pub impl @processes.StochasticProcess for GJRGARCHProcess with fn size(_) {
  2
}

///|
pub impl @processes.StochasticProcess for GJRGARCHProcess with fn initial_values(
  self,
) raise {
  @linear_algebra.QlArray::from_iter(
    [self.s0.get().value(), self.days_per_year * self.initial_variance].iter(),
  )
}

///|
fn gjr_moments(
  lambda : Double,
) -> (Double, Double, Double, Double, Double, Double, Double, Double, Double) raise @base.QlError {
  let normal = @distributions.CumulativeNormalDistribution::new()
  let cdf = normal.evaluate(lambda)
  let density = @math.exp(-lambda * lambda / 2.0) / (2.0 * @base.M_PI).sqrt()
  let q2 = 1.0 + lambda * lambda
  let q3 = lambda * density + cdf + lambda * lambda * cdf
  let sigma2 = 2.0 + 4.0 * lambda * lambda
  let e_m_l_e4 = lambda * lambda * lambda * density +
    5.0 * lambda * density +
    3.0 * cdf +
    lambda * lambda * lambda * lambda * cdf +
    6.0 * lambda * lambda * cdf
  let sigma3 = e_m_l_e4 - q3 * q3
  let sigma12 = -2.0 * lambda
  let sigma13 = -2.0 * density - 2.0 * lambda * cdf
  let sigma23 = 2.0 * cdf + sigma12 * sigma13
  (cdf, density, q2, q3, sigma2, sigma3, sigma12, sigma13, sigma23)
}

///|
fn GJRGARCHProcess::volatility(
  self : GJRGARCHProcess,
  variance : Double,
) -> Double {
  if variance > 0.0 {
    variance.sqrt()
  } else if self.discretization == GJRReflection {
    -(-variance).sqrt()
  } else {
    0.0
  }
}

///|
pub impl @processes.StochasticProcess for GJRGARCHProcess with fn drift(
  self,
  t,
  x,
) raise {
  let (_, _, q2, q3, _, _, _, _, _) = gjr_moments(self.lambda)
  let vol = self.volatility(x.at(1))
  let risk_free = @yield.YieldTermStructure::forward_rate_times(
    self.risk_free_rate.get(),
    t,
    t,
    @curvebase.Continuous,
  ).rate()
  let dividend = @yield.YieldTermStructure::forward_rate_times(
    self.dividend_yield.get(),
    t,
    t,
    @curvebase.Continuous,
  ).rate()
  let variance_state = if self.discretization == GJRPartialTruncation {
    x.at(1)
  } else {
    vol * vol
  }
  @linear_algebra.QlArray::from_iter(
    [
      risk_free - dividend - 0.5 * vol * vol,
      self.days_per_year * self.days_per_year * self.omega +
      self.days_per_year *
      (self.beta + self.alpha * q2 + self.gamma * q3 - 1.0) *
      variance_state,
    ].iter(),
  )
}

///|
pub impl @processes.StochasticProcess for GJRGARCHProcess with fn diffusion(
  self,
  _t,
  x,
) raise {
  let (_, _, _, _, sigma2, sigma3, sigma12, sigma13, sigma23) = gjr_moments(
    self.lambda,
  )
  let vol = if x.at(1) > 0.0 {
    x.at(1).sqrt()
  } else if self.discretization == GJRReflection {
    -(-x.at(1)).sqrt()
  } else {
    1.0e-8
  }
  let rho1 = self.days_per_year.sqrt() *
    (self.alpha * sigma12 + self.gamma * sigma13) *
    vol *
    vol
  let rho2 = vol *
    vol *
    self.days_per_year.sqrt() *
    (self.alpha * self.alpha * (sigma2 - sigma12 * sigma12) +
    self.gamma * self.gamma * (sigma3 - sigma13 * sigma13) +
    2.0 * self.alpha * self.gamma * (sigma23 - sigma12 * sigma13)).sqrt()
  let result = @linear_algebra.Matrix::new(2, 2)
  result.set((0, 0), vol)
  result.set((0, 1), 0.0)
  result.set((1, 0), rho1)
  result.set((1, 1), rho2)
  result
}

///|
pub impl @processes.StochasticProcess for GJRGARCHProcess with fn apply(
  self,
  x0,
  dx,
) raise {
  @linear_algebra.QlArray::from_iter(
    [x0.at(0) * @math.exp(dx.at(0)), x0.at(1) + dx.at(1)].iter(),
  )
}

///|
pub impl @processes.StochasticProcess for GJRGARCHProcess with fn evolve(
  self,
  t0,
  x0,
  dt,
  dw,
) raise {
  let (_, _, q2, q3, sigma2, sigma3, sigma12, sigma13, sigma23) = gjr_moments(
    self.lambda,
  )
  let rho1 = self.days_per_year.sqrt() *
    (self.alpha * sigma12 + self.gamma * sigma13)
  let rho2 = self.days_per_year.sqrt() *
    (self.alpha * self.alpha * (sigma2 - sigma12 * sigma12) +
    self.gamma * self.gamma * (sigma3 - sigma13 * sigma13) +
    2.0 * self.alpha * self.gamma * (sigma23 - sigma12 * sigma13)).sqrt()
  let vol = match self.discretization {
    GJRPartialTruncation | GJRFullTruncation =>
      if x0.at(1) > 0.0 {
        x0.at(1).sqrt()
      } else {
        0.0
      }
    GJRReflection => x0.at(1).abs().sqrt()
  }
  let risk_free = @yield.YieldTermStructure::forward_rate_times(
    self.risk_free_rate.get(),
    t0,
    t0 + dt,
    @curvebase.Continuous,
  ).rate()
  let dividend = @yield.YieldTermStructure::forward_rate_times(
    self.dividend_yield.get(),
    t0,
    t0 + dt,
    @curvebase.Continuous,
  ).rate()
  let state = match self.discretization {
    GJRPartialTruncation => x0.at(1)
    GJRFullTruncation | GJRReflection => vol * vol
  }
  let mu = risk_free - dividend - 0.5 * vol * vol
  let nu = self.days_per_year * self.days_per_year * self.omega +
    self.days_per_year *
    (self.beta + self.alpha * q2 + self.gamma * q3 - 1.0) *
    state
  let sdt = dt.sqrt()
  let variance_start = if self.discretization == GJRReflection {
    vol * vol
  } else {
    x0.at(1)
  }
  @linear_algebra.QlArray::from_iter(
    [
      x0.at(0) * @math.exp(mu * dt + vol * dw.at(0) * sdt),
      variance_start +
      nu * dt +
      sdt * vol * vol * (rho1 * dw.at(0) + rho2 * dw.at(1)),
    ].iter(),
  )
}

///|
pub impl @processes.StochasticProcess for GJRGARCHProcess with fn time(
  self,
  date,
) raise {
  let curve = self.risk_free_rate.get()
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  @curvebase.TermStructure::day_counter(curve).year_fraction(
    reference_date, date,
  )
}

///|
