// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticeuropeanvasicekengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticeuropeanvasicekengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Lew Wei Hao

///|
/// Analytic European option engine under the Vasicek short-rate model.
pub struct AnalyticBlackVasicekEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv black_process : @equity.GeneralizedBlackScholesProcess
  priv vasicek_process : @onefactor.Vasicek
  priv simpson_integral : @integrals.SimpsonIntegral
  priv correlation : Double
}

///|
pub fn AnalyticBlackVasicekEngine::new(
  black_process : @equity.GeneralizedBlackScholesProcess,
  vasicek_process : @onefactor.Vasicek,
  correlation : Double,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(black_process),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(vasicek_process),
  )
  {
    engine,
    black_process,
    vasicek_process,
    simpson_integral: @integrals.SimpsonIntegral::new(1.0e-5, 1000),
    correlation,
  }
}

///|
fn g_k(t : Double, kappa : Double) -> Double {
  (1.0 - @math.exp(-kappa * t)) / kappa
}

///|
pub fn AnalyticBlackVasicekEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European option",
  )
  let payoff = match arguments.payoff {
    Some(payoff) => @instruments.as_striked_type_payoff(payoff)
    None => None
  }
  let payoff = match payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("non-striked payoff given")
  }
  let normal = @distributions.CumulativeNormalDistribution::new()
  let expiry = exercise.last_date()
  let risk_free = self.black_process.risk_free_rate().get()
  let t = 0.0
  let maturity = @curvebase.TermStructure::day_counter(risk_free).year_fraction(
    @curvebase.TermStructure::reference_date(risk_free),
    expiry,
  )
  let kappa = self.vasicek_process.a()
  let spot = @processes.StochasticProcess1D::x0(self.black_process)
  let strike = payoff.strike()
  let sigma_s = self.black_process
    .black_volatility()
    .get()
    .black_vol_time(t, strike)
  let sigma_r = self.vasicek_process.sigma()
  let short_rate = self.vasicek_process.r0()
  let zcb = @shortrate.OneFactorAffineModel::affine_discount_bond_rate(
    self.vasicek_process,
    t,
    maturity,
    short_rate,
  )
  let epsilon = match @instruments.TypePayoff::option_type(payoff) {
    @valuation.Call => 1.0
    @valuation.Put => -1.0
  }
  let upsilon = @integrals.Integrator::call(
    self.simpson_integral,
    u => {
      let g = g_k(maturity - u, kappa)
      sigma_s * sigma_s +
      2.0 * self.correlation * sigma_s * sigma_r * g +
      sigma_r * sigma_r * g * g
    },
    t,
    maturity,
  )
  let root_upsilon = upsilon.sqrt()
  let d_positive = (@math.ln(spot / strike / zcb) + upsilon / 2.0) /
    root_upsilon
  let d_negative = (@math.ln(spot / strike / zcb) - upsilon / 2.0) /
    root_upsilon
  let n_d1 = normal.evaluate(epsilon * d_positive)
  let n_d2 = normal.evaluate(epsilon * d_negative)
  results.instrument_results.set_values(
    value=epsilon * (spot * n_d1 - zcb * strike * n_d2),
  )
}

///|
pub impl @observe.Observable for AnalyticBlackVasicekEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticBlackVasicekEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticBlackVasicekEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticBlackVasicekEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticBlackVasicekEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
