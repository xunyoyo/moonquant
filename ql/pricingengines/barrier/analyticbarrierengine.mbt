// Ported from QuantLib v1.44 ql/pricingengines/barrier/analyticbarrierengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/analyticbarrierengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2003 Neil Firth
// Copyright (C) 2007 StatPro Italia srl

///|
pub struct AnalyticBarrierEngine {
  priv engine : @valuation.GenericEngine[
    @options.BarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticBarrierEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.BarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
fn analytic_barrier_price(
  process : @equity.GeneralizedBlackScholesProcess,
  arguments : @options.BarrierOptionArguments,
) -> Double raise {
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
  let exercise = match arguments.exercise {
    Some(value) => value
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(
    @valuation.Exercise::type_(exercise) == @valuation.European,
    "only european style option are supported",
  )
  let expiry = @valuation.Exercise::last_date(exercise)
  let spot = @quotes.Quote::value(process.state_variable().get())
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let barrier = arguments.barrier.unwrap_or(0.0)
  let barrier_type = arguments.barrier_type.unwrap_or(@instruments.DownIn)
  let triggered = match barrier_type {
    DownIn | DownOut => spot < barrier
    UpIn | UpOut => spot > barrier
  }
  @base.ql_require(!triggered, "barrier touched")
  let rebate = arguments.rebate.unwrap_or(0.0)
  let is_call = @instruments.TypePayoff::option_type(payoff) == @valuation.Call
  let zero_rebate_outside_money = !(rebate > 0.0) &&
    (
      (is_call && barrier_type == @instruments.UpOut && strike >= barrier) ||
      (!is_call && barrier_type == @instruments.DownOut && strike < barrier)
    )
  if zero_rebate_outside_money {
    0.0
  } else {
    let vol_curve = process.black_volatility().get()
    let variance = @equityfx.BlackVolTermStructure::black_variance(
      vol_curve, expiry, strike,
    )
    let std_dev = variance.sqrt()
    let r_curve = process.risk_free_rate().get()
    let q_curve = process.dividend_yield().get()
    let r = @yield.YieldTermStructure::zero_rate_date(
      r_curve,
      expiry,
      @curvebase.TermStructure::day_counter(r_curve),
      @curvebase.Continuous,
    ).rate()
    let q = @yield.YieldTermStructure::zero_rate_date(
      q_curve,
      expiry,
      @curvebase.TermStructure::day_counter(q_curve),
      @curvebase.Continuous,
    ).rate()
    let vol = @equityfx.BlackVolTermStructure::black_vol(
      vol_curve, expiry, strike,
    )
    let mu = (r - q) / (vol * vol) - 0.5
    let mu_sigma = (1.0 + mu) * std_dev
    let normal = @distributions.CumulativeNormalDistribution::new()
    let n = fn(x : Double) {
      @distributions.CumulativeNormalDistribution::evaluate(normal, x)
    }
    let a = fn(phi : Double) raise {
      let x1 = @math.ln(spot / strike) / std_dev + mu_sigma
      let qd = @yield.YieldTermStructure::discount(q_curve, expiry)
      let rd = @yield.YieldTermStructure::discount(r_curve, expiry)
      phi * (spot * qd * n(phi * x1) - strike * rd * n(phi * (x1 - std_dev)))
    }
    let b = fn(phi : Double) raise {
      let x2 = @math.ln(spot / barrier) / std_dev + mu_sigma
      let qd = @yield.YieldTermStructure::discount(q_curve, expiry)
      let rd = @yield.YieldTermStructure::discount(r_curve, expiry)
      phi * (spot * qd * n(phi * x2) - strike * rd * n(phi * (x2 - std_dev)))
    }
    let c = fn(eta : Double, phi : Double) raise {
      let hs = barrier / spot
      let p0 = @math.pow(hs, 2.0 * mu)
      let p1 = p0 * hs * hs
      let y1 = @math.ln(barrier * hs / strike) / std_dev + mu_sigma
      let c1 = n(eta * y1)
      let c2 = n(eta * (y1 - std_dev))
      let qd = @yield.YieldTermStructure::discount(q_curve, expiry)
      let rd = @yield.YieldTermStructure::discount(r_curve, expiry)
      phi *
      (
        spot * qd * (if c1 == 0.0 { 0.0 } else { p1 * c1 }) -
        strike * rd * (if c2 == 0.0 { 0.0 } else { p0 * c2 })
      )
    }
    let d = fn(eta : Double, phi : Double) raise {
      let hs = barrier / spot
      let p0 = @math.pow(hs, 2.0 * mu)
      let p1 = p0 * hs * hs
      let y2 = @math.ln(barrier / spot) / std_dev + mu_sigma
      let d1 = n(eta * y2)
      let d2 = n(eta * (y2 - std_dev))
      let qd = @yield.YieldTermStructure::discount(q_curve, expiry)
      let rd = @yield.YieldTermStructure::discount(r_curve, expiry)
      phi *
      (
        spot * qd * (if d1 == 0.0 { 0.0 } else { p1 * d1 }) -
        strike * rd * (if d2 == 0.0 { 0.0 } else { p0 * d2 })
      )
    }
    let e = fn(eta : Double) raise {
      if rebate > 0.0 {
        let hs = barrier / spot
        let p0 = @math.pow(hs, 2.0 * mu)
        let x2 = @math.ln(spot / barrier) / std_dev + mu_sigma
        let y2 = @math.ln(barrier / spot) / std_dev + mu_sigma
        let n1 = n(eta * (x2 - std_dev))
        let n2 = n(eta * (y2 - std_dev))
        let rd = @yield.YieldTermStructure::discount(r_curve, expiry)
        rebate * rd * (n1 - (if n2 == 0.0 { 0.0 } else { p0 * n2 }))
      } else {
        0.0
      }
    }
    // D0238 keeps the rebate-only F branch free of date-discount queries.
    let f = fn(eta : Double) {
      if rebate > 0.0 {
        let lambda = (mu * mu + 2.0 * r / (vol * vol)).sqrt()
        let hs = barrier / spot
        let p_plus = @math.pow(hs, mu + lambda)
        let p_minus = @math.pow(hs, mu - lambda)
        let z = @math.ln(barrier / spot) / std_dev + lambda * std_dev
        let n1 = n(eta * z)
        let n2 = n(eta * (z - 2.0 * lambda * std_dev))
        rebate *
        (
          (if n1 == 0.0 { 0.0 } else { p_plus * n1 }) +
          (if n2 == 0.0 { 0.0 } else { p_minus * n2 })
        )
      } else {
        0.0
      }
    }
    let phi = if is_call { 1.0 } else { -1.0 }
    match (phi, barrier_type) {
      (1.0, DownIn) =>
        if strike >= barrier {
          c(1.0, 1.0) + e(1.0)
        } else {
          a(1.0) - b(1.0) + d(1.0, 1.0) + e(1.0)
        }
      (1.0, UpIn) =>
        if strike >= barrier {
          a(1.0) + e(-1.0)
        } else {
          b(1.0) - c(-1.0, 1.0) + d(-1.0, 1.0) + e(-1.0)
        }
      (1.0, DownOut) =>
        if strike >= barrier {
          a(1.0) - c(1.0, 1.0) + f(1.0)
        } else {
          b(1.0) - d(1.0, 1.0) + f(1.0)
        }
      (1.0, UpOut) =>
        if strike >= barrier {
          f(-1.0)
        } else {
          a(1.0) - b(1.0) + c(-1.0, 1.0) - d(-1.0, 1.0) + f(-1.0)
        }
      (-1.0, DownIn) =>
        if strike >= barrier {
          b(-1.0) - c(1.0, -1.0) + d(1.0, -1.0) + e(1.0)
        } else {
          a(-1.0) + e(1.0)
        }
      (-1.0, UpIn) =>
        if strike >= barrier {
          a(-1.0) - b(-1.0) + d(-1.0, -1.0) + e(-1.0)
        } else {
          c(-1.0, -1.0) + e(-1.0)
        }
      (-1.0, DownOut) =>
        if strike >= barrier {
          a(-1.0) - b(-1.0) + c(1.0, -1.0) - d(1.0, -1.0) + f(1.0)
        } else {
          f(1.0)
        }
      (-1.0, UpOut) =>
        if strike >= barrier {
          b(-1.0) - d(-1.0, -1.0) + f(-1.0)
        } else {
          a(-1.0) - c(-1.0, -1.0) + f(-1.0)
        }
      _ => @base.ql_fail("unknown type")
    }
  }
}

///|
pub fn AnalyticBarrierEngine::calculate(self : Self) -> Unit raise {
  let value = analytic_barrier_price(self.process, self.engine.get_arguments())
  self.engine.get_results().instrument_results.set_values(value~)
}

///|
pub impl @observe.Observable for AnalyticBarrierEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticBarrierEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticBarrierEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.BarrierOptionEngine for AnalyticBarrierEngine with fn core(
  self,
) {
  self.engine
}
