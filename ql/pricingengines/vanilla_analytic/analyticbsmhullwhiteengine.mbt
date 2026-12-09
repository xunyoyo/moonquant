// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticbsmhullwhiteengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticbsmhullwhiteengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Klaus Spanderen

///|
priv struct ShiftedBlackVolTermStructure {
  base : @equityfx.BlackVolTermStructureBase
  variance_offset : Double
  volatility : &@equityfx.BlackVolTermStructure
}

///|
impl @observe.Observable for ShiftedBlackVolTermStructure with fn node(self) {
  self.base.volatility_base().term_structure().node
}

///|
impl @curvebase.TermStructure for ShiftedBlackVolTermStructure with fn base(
  self,
) {
  self.base.volatility_base().term_structure()
}

///|
impl @curvebase.TermStructure for ShiftedBlackVolTermStructure with fn max_date(
  self,
) {
  @curvebase.TermStructure::max_date(self.volatility)
}

///|
impl @volatility.VolatilityTermStructure for ShiftedBlackVolTermStructure with fn volatility_base(
  self,
) {
  self.base.volatility_base()
}

///|
impl @volatility.VolatilityTermStructure for ShiftedBlackVolTermStructure with fn min_strike(
  self,
) {
  @volatility.VolatilityTermStructure::min_strike(self.volatility)
}

///|
impl @volatility.VolatilityTermStructure for ShiftedBlackVolTermStructure with fn max_strike(
  self,
) {
  @volatility.VolatilityTermStructure::max_strike(self.volatility)
}

///|
impl @equityfx.BlackVolTermStructure for ShiftedBlackVolTermStructure with fn black_vol_base(
  self,
) {
  self.base
}

///|
impl @equityfx.BlackVolTermStructure for ShiftedBlackVolTermStructure with fn black_variance_impl(
  self,
  t,
  strike,
) {
  self.volatility.black_variance_time(t, strike, extrapolate=true) +
  self.variance_offset
}

///|
/// Analytic European option engine with stochastic Hull-White rates.
pub struct AnalyticBSMHullWhiteEngine {
  priv base : @framework.GenericModelEngine[
    @onefactor.HullWhite,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv correlation : Double
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticBSMHullWhiteEngine::new(
  equity_short_rate_correlation : Double,
  process : @equity.GeneralizedBlackScholesProcess,
  model : @onefactor.HullWhite,
) -> Self raise @base.QlError {
  let base = @framework.GenericModelEngine::from_model(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
    model,
  )
  @observe.Observable::node(base).register_with(
    @observe.Observable::node(process),
  )
  { base, correlation: equity_short_rate_correlation, process, }
}

///|
pub fn AnalyticBSMHullWhiteEngine::calculate(self : Self) -> Unit raise {
  @base.ql_require(
    @processes.StochasticProcess1D::x0(self.process) > 0.0,
    "negative or null underlying given",
  )
  let arguments = self.base.get_arguments()
  let payoff = match arguments.payoff {
    Some(payoff) => @instruments.as_striked_type_payoff(payoff)
    None => None
  }
  let payoff = match payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("non-striked payoff given")
  }
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  let expiry = exercise.last_date()
  let risk_free = self.process.risk_free_rate().get()
  let t = @curvebase.TermStructure::day_counter(risk_free).year_fraction(
    @curvebase.TermStructure::reference_date(risk_free),
    expiry,
  )
  let model = self.base.model().get()
  let a = model.a()
  let sigma = model.sigma()
  let volatility = self.process.black_volatility().get()
  let eta = volatility.black_vol(expiry, payoff.strike())
  let variance_offset = if a * t > @math.pow(@base.QL_EPSILON, 0.25) {
    let v = sigma *
      sigma /
      (a * a) *
      (
        t +
        2.0 / a * @math.exp(-a * t) -
        1.0 / (2.0 * a) * @math.exp(-2.0 * a * t) -
        3.0 / (2.0 * a)
      )
    let mu = 2.0 *
      self.correlation *
      sigma *
      eta /
      a *
      (t - 1.0 / a * (1.0 - @math.exp(-a * t)))
    v + mu
  } else {
    // Algebraic limit for small mean reversion.
    let v = sigma *
      sigma *
      t *
      t *
      t *
      (1.0 / 3.0 - 0.25 * a * t + 7.0 / 60.0 * a * a * t * t)
    let mu = self.correlation *
      sigma *
      eta *
      t *
      t *
      (1.0 - a * t / 3.0 + a * a * t * t / 12.0)
    v + mu
  }
  let shifted_volatility : ShiftedBlackVolTermStructure = {
    base: @equityfx.BlackVolTermStructureBase::with_reference_date(
      @curvebase.TermStructure::reference_date(volatility),
      calendar=@curvebase.TermStructure::calendar(volatility),
      day_counter=@curvebase.TermStructure::day_counter(volatility),
    ),
    variance_offset,
    volatility,
  }
  let shifted_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(vol => {
      @observe.Observable::node(vol)
    },
  )
  shifted_handle.link_to(Some(shifted_volatility))
  let adjusted_process = @equity.GeneralizedBlackScholesProcess::new(
    self.process.state_variable(),
    self.process.dividend_yield(),
    self.process.risk_free_rate(),
    shifted_handle,
  )
  let engine = AnalyticEuropeanEngine::new(adjusted_process)
  let option = @options.VanillaOption::new(payoff, exercise)
  @valuation.OptionInstrument::setup_arguments(
    option,
    engine.engine.get_arguments(),
  )
  engine.calculate()
  let calculated = engine.engine.get_results()
  let results = self.base.get_results()
  results.instrument_results.set_values(
    value?=calculated.instrument_results.value,
    error_estimate?=calculated.instrument_results.error_estimate,
    valuation_date?=calculated.instrument_results.valuation_date,
  )
  results.instrument_results.additional_results.clear()
  for key, value in calculated.instrument_results.additional_results {
    results.instrument_results.additional_results.set(key, value)
  }
  results.greeks.set_delta(calculated.greeks.delta)
  results.greeks.set_gamma(calculated.greeks.gamma)
  results.greeks.set_theta(calculated.greeks.theta)
  results.greeks.set_vega(calculated.greeks.vega)
  results.greeks.set_rho(calculated.greeks.rho)
  results.greeks.set_dividend_rho(calculated.greeks.dividend_rho)
  results.more_greeks.set_delta_forward(calculated.more_greeks.delta_forward)
  results.more_greeks.set_elasticity(calculated.more_greeks.elasticity)
  results.more_greeks.set_theta_per_day(calculated.more_greeks.theta_per_day)
  results.more_greeks.set_strike_sensitivity(
    calculated.more_greeks.strike_sensitivity,
  )
  results.more_greeks.set_itm_cash_probability(
    calculated.more_greeks.itm_cash_probability,
  )
}

///|
pub impl @observe.Observable for AnalyticBSMHullWhiteEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticBSMHullWhiteEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticBSMHullWhiteEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticBSMHullWhiteEngine with fn core(
  self,
) {
  self.base.engine()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticBSMHullWhiteEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
