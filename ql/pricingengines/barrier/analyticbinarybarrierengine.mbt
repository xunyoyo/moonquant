// Ported from QuantLib v1.44 ql/pricingengines/barrier/analyticbinarybarrierengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/analyticbinarybarrierengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Thema Consulting SA

///|
pub struct AnalyticBinaryBarrierEngine {
  priv engine : @valuation.GenericEngine[
    @options.BarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticBinaryBarrierEngine::new(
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
fn binary_barrier_log_cumulative_normal(x : Double) -> Double raise {
  if x > -30.0 {
    let normal = @distributions.CumulativeNormalDistribution::new()
    @math.ln(@distributions.CumulativeNormalDistribution::evaluate(normal, x))
  } else {
    let z2 = 1.0 / (x * x)
    -0.5 * x * x -
    @math.ln(-x) -
    0.5 * @math.ln(@base.M_TWOPI) +
    @math.ln_1p(-z2 * (1.0 - z2 * (3.0 - 15.0 * z2)))
  }
}

///|
fn binary_barrier_cash_payoff(
  payoff : &@instruments.StrikedTypePayoff,
) -> @instruments.CashOrNothingPayoff raise @base.QlError {
  match @instruments.as_cash_or_nothing_payoff(payoff) {
    Some(value) => value
    None => @base.ql_fail("a cash-or-nothing payoff must be given")
  }
}

///|
fn binary_barrier_value(
  process : @equity.GeneralizedBlackScholesProcess,
  arguments : @options.BarrierOptionArguments,
  results : @instruments.OneAssetOptionResults,
) -> Unit raise {
  let exercise = match arguments.exercise {
    Some(value) => value
    None => @base.ql_fail("null exercise given")
  }
  guard @valuation.Exercise::as_american_exercise(exercise) is Some(american) else {
    return @base.ql_require(false, "non-American exercise given")
  }
  @base.ql_require(
    @valuation.EarlyExercise::payoff_at_expiry(american),
    "payoff must be at expiry",
  )
  @base.ql_require(
    @valuation.Exercise::date(exercise, 0) <=
    @curvebase.TermStructure::reference_date(process.black_volatility().get()),
    "American option with window exercise not handled yet",
  )
  let payoff = match arguments.payoff {
    Some(value) => value
    None => @base.ql_fail("non-striked payoff given")
  }
  let spot = @quotes.Quote::value(process.state_variable().get())
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let expiry = @valuation.Exercise::last_date(exercise)
  let volatility = process.black_volatility().get()
  let variance = @equityfx.BlackVolTermStructure::black_variance(
    volatility,
    expiry,
    payoff.strike(),
  )
  let barrier = arguments.barrier.unwrap_or(0.0)
  @base.ql_require(barrier > 0.0, "positive barrier value required")
  let barrier_type = arguments.barrier_type.unwrap_or(@instruments.DownIn)
  let knocked_out = match barrier_type {
    DownOut => spot <= barrier
    UpOut => spot >= barrier
    _ => false
  }
  if knocked_out {
    results.instrument_results.set_values(value=0.0)
    results.greeks.set_delta(Some(0.0))
    results.greeks.set_gamma(Some(0.0))
    results.greeks.set_vega(Some(0.0))
    results.greeks.set_theta(Some(0.0))
    results.greeks.set_rho(Some(0.0))
    results.greeks.set_dividend_rho(Some(0.0))
  } else {
    let knocked_in = match barrier_type {
      DownIn => spot <= barrier
      UpIn => spot >= barrier
      _ => false
    }
    if knocked_in {
      let risk_free = process.risk_free_rate().get()
      let dividend = process.dividend_yield().get()
      let discount = @yield.YieldTermStructure::discount(risk_free, expiry)
      let dividend_discount = @yield.YieldTermStructure::discount(
        dividend, expiry,
      )
      let std_dev = variance.sqrt()
      // The European cash digital uses the contractual payout, even if a
      // derived payoff overrides evaluation. Pass its concrete cash payoff.
      let kind = @instruments.StrikedTypePayoff::payoff_kind(payoff)
      let calculator_payoff : &@instruments.StrikedTypePayoff = match kind {
        @instruments.CashOrNothing => {
          let cash_payoff : &@instruments.StrikedTypePayoff = binary_barrier_cash_payoff(
            payoff,
          )
          cash_payoff
        }
        _ => payoff
      }
      let calculator = @formulas.BlackScholesCalculator::from_payoff(
        calculator_payoff, spot, dividend_discount, std_dev, discount,
      )
      let volatility_time = @curvebase.TermStructure::time_from_reference(
        volatility, expiry,
      )
      let risk_free_time = @curvebase.TermStructure::time_from_reference(
        risk_free, expiry,
      )
      let dividend_time = @curvebase.TermStructure::time_from_reference(
        dividend, expiry,
      )
      results.instrument_results.set_values(value=calculator.value())
      results.greeks.set_delta(Some(calculator.delta()))
      results.greeks.set_gamma(Some(calculator.gamma()))
      results.greeks.set_vega(Some(calculator.vega(volatility_time)))
      results.greeks.set_theta(Some(calculator.theta(volatility_time)))
      results.greeks.set_rho(Some(calculator.rho(risk_free_time)))
      results.greeks.set_dividend_rho(
        Some(calculator.dividend_rho(dividend_time)),
      )
    } else {
      let risk_free = process.risk_free_rate().get()
      let dividend = process.dividend_yield().get()
      let discount = @yield.YieldTermStructure::discount(risk_free, expiry)
      let dividend_discount = @yield.YieldTermStructure::discount(
        dividend, expiry,
      )
      @base.ql_require(discount > 0.0, "positive discount required")
      @base.ql_require(
        dividend_discount > 0.0,
        "positive dividend discount required",
      )
      @base.ql_require(variance >= 0.0, "negative variance not allowed")
      let is_down = match barrier_type {
        DownIn | DownOut => true
        UpIn | UpOut => false
      }
      let is_call = @instruments.TypePayoff::option_type(payoff) ==
        @valuation.Call
      let strike = payoff.strike()
      let mu = @math.ln(dividend_discount / discount) / variance - 0.5
      let kind = @instruments.StrikedTypePayoff::payoff_kind(payoff)
      let cash = match kind {
        @instruments.CashOrNothing => {
          // D0238 and K0056 preserve cashPayoff() without evaluating a probe price.
          let cash_payoff = binary_barrier_cash_payoff(payoff)
          @instruments.CashOrNothingPayoff::cash_payoff(cash_payoff)
        }
        @instruments.AssetOrNothing => spot * dividend_discount / discount
        _ => 0.0
      }
      let mu = if kind == @instruments.AssetOrNothing { mu + 1.0 } else { mu }
      let log_spot_strike = @math.ln(spot / strike)
      let log_spot_barrier = @math.ln(spot / barrier)
      let log_barrier_spot = @math.ln(barrier / spot)
      let log_barrier2_spot_strike = @math.ln(
        barrier * barrier / (spot * strike),
      )
      let mut power = @math.pow(barrier / spot, 2.0 * mu)
      let eta = if is_down { 1.0 } else { -1.0 }
      let phi = if is_call { 1.0 } else { -1.0 }
      let std_dev = variance.sqrt()
      let (cum_x1, cum_x2, cum_y1_value, cum_y2_value) = if variance >=
        @base.QL_EPSILON {
        let x1 = phi * (log_spot_strike / std_dev + mu * std_dev)
        let x2 = phi * (log_spot_barrier / std_dev + mu * std_dev)
        let y1 = eta * (log_barrier2_spot_strike / std_dev + mu * std_dev)
        let y2 = eta * (log_barrier_spot / std_dev + mu * std_dev)
        let normal = @distributions.CumulativeNormalDistribution::new()
        (
          @distributions.CumulativeNormalDistribution::evaluate(normal, x1),
          @distributions.CumulativeNormalDistribution::evaluate(normal, x2),
          @distributions.CumulativeNormalDistribution::evaluate(normal, y1),
          @distributions.CumulativeNormalDistribution::evaluate(normal, y2),
        )
      } else {
        (
          if log_spot_strike > 0.0 {
            1.0
          } else {
            0.0
          },
          if log_spot_barrier > 0.0 {
            1.0
          } else {
            0.0
          },
          if log_barrier2_spot_strike > 0.0 {
            1.0
          } else {
            0.0
          },
          if log_barrier_spot > 0.0 {
            1.0
          } else {
            0.0
          },
        )
      }
      let mut cum_y1 = cum_y1_value
      let mut cum_y2 = cum_y2_value
      if variance >= @base.QL_EPSILON && !power.is_finite() {
        let y1 = eta * (log_barrier2_spot_strike / std_dev + mu * std_dev)
        let y2 = eta * (log_barrier_spot / std_dev + mu * std_dev)
        cum_y1 = @math.exp(
          2.0 * mu * log_barrier_spot + binary_barrier_log_cumulative_normal(y1),
        )
        cum_y2 = @math.exp(
          2.0 * mu * log_barrier_spot + binary_barrier_log_cumulative_normal(y2),
        )
        power = 1.0
      }
      let alpha = match barrier_type {
        DownIn =>
          if is_call {
            if strike >= barrier {
              power * cum_y1
            } else {
              cum_x1 - cum_x2 + power * cum_y2
            }
          } else if strike >= barrier {
            cum_x2 + power * (-cum_y1 + cum_y2)
          } else {
            cum_x1
          }
        UpIn =>
          if is_call {
            if strike >= barrier {
              cum_x1
            } else {
              cum_x2 + power * (-cum_y1 + cum_y2)
            }
          } else if strike >= barrier {
            cum_x1 - cum_x2 + power * cum_y2
          } else {
            power * cum_y1
          }
        DownOut =>
          if is_call {
            if strike >= barrier {
              cum_x1 - power * cum_y1
            } else {
              cum_x2 - power * cum_y2
            }
          } else if strike >= barrier {
            cum_x1 - cum_x2 + power * (cum_y1 - cum_y2)
          } else {
            0.0
          }
        UpOut =>
          if is_call {
            if strike >= barrier {
              0.0
            } else {
              cum_x1 - cum_x2 + power * (cum_y1 - cum_y2)
            }
          } else if strike >= barrier {
            cum_x2 - power * cum_y2
          } else {
            cum_x1 - power * cum_y1
          }
      }
      results.instrument_results.set_values(value=discount * cash * alpha)
    }
  }
}

///|
pub fn AnalyticBinaryBarrierEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  binary_barrier_value(self.process, arguments, self.engine.get_results())
}

///|
pub impl @observe.Observable for AnalyticBinaryBarrierEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticBinaryBarrierEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticBinaryBarrierEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.BarrierOptionEngine for AnalyticBinaryBarrierEngine with fn core(
  self,
) {
  self.engine
}
