// Ported from QuantLib v1.44 ql/pricingengines/barrier/analyticdoublebarrierbinaryengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/analyticdoublebarrierbinaryengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Thema Consulting SA

///|
pub struct AnalyticDoubleBarrierBinaryEngine {
  priv engine : @valuation.GenericEngine[
    @options.DoubleBarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticDoubleBarrierBinaryEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.DoubleBarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
fn double_barrier_binary_price(
  process : @equity.GeneralizedBlackScholesProcess,
  arguments : @options.DoubleBarrierOptionArguments,
  results : @instruments.OneAssetOptionResults,
) -> Unit raise {
  let exercise = match arguments.exercise {
    Some(value) => value
    None => @base.ql_fail("null exercise given")
  }
  let barrier_type = arguments.barrier_type.unwrap_or(@instruments.KnockOut)
  match barrier_type {
    KIKO | KOKI => {
      @base.ql_require(
        @valuation.Exercise::as_american_exercise(exercise) is Some(_),
        "KIKO/KOKI options must have American exercise",
      )
      @base.ql_require(
        @valuation.Exercise::date(exercise, 0) <=
        @curvebase.TermStructure::reference_date(
          process.black_volatility().get(),
        ),
        "American option with window exercise not handled yet",
      )
    }
    KnockIn | KnockOut =>
      @base.ql_require(
        @valuation.Exercise::type_(exercise) == @valuation.European,
        "non-European exercise given",
      )
  }
  guard arguments.payoff is Some(generic_payoff) else {
    return @base.ql_require(false, "a cash-or-nothing payoff must be given")
  }
  // D0238 uses the concrete cross-package cast from K0056 for cash amount.
  guard @instruments.as_cash_or_nothing_payoff(generic_payoff) is Some(payoff) else {
    return @base.ql_require(false, "a cash-or-nothing payoff must be given")
  }
  let spot = @quotes.Quote::value(process.state_variable().get())
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let expiry = @valuation.Exercise::last_date(exercise)
  let volatility = process.black_volatility().get()
  let variance = @equityfx.BlackVolTermStructure::black_variance(
    volatility,
    expiry,
    @instruments.StrikedTypePayoff::strike(payoff),
  )
  let low = arguments.barrier_lo.unwrap_or(0.0)
  let high = arguments.barrier_hi.unwrap_or(0.0)
  @base.ql_require(low > 0.0, "positive low barrier value required")
  @base.ql_require(high > 0.0, "positive high barrier value required")
  @base.ql_require(low < high, "barrier_lo must be < barrier_hi")
  let cash = @instruments.CashOrNothingPayoff::cash_payoff(payoff)
  if spot <= low || spot >= high {
    let value = match barrier_type {
      KnockOut => 0.0
      KnockIn => cash
      KIKO => if spot >= high { 0.0 } else { cash }
      KOKI => if spot <= low { 0.0 } else { cash }
    }
    results.instrument_results.set_values(value~)
    results.greeks.set_delta(Some(0.0))
    results.greeks.set_gamma(Some(0.0))
    results.greeks.set_vega(Some(0.0))
    results.greeks.set_rho(Some(0.0))
  } else {
    @base.ql_require(variance >= 0.0, "negative variance not allowed")
    let time = @processes.StochasticProcess1D::time(process, expiry)
    @base.ql_require(time > 0.0, "expiration time must be > 0")
    let risk_free = process.risk_free_rate().get()
    let dividend = process.dividend_yield().get()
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
    let sigma_squared = variance / time
    let alpha = -0.5 * (2.0 * (r - q) / sigma_squared - 1.0)
    let beta = -0.25 * @math.pow(2.0 * (r - q) / sigma_squared - 1.0, 2.0) -
      2.0 * r / sigma_squared
    let z = @math.ln(high / low)
    let pi = @base.M_PI
    let mut total = 0.0
    let mut term = 0.0
    let value = match barrier_type {
      KnockIn | KnockOut => {
        let factor = 2.0 * pi * cash / (z * z)
        let low_alpha = @math.pow(spot / low, alpha)
        let high_alpha = @math.pow(spot / high, alpha)
        for i = 1; i < 100; i = i + 1 {
          let k = i.to_double() * pi / z
          let parity = if i % 2 == 0 { 1.0 } else { -1.0 }
          let term1 = (low_alpha - parity * high_alpha) /
            (alpha * alpha + k * k)
          let term2 = @math.sin(k * @math.ln(spot / low))
          let term3 = @math.exp(-0.5 * (k * k - beta) * variance)
          term = factor * i.to_double() * term1 * term2 * term3
          total = total + term
        }
        @base.ql_require(
          term.abs() < 1.0e-8,
          "serie did not converge sufficiently fast",
        )
        if barrier_type == @instruments.KnockOut {
          0.0.max(total)
        } else {
          let rd = @yield.YieldTermStructure::discount(risk_free, expiry)
          @base.ql_require(rd > 0.0, "positive discount required")
          0.0.max(cash * rd - total)
        }
      }
      KIKO | KOKI => {
        let (lower, upper) = if barrier_type == @instruments.KOKI {
          (high, low)
        } else {
          (low, high)
        }
        let z = @math.ln(upper / lower)
        let log_s_l = @math.ln(spot / lower)
        for i = 1; i < 1000; i = i + 1 {
          let k = i.to_double() * pi / z
          let factor = k * k - beta
          let term1 = (beta - k * k * @math.exp(-0.5 * factor * variance)) /
            factor
          term = 2.0 /
            (i.to_double() * pi) *
            term1 *
            @math.sin(i.to_double() * pi / z * log_s_l)
          total = total + term
        }
        total = (total + (1.0 - log_s_l / z)) *
          (cash * @math.pow(spot / lower, alpha))
        @base.ql_require(
          term.abs() < 1.0e-8,
          "serie did not converge sufficiently fast",
        )
        0.0.max(total)
      }
    }
    results.instrument_results.set_values(value~)
  }
}

///|
pub fn AnalyticDoubleBarrierBinaryEngine::calculate(self : Self) -> Unit raise {
  double_barrier_binary_price(
    self.process,
    self.engine.get_arguments(),
    self.engine.get_results(),
  )
}

///|
pub impl @observe.Observable for AnalyticDoubleBarrierBinaryEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDoubleBarrierBinaryEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDoubleBarrierBinaryEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.DoubleBarrierOptionEngine for AnalyticDoubleBarrierBinaryEngine with fn core(
  self,
) {
  self.engine
}
