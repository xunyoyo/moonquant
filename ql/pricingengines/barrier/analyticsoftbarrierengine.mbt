// Ported from QuantLib v1.44 ql/pricingengines/barrier/analyticsoftbarrierengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/analyticsoftbarrierengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 William Day

///|
pub struct AnalyticSoftBarrierEngine {
  priv engine : @valuation.GenericEngine[
    @options.SoftBarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticSoftBarrierEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.SoftBarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
fn soft_barrier_price(
  process : @equity.GeneralizedBlackScholesProcess,
  arguments : @options.SoftBarrierOptionArguments,
) -> Double raise {
  let spot = @processes.StochasticProcess1D::x0(process)
  guard arguments.payoff is Some(payoff) &&
    @instruments.StrikedTypePayoff::payoff_kind(payoff) ==
    @instruments.PlainVanilla else {
    @base.ql_require(false, "non-plain payoff given")
    return 0.0
  }
  let strike = payoff.strike()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  let barrier_type = arguments.barrier_type.unwrap_or(@instruments.DownIn)
  let lower = arguments.barrier_lo.unwrap_or(@base.null())
  let upper = arguments.barrier_hi.unwrap_or(@base.null())
  let expiry = @valuation.Exercise::last_date(exercise)
  let t = @processes.StochasticProcess1D::time(process, expiry)
  let rate_curve = process.risk_free_rate().get()
  let market_rate = @yield.YieldTermStructure::zero_rate(
    rate_curve,
    t,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let dividend_curve = process.dividend_yield().get()
  let q = @yield.YieldTermStructure::zero_rate(
    dividend_curve,
    t,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let vol_curve = process.black_volatility().get()
  let sigma = @equityfx.BlackVolTermStructure::black_vol_time(
    vol_curve, t, strike,
  )
  let r = if (market_rate - q).abs() < 1.0e-10 {
    q + 1.0e-6
  } else {
    market_rate
  }
  @base.ql_require(spot > 0.0, "Spot price must be > 0")
  @base.ql_require(strike > 0.0, "Strike price must be > 0")
  @base.ql_require(t > 0.0, "Option must have time to maturity > 0")
  @base.ql_require(sigma > 0.0, "Volatility must be > 0")
  @base.ql_require(
    r >= -0.05 && r <= 1.0,
    "Interest rate must be between -5% and 100%",
  )
  @base.ql_require(
    q >= -0.1 && q <= 1.0,
    "Dividend yield must be between -10% and 100%",
  )
  @base.ql_require(!@base.is_null(lower), "no low barrier given")
  @base.ql_require(!@base.is_null(upper), "no high barrier given")
  @base.ql_require(
    lower > 0.0 && upper > 0.0,
    "Barrier levels must be positive",
  )
  @base.ql_require(
    upper >= lower,
    "Upper barrier must be greater than or equal to lower barrier",
  )
  let is_call = @instruments.TypePayoff::option_type(payoff) == @valuation.Call
  let eta = if is_call { 1.0 } else { -1.0 }
  let knock_in = match barrier_type {
    DownIn => spot <= lower
    UpIn => spot >= upper
    _ => false
  }
  let knock_out = match barrier_type {
    DownOut => spot <= lower
    UpOut => spot >= upper
    _ => false
  }
  let vanilla = fn() raise {
    let dividend_discount = @yield.YieldTermStructure::discount_time(
      dividend_curve, t,
    )
    let discount = @yield.YieldTermStructure::discount_time(rate_curve, t)
    let forward = spot * dividend_discount / discount
    @formulas.BlackCalculator::from_payoff(
      payoff,
      forward,
      sigma * t.sqrt(),
      discount~,
    )
    .value()
    .max(0.0)
  }
  if knock_in {
    vanilla()
  } else if knock_out {
    0.0
  } else if (upper - lower).abs() < 1.0e-4 {
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    dividend.link_to(
      Some(
        @yield.FlatForward::with_settlement_days_rate(
          0, calendar, q, day_counter,
        ),
      ),
    )
    let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    risk_free.link_to(
      Some(
        @yield.FlatForward::with_settlement_days_rate(
          0, calendar, market_rate, day_counter,
        ),
      ),
    )
    let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    volatility.link_to(
      Some(
        @equityfx.BlackConstantVol::with_settlement_days(
          0, calendar, sigma, day_counter,
        ),
      ),
    )
    let flat_process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.quote_handle(@quotes.SimpleQuote::new(Some(spot))),
      dividend,
      risk_free,
      volatility,
    )
    let option = @options.BarrierOption::new(
      barrier_type, upper, 0.0, payoff, exercise,
    )
    option.set_pricing_engine(AnalyticBarrierEngine::new(flat_process))
    @valuation.Instrument::npv(option).max(0.0)
  } else {
    let b = r - q
    let mu = (b + 0.5 * sigma * sigma) / (sigma * sigma)
    let root_t = t.sqrt()
    let lambda1 = @math.exp(-0.5 * sigma * sigma * t * (mu + 0.5) * (mu - 0.5))
    let lambda2 = @math.exp(-0.5 * sigma * sigma * t * (mu - 0.5) * (mu - 1.5))
    let sx = spot * strike
    let log_u = @math.ln(upper * upper / sx)
    let log_l = @math.ln(lower * lower / sx)
    let d1 = log_u / (sigma * root_t) + mu * sigma * root_t
    let d2 = d1 - (mu + 0.5) * sigma * root_t
    let d3 = log_u / (sigma * root_t) + (mu - 1.0) * sigma * root_t
    let d4 = d3 - (mu - 0.5) * sigma * root_t
    let e1 = log_l / (sigma * root_t) + mu * sigma * root_t
    let e2 = e1 - (mu + 0.5) * sigma * root_t
    let e3 = log_l / (sigma * root_t) + (mu - 1.0) * sigma * root_t
    let e4 = e3 - (mu - 0.5) * sigma * root_t
    let n = @distributions.CumulativeNormalDistribution::new()
    let nd1 = n.evaluate(eta * d1)
    let nd2 = n.evaluate(eta * d2)
    let nd3 = n.evaluate(eta * d3)
    let nd4 = n.evaluate(eta * d4)
    let ne1 = n.evaluate(eta * e1)
    let ne2 = n.evaluate(eta * e2)
    let ne3 = n.evaluate(eta * e3)
    let ne4 = n.evaluate(eta * e4)
    let term1 = eta *
      spot *
      @math.exp((b - r) * t) *
      @math.pow(spot, -2.0 * mu) *
      @math.pow(sx, mu + 0.5) /
      (2.0 * (mu + 0.5)) *
      (
        @math.pow(upper * upper / sx, mu + 0.5) * nd1 -
        lambda1 * nd2 -
        @math.pow(lower * lower / sx, mu + 0.5) * ne1 +
        lambda1 * ne2
      )
    let term2 = eta *
      strike *
      @math.exp(-r * t) *
      @math.pow(spot, -2.0 * (mu - 1.0)) *
      @math.pow(sx, mu - 0.5) /
      (2.0 * (mu - 0.5)) *
      (
        @math.pow(upper * upper / sx, mu - 0.5) * nd3 -
        lambda2 * nd4 -
        @math.pow(lower * lower / sx, mu - 0.5) * ne3 +
        lambda2 * ne4
      )
    let hit_value = 1.0 / (upper - lower) * (term1 - term2)
    match barrier_type {
      DownIn | UpIn => hit_value
      DownOut | UpOut => vanilla() - hit_value
    }
  }
}

///|
pub fn AnalyticSoftBarrierEngine::calculate(self : Self) -> Unit raise {
  let value = soft_barrier_price(self.process, self.engine.get_arguments())
  self.engine.get_results().instrument_results.set_values(value~)
}

///|
pub impl @observe.Observable for AnalyticSoftBarrierEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticSoftBarrierEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticSoftBarrierEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.SoftBarrierOptionEngine for AnalyticSoftBarrierEngine with fn core(
  self,
) {
  self.engine
}
