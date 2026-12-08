// Ported from QuantLib v1.44 ql/pricingengines/barrier/analyticdoublebarrierengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/analyticdoublebarrierengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Thema Consulting SA

///|
pub struct AnalyticDoubleBarrierEngine {
  priv engine : @valuation.GenericEngine[
    @options.DoubleBarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv series : Int32
}

///|
pub fn AnalyticDoubleBarrierEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  series~ : Int32 = 5,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.DoubleBarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, series, }
}

///|
fn double_barrier_vanilla_price(
  process : @equity.GeneralizedBlackScholesProcess,
  arguments : @options.DoubleBarrierOptionArguments,
  series : Int32,
) -> Double raise {
  let exercise = match arguments.exercise {
    Some(value) => value
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(
    @valuation.Exercise::type_(exercise) == @valuation.European,
    "this engine handles only european options",
  )
  guard arguments.payoff is Some(payoff) else {
    return @base.ql_fail("missing payoff")
  }
  @base.ql_require(
    @instruments.StrikedTypePayoff::payoff_kind(payoff) ==
    @instruments.PlainVanilla,
    "non-plain payoff given",
  )
  let strike = payoff.strike()
  @base.ql_require(strike > 0.0, "strike must be positive")
  let spot = @quotes.Quote::value(process.state_variable().get())
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let low = arguments.barrier_lo.unwrap_or(0.0)
  let high = arguments.barrier_hi.unwrap_or(0.0)
  let barrier_type = arguments.barrier_type.unwrap_or(@instruments.KnockOut)
  let hit = spot <= low || spot >= high
  @base.ql_require(!hit, "barrier(s) already touched")
  if barrier_type == @instruments.KIKO || barrier_type == @instruments.KOKI {
    return @base.ql_fail("unsupported double-barrier type: \{barrier_type}")
  }
  let expiry = @valuation.Exercise::last_date(exercise)
  let volatility = process.black_volatility().get()
  let time = @processes.StochasticProcess1D::time(process, expiry)
  let vol = @equityfx.BlackVolTermStructure::black_vol_time(
    volatility, time, strike,
  )
  let std_dev = vol * time.sqrt()
  let risk_free = process.risk_free_rate().get()
  let dividend = process.dividend_yield().get()
  let rd = @yield.YieldTermStructure::discount_time(risk_free, time)
  let r = @yield.YieldTermStructure::zero_rate(
    risk_free,
    time,
    @curvebase.Continuous,
  ).rate()
  let q = @yield.YieldTermStructure::zero_rate(
    dividend,
    time,
    @curvebase.Continuous,
  ).rate()
  let variance_rate = vol * vol
  let is_call = @instruments.TypePayoff::option_type(payoff) == @valuation.Call
  let vanilla = if barrier_type == @instruments.KnockIn {
    let qd = @yield.YieldTermStructure::discount_time(dividend, time)
    let calculator = @formulas.BlackCalculator::from_payoff(
      payoff,
      spot * qd / rd,
      std_dev,
      discount=rd,
    )
    0.0.max(calculator.value())
  } else {
    0.0
  }
  let knocked_out_value = {
    let mu1 = 2.0 * (r - q) / variance_rate + 1.0
    let bsigma = (r - q + variance_rate / 2.0) * time / std_dev
    let normal = @distributions.CumulativeNormalDistribution::new()
    let cdf = fn(x : Double) {
      @distributions.CumulativeNormalDistribution::evaluate(normal, x)
    }
    let mut call_sum1 = 0.0
    let mut call_sum2 = 0.0
    let mut put_sum1 = 0.0
    let mut put_sum2 = 0.0
    for n = -series; n <= series; n = n + 1 {
      let low_2n = @math.pow(low, 2.0 * n.to_double())
      let high_2n = @math.pow(high, 2.0 * n.to_double())
      let d1 = @math.ln(spot * high_2n / (strike * low_2n)) / std_dev + bsigma
      let d2 = @math.ln(spot * high_2n / (high * low_2n)) / std_dev + bsigma
      let d3 = @math.ln(
          @math.pow(low, 2.0 * n.to_double() + 2.0) / (strike * spot * high_2n),
        ) /
        std_dev +
        bsigma
      let d4 = @math.ln(
          @math.pow(low, 2.0 * n.to_double() + 2.0) / (high * spot * high_2n),
        ) /
        std_dev +
        bsigma
      let ratio = @math.pow(
        @math.pow(high, n.to_double()) / @math.pow(low, n.to_double()),
        mu1,
      )
      let reflected = @math.pow(
        @math.pow(low, n.to_double() + 1.0) /
        (@math.pow(high, n.to_double()) * spot),
        mu1,
      )
      let ratio_put = @math.pow(
        @math.pow(high, n.to_double()) / @math.pow(low, n.to_double()),
        mu1 - 2.0,
      )
      let reflected_put = @math.pow(
        @math.pow(low, n.to_double() + 1.0) /
        (@math.pow(high, n.to_double()) * spot),
        mu1 - 2.0,
      )
      if is_call {
        call_sum1 += ratio * (cdf(d1) - cdf(d2)) -
          reflected * (cdf(d3) - cdf(d4))
        call_sum2 += ratio_put * (cdf(d1 - std_dev) - cdf(d2 - std_dev)) -
          reflected_put * (cdf(d3 - std_dev) - cdf(d4 - std_dev))
      } else {
        let y1 = @math.ln(
            spot * high_2n / @math.pow(low, 2.0 * n.to_double() + 1.0),
          ) /
          std_dev +
          bsigma
        let y3 = @math.ln(
            @math.pow(low, 2.0 * n.to_double() + 2.0) / (low * spot * high_2n),
          ) /
          std_dev +
          bsigma
        put_sum1 += ratio_put * (cdf(y1 - std_dev) - cdf(d1 - std_dev)) -
          reflected_put * (cdf(y3 - std_dev) - cdf(d3 - std_dev))
        put_sum2 += ratio * (cdf(y1) - cdf(d1)) -
          reflected * (cdf(y3) - cdf(d3))
      }
    }
    let dividend_discount = @math.exp(-q * time)
    if is_call {
      0.0.max(spot * dividend_discount * call_sum1 - strike * rd * call_sum2)
    } else {
      0.0.max(strike * rd * put_sum1 - spot * dividend_discount * put_sum2)
    }
  }
  if barrier_type == @instruments.KnockIn {
    0.0.max(vanilla - knocked_out_value)
  } else {
    knocked_out_value
  }
}

///|
pub fn AnalyticDoubleBarrierEngine::calculate(self : Self) -> Unit raise {
  let value = double_barrier_vanilla_price(
    self.process,
    self.engine.get_arguments(),
    self.series,
  )
  self.engine.get_results().instrument_results.set_values(value~)
}

///|
pub impl @observe.Observable for AnalyticDoubleBarrierEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDoubleBarrierEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDoubleBarrierEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.DoubleBarrierOptionEngine for AnalyticDoubleBarrierEngine with fn core(
  self,
) {
  self.engine
}
