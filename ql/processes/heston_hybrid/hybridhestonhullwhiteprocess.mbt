// Ported from QuantLib v1.44 ql/processes/hybridhestonhullwhiteprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/hybridhestonhullwhiteprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2008 Klaus Spanderen

///|
/// Hybrid Heston and Hull-White discretization scheme.
#derive(Eq)
pub(all) enum HybridHestonHullWhiteDiscretization {
  Euler
  BSMHullWhite
}

///|
/// Hybrid Heston equity and Hull-White short-rate process.
pub struct HybridHestonHullWhiteProcess {
  base : @processes.StochasticProcessBase
  heston_process : HestonProcess
  hull_white_process : @rates.HullWhiteForwardProcess
  hull_white_model : @onefactormodels.HullWhite
  correlation : Double
  discretization_value : HybridHestonHullWhiteDiscretization
  max_correlation : Double
  maturity : Double
  mut end_discount : Double
}

///|
pub fn HybridHestonHullWhiteProcess::new(
  heston_process : HestonProcess,
  hull_white_process : @rates.HullWhiteForwardProcess,
  corr_equity_short_rate : Double,
  discretization~ : HybridHestonHullWhiteDiscretization = BSMHullWhite,
) -> HybridHestonHullWhiteProcess raise @base.QlError {
  let heston_correlation = heston_process.rho()
  @base.ql_require(
    corr_equity_short_rate * corr_equity_short_rate +
    heston_correlation * heston_correlation <=
    1.0,
    "correlation matrix is not positive definite",
  )
  @base.ql_require(
    hull_white_process.sigma() > 0.0,
    "positive vol of Hull White process is required",
  )
  let maturity = @rates.ForwardMeasureProcess1D::getForwardMeasureTime(
    hull_white_process,
  )
  let rate = heston_process.risk_free_rate().get()
  let base = @processes.StochasticProcessBase::new(
    discretization=Some(@core.EulerDiscretization::new()),
  )
  base.node().register_with(@observe.Observable::node(heston_process))
  base.node().register_with(@observe.Observable::node(hull_white_process))
  {
    base,
    heston_process,
    hull_white_process,
    hull_white_model: @base.ql_wrap(fn() -> @onefactormodels.HullWhite raise {
      @onefactormodels.HullWhite::new(
        heston_process.risk_free_rate(),
        a=hull_white_process.a(),
        sigma=hull_white_process.sigma(),
      )
    }),
    correlation: corr_equity_short_rate,
    discretization_value: discretization,
    max_correlation: (1.0 - heston_correlation * heston_correlation).sqrt() -
    @base.QL_EPSILON.sqrt(),
    maturity,
    end_discount: @yield.YieldTermStructure::discount_time(rate, maturity),
  }
}

///|
pub fn HybridHestonHullWhiteProcess::heston_process(
  self : HybridHestonHullWhiteProcess,
) -> HestonProcess {
  self.heston_process
}

///|
pub fn HybridHestonHullWhiteProcess::hull_white_process(
  self : HybridHestonHullWhiteProcess,
) -> @rates.HullWhiteForwardProcess {
  self.hull_white_process
}

///|
pub fn HybridHestonHullWhiteProcess::eta(
  self : HybridHestonHullWhiteProcess,
) -> Double {
  self.correlation
}

///|
pub fn HybridHestonHullWhiteProcess::discretization(
  self : HybridHestonHullWhiteProcess,
) -> HybridHestonHullWhiteDiscretization {
  self.discretization_value
}

///|
pub fn HybridHestonHullWhiteProcess::numeraire(
  self : HybridHestonHullWhiteProcess,
  t : Double,
  x : @linear_algebra.QlArray,
) -> Double raise @base.QlError {
  let rate_state = @linear_algebra.QlArray::from_iter([x.at(2)].iter())
  let end_discount = @yield.YieldTermStructure::discount_time(
    self.heston_process.risk_free_rate().get(),
    self.maturity,
  )
  @base.ql_wrap(fn() raise {
    @models.AffineModel::discount_bond(
      self.hull_white_model,
      t,
      self.maturity,
      rate_state,
    ) /
    end_discount
  })
}

///|
pub fn HybridHestonHullWhiteProcess::update(
  self : HybridHestonHullWhiteProcess,
) -> Unit raise @base.QlError {
  self.end_discount = @yield.YieldTermStructure::discount_time(
    self.heston_process.risk_free_rate().get(),
    self.maturity,
  )
  self.base.node().touch()
}

///|
pub impl @observe.Observable for HybridHestonHullWhiteProcess with fn node(self) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess for HybridHestonHullWhiteProcess with fn base(
  self,
) {
  self.base
}

///|
pub impl @processes.StochasticProcess for HybridHestonHullWhiteProcess with fn size(
  _,
) {
  3
}

///|
pub impl @processes.StochasticProcess for HybridHestonHullWhiteProcess with fn initial_values(
  self,
) raise {
  @linear_algebra.QlArray::from_iter(
    [
      self.heston_process.s0().get().value(),
      self.heston_process.v0(),
      @processes.StochasticProcess1D::x0(self.hull_white_process),
    ].iter(),
  )
}

///|
pub impl @processes.StochasticProcess for HybridHestonHullWhiteProcess with fn drift(
  self,
  t,
  x,
) raise {
  let heston_state = @linear_algebra.QlArray::from_iter(
    [x.at(0), x.at(1)].iter(),
  )
  let heston_drift = @processes.StochasticProcess::drift(
    self.heston_process,
    t,
    heston_state,
  )
  @linear_algebra.QlArray::from_iter(
    [
      heston_drift.at(0),
      heston_drift.at(1),
      @processes.StochasticProcess1D::drift(self.hull_white_process, t, x.at(2)),
    ].iter(),
  )
}

///|
pub impl @processes.StochasticProcess for HybridHestonHullWhiteProcess with fn diffusion(
  self,
  t,
  x,
) raise {
  let heston_state = @linear_algebra.QlArray::from_iter(
    [x.at(0), x.at(1)].iter(),
  )
  let heston_diffusion = @processes.StochasticProcess::diffusion(
    self.heston_process,
    t,
    heston_state,
  )
  let matrix = @linear_algebra.Matrix::new(3, 3)
  matrix.set((0, 0), heston_diffusion.at((0, 0)))
  matrix.set((0, 1), 0.0)
  matrix.set((0, 2), 0.0)
  matrix.set((1, 0), heston_diffusion.at((1, 0)))
  matrix.set((1, 1), heston_diffusion.at((1, 1)))
  matrix.set((1, 2), 0.0)
  let sigma = self.hull_white_process.sigma()
  let short_rate_loading = self.correlation * sigma
  let variance_loading = -short_rate_loading *
    matrix.at((1, 0)) /
    matrix.at((1, 1))
  matrix.set((2, 0), short_rate_loading)
  matrix.set((2, 1), variance_loading)
  matrix.set(
    (2, 2),
    (sigma * sigma -
    variance_loading * variance_loading -
    short_rate_loading * short_rate_loading).sqrt(),
  )
  matrix
}

///|
pub impl @processes.StochasticProcess for HybridHestonHullWhiteProcess with fn apply(
  self,
  x0,
  dx,
) raise {
  let heston_state = @linear_algebra.QlArray::from_iter(
    [x0.at(0), x0.at(1)].iter(),
  )
  let heston_increment = @linear_algebra.QlArray::from_iter(
    [dx.at(0), dx.at(1)].iter(),
  )
  let heston_result = @processes.StochasticProcess::apply(
    self.heston_process,
    heston_state,
    heston_increment,
  )
  @linear_algebra.QlArray::from_iter(
    [
      heston_result.at(0),
      heston_result.at(1),
      @processes.StochasticProcess1D::apply(
        self.hull_white_process,
        x0.at(2),
        dx.at(2),
      ),
    ].iter(),
  )
}

///|
pub impl @processes.StochasticProcess for HybridHestonHullWhiteProcess with fn evolve(
  self,
  t0,
  x0,
  dt,
  dw,
) raise {
  let rate_state = x0.at(2)
  let a = self.hull_white_process.a()
  let sigma = self.hull_white_process.sigma()
  let rho = self.correlation
  let xi = self.heston_process.rho()
  let variance = x0.at(1)
  let eta = if variance > 0.0 { variance.sqrt() } else { 0.0 }
  let s = t0
  let t = t0 + dt
  let maturity = self.maturity
  let dividend = @yield.YieldTermStructure::forward_rate_times(
    self.heston_process.dividend_yield().get(),
    s,
    t,
    @curvebase.Continuous,
  ).rate()
  let rate_curve = self.heston_process.risk_free_rate().get()
  let discount_change = @math.ln(
    @yield.YieldTermStructure::discount_time(rate_curve, t) /
    @yield.YieldTermStructure::discount_time(rate_curve, s),
  )
  let ea_t = @math.exp(-a * maturity)
  let ea_t0 = @math.exp(-a * t)
  let ea_s = @math.exp(-a * s)
  let inverse_ea_t0 = 1.0 / ea_t0
  let inverse_ea_s = 1.0 / ea_s
  let m1 = -(dividend + 0.5 * eta * eta) * dt - discount_change
  let m2 = -rho *
    sigma *
    eta /
    a *
    (dt - 1.0 / a * ea_t * (inverse_ea_t0 - inverse_ea_s))
  let m3 = (rate_state - self.hull_white_process.alpha(s)) *
    self.hull_white_process.b(s, t)
  let m4 = sigma *
    sigma /
    (2.0 * a * a) *
    (
      dt +
      2.0 / a * (ea_t0 - ea_s) -
      1.0 / (2.0 * a) * (ea_t0 * ea_t0 - ea_s * ea_s)
    )
  let m5 = -sigma *
    sigma /
    (a * a) *
    (
      dt -
      1.0 / a * (1.0 - ea_t0 * inverse_ea_s) -
      1.0 /
      (2.0 * a) *
      ea_t *
      (inverse_ea_t0 - 2.0 * inverse_ea_s + ea_t0 * inverse_ea_s * inverse_ea_s)
    )
  let mu = m1 + m2 + m3 + m4 + m5
  let eta2 = self.heston_process.sigma() * eta
  let variance_drift = self.heston_process.kappa() *
    (self.heston_process.theta() - eta * eta)
  let variance_next = variance +
    variance_drift * dt +
    eta2 * dt.sqrt() * (xi * dw.at(0) + (1.0 - xi * xi).sqrt() * dw.at(1))
  let rate_shock = if self.discretization_value == BSMHullWhite {
    let v1 = eta * eta * dt +
      sigma *
      sigma /
      (a * a) *
      (
        dt -
        2.0 / a * (1.0 - ea_t0 * inverse_ea_s) +
        1.0 / (2.0 * a) * (1.0 - ea_t0 * ea_t0 * inverse_ea_s * inverse_ea_s)
      ) +
      2.0 *
      sigma *
      eta /
      a *
      rho *
      (dt - 1.0 / a * (1.0 - ea_t0 * inverse_ea_s))
    let v2 = @processes.StochasticProcess1D::variance(
      self.hull_white_process,
      t0,
      rate_state,
      dt,
    )
    let v12 = (1.0 - ea_t0 * inverse_ea_s) *
      (sigma * eta / a * rho + sigma * sigma / (a * a)) -
      sigma *
      sigma /
      (2.0 * a * a) *
      (1.0 - ea_t0 * ea_t0 * inverse_ea_s * inverse_ea_s)
    @base.ql_require(v1 > 0.0 && v2 > 0.0, "zero or negative variance given")
    let terminal_correlation = (v12 / (v1 * v2).sqrt())
      .max(-self.max_correlation)
      .min(self.max_correlation)
    @base.ql_require(
      terminal_correlation <= 1.0 &&
      terminal_correlation >= -1.0 &&
      1.0 - terminal_correlation * terminal_correlation / (1.0 - xi * xi) >= 0.0,
      "invalid terminal correlation",
    )
    let shock = terminal_correlation * dw.at(0) -
      terminal_correlation * xi / (1.0 - xi * xi).sqrt() * dw.at(1) +
      (1.0 - terminal_correlation * terminal_correlation / (1.0 - xi * xi)).sqrt() *
      dw.at(2)
    let equity_volatility = v1.sqrt() * dw.at(0)
    let evolved_rate = @processes.StochasticProcess1D::evolve(
      self.hull_white_process,
      t0,
      rate_state,
      dt,
      shock,
    )
    (evolved_rate, equity_volatility)
  } else {
    let shock = rho * dw.at(0) -
      rho * xi / (1.0 - xi * xi).sqrt() * dw.at(1) +
      (1.0 - rho * rho / (1.0 - xi * xi)).sqrt() * dw.at(2)
    let evolved_rate = @processes.StochasticProcess1D::evolve(
      self.hull_white_process,
      t0,
      rate_state,
      dt,
      shock,
    )
    (evolved_rate, eta * dt.sqrt() * dw.at(0))
  }
  @linear_algebra.QlArray::from_iter(
    [x0.at(0) * @math.exp(mu + rate_shock.1), variance_next, rate_shock.0].iter(),
  )
}

///|
pub fn HybridHestonHullWhiteProcess::time(
  self : HybridHestonHullWhiteProcess,
  date : @time.Date,
) -> Double raise @base.QlError {
  @processes.StochasticProcess::time(self.heston_process, date)
}

///|
pub impl @processes.StochasticProcess for HybridHestonHullWhiteProcess with fn time(
  self,
  date,
) raise {
  HybridHestonHullWhiteProcess::time(self, date)
}

///|
pub impl @processes.StochasticProcess for HybridHestonHullWhiteProcess with fn update(
  self,
) {
  self.base.node().touch()
}
