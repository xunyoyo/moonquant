// Ported from QuantLib v1.44 ql/experimental/barrieroption/suowangdoublebarrierengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/barrieroption/suowangdoublebarrierengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Yue Tian

///|
/// Suo–Wang analytic engine for double knock-in and knock-out options.
pub struct SuoWangDoubleBarrierEngine {
  priv process : @equity.GeneralizedBlackScholesProcess
  priv series : Int32
  priv core : @valuation.GenericEngine[
    @options.DoubleBarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn SuoWangDoubleBarrierEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  series~ : Int32 = 5,
) -> Self raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    @options.DoubleBarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(process),
  )
  { process, series, core, }
}

///|
fn suowang_d(
  x : Double,
  lambda : Double,
  sigma : Double,
  maturity : Double,
) -> Double {
  (@math.ln(x) + lambda * maturity) / (sigma * maturity.sqrt())
}

///|
pub fn SuoWangDoubleBarrierEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.core.get_arguments()
  @valuation.PricingEngineArguments::validate(arguments)
  let payoff = @instruments.as_plain_vanilla_payoff(arguments.payoff.unwrap())
  @base.ql_require(payoff is Some(_), "non-plain payoff given")
  let payoff = payoff.unwrap()
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  @base.ql_require(strike > 0.0, "strike must be positive")
  let spot = @processes.StochasticProcess1D::x0(self.process)
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let low = arguments.barrier_lo.unwrap_or(@base.null())
  let high = arguments.barrier_hi.unwrap_or(@base.null())
  @base.ql_require(
    !@options.double_barrier_triggered(self, spot),
    "barrier touched",
  )
  let barrier_type = arguments.barrier_type.unwrap()
  @base.ql_require(
    barrier_type == @instruments.KnockOut ||
    barrier_type == @instruments.KnockIn,
    "only KnockIn and KnockOut options supported",
  )
  let exercise = arguments.exercise.unwrap()
  let maturity = @processes.StochasticProcess1D::time(
    self.process,
    exercise.last_date(),
  )
  let risk_free_curve = @equity.GeneralizedBlackScholesProcess::risk_free_rate(
    self.process,
  ).get()
  let dividend_curve = @equity.GeneralizedBlackScholesProcess::dividend_yield(
    self.process,
  ).get()
  let risk_free_rate = @yield.YieldTermStructure::zero_rate(
    risk_free_curve,
    maturity,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let risk_free_discount = @yield.YieldTermStructure::discount_time(
    risk_free_curve, maturity,
  )
  let dividend_yield = @yield.YieldTermStructure::zero_rate(
    dividend_curve,
    maturity,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let dividend_discount = @yield.YieldTermStructure::discount_time(
    dividend_curve, maturity,
  )
  let volatility = @equityfx.BlackVolTermStructure::black_vol_time(
    @equity.GeneralizedBlackScholesProcess::black_volatility(self.process).get(),
    maturity,
    strike,
  )
  let variance = volatility * volatility
  let mu = risk_free_rate - dividend_yield - variance / 2.0
  let sign = if mu > 0.0 { 1.0 } else if mu < 0.0 { -1.0 } else { 0.0 }
  let upper_strike = high.min(strike)
  let lower_strike = low.max(strike)
  let rebate = arguments.rebate.unwrap_or(@base.null())
  let option_type = @instruments.TypePayoff::option_type(payoff)
  let european_option = @options.VanillaOption::new(payoff, exercise)
  european_option.set_pricing_engine(
    @vanilla_analytic.AnalyticEuropeanEngine::new(self.process),
  )
  let european = @valuation.Instrument::npv(european_option)
  let normal = @distributions.CumulativeNormalDistribution::new()
  let mut barrier_out = 0.0
  let mut rebate_in = 0.0
  for n in -self.series..<self.series {
    let n_double = n.to_double()
    let image = @math.pow(low / high, 2.0 * n_double)
    let image_minus = @math.pow(low / high, 2.0 * n_double - 1.0)
    let d1 = suowang_d(spot / high * image, variance + mu, volatility, maturity)
    let d2 = d1 - volatility * maturity.sqrt()
    let g1 = suowang_d(
      high / spot * image_minus,
      variance + mu,
      volatility,
      maturity,
    )
    let g2 = g1 - volatility * maturity.sqrt()
    let h1 = suowang_d(
      spot / high * image_minus,
      variance + mu,
      volatility,
      maturity,
    )
    let h2 = h1 - volatility * maturity.sqrt()
    let k1 = suowang_d(
      low / spot * image_minus,
      variance + mu,
      volatility,
      maturity,
    )
    let k2 = k1 - volatility * maturity.sqrt()
    let d1_down = suowang_d(
      spot / lower_strike * image,
      variance + mu,
      volatility,
      maturity,
    )
    let d2_down = d1_down - volatility * maturity.sqrt()
    let d1_up = suowang_d(
      spot / upper_strike * image,
      variance + mu,
      volatility,
      maturity,
    )
    let d2_up = d1_up - volatility * maturity.sqrt()
    let k1_down = suowang_d(
      high * high / (lower_strike * spot) * image,
      variance + mu,
      volatility,
      maturity,
    )
    let k2_down = k1_down - volatility * maturity.sqrt()
    let k1_up = suowang_d(
      high * high / (upper_strike * spot) * image,
      variance + mu,
      volatility,
      maturity,
    )
    let k2_up = k1_up - volatility * maturity.sqrt()
    match option_type {
      Call =>
        barrier_out = barrier_out +
          @math.pow(low / high, 2.0 * n_double * mu / variance) *
          (
            dividend_discount *
            spot *
            image *
            (normal.evaluate(d1_down) - normal.evaluate(d1)) -
            risk_free_discount *
            strike *
            (normal.evaluate(d2_down) - normal.evaluate(d2)) -
            dividend_discount *
            image *
            high *
            high /
            spot *
            @math.pow(high / spot, 2.0 * mu / variance) *
            (normal.evaluate(k1_down) - normal.evaluate(k1)) +
            risk_free_discount *
            strike *
            @math.pow(high / spot, 2.0 * mu / variance) *
            (normal.evaluate(k2_down) - normal.evaluate(k2))
          )
      Put =>
        barrier_out = barrier_out +
          @math.pow(low / high, 2.0 * n_double * mu / variance) *
          (
            risk_free_discount *
            strike *
            (normal.evaluate(h2) - normal.evaluate(d2_up)) -
            dividend_discount *
            spot *
            image *
            (normal.evaluate(h1) - normal.evaluate(d1_up)) -
            risk_free_discount *
            strike *
            @math.pow(high / spot, 2.0 * mu / variance) *
            (normal.evaluate(g2) - normal.evaluate(k2_up)) +
            dividend_discount *
            image *
            high *
            high /
            spot *
            @math.pow(high / spot, 2.0 * mu / variance) *
            (normal.evaluate(g1) - normal.evaluate(k1_up))
          )
    }
    let v1 = suowang_d(
      high / spot * @math.pow(high / low, 2.0 * n_double),
      -mu,
      volatility,
      maturity,
    )
    let v2 = suowang_d(
      high / spot * @math.pow(high / low, 2.0 * n_double),
      mu,
      volatility,
      maturity,
    )
    let v3 = suowang_d(
      spot / low * @math.pow(high / low, 2.0 * n_double),
      -mu,
      volatility,
      maturity,
    )
    let v4 = suowang_d(
      spot / low * @math.pow(high / low, 2.0 * n_double),
      mu,
      volatility,
      maturity,
    )
    let upper_rebate = risk_free_discount *
      rebate *
      sign *
      (
        @math.pow(low / high, 2.0 * n_double * mu / variance) *
        normal.evaluate(sign * v1) -
        @math.pow(high / spot, 2.0 * mu / variance) *
        normal.evaluate(-sign * v2)
      )
    let lower_rebate = risk_free_discount *
      rebate *
      sign *
      (
        @math.pow(low / spot, 2.0 * mu / variance) * normal.evaluate(-sign * v3) -
        @math.pow(high / low, 2.0 * n_double * mu / variance) *
        normal.evaluate(sign * v4)
      )
    rebate_in += upper_rebate + lower_rebate
  }
  let value = if barrier_type == @instruments.KnockOut {
    barrier_out
  } else {
    european - barrier_out
  }
  let results = self.core.get_results()
  let instrument_results = @valuation.InstrumentEngineResults::instrument_results(
    results,
  )
  instrument_results.set_values(value~)
  let additional = instrument_results.additional_results
  additional.set("vanilla", @valuation.Real(european))
  additional.set("barrierOut", @valuation.Real(barrier_out))
  additional.set("barrierIn", @valuation.Real(european - barrier_out))
  additional.set("rebateIn", @valuation.Real(rebate_in))
}

///|
pub impl @observe.Observable for SuoWangDoubleBarrierEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for SuoWangDoubleBarrierEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for SuoWangDoubleBarrierEngine with fn calculate(
  self,
) raise {
  SuoWangDoubleBarrierEngine::calculate(self)
}

///|
pub impl @options.DoubleBarrierOptionEngine for SuoWangDoubleBarrierEngine with fn core(
  self,
) {
  self.core
}
