// Ported from QuantLib v1.44 ql/pricingengines/vanilla/baroneadesiwhaleyengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/baroneadesiwhaleyengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2003, 2006 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
/// Barone-Adesi and Whaley approximation engine for American options.
pub struct BaroneAdesiWhaleyApproximationEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
/// Constructs the engine and registers it with its process.
pub fn BaroneAdesiWhaleyApproximationEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> BaroneAdesiWhaleyApproximationEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
/// Returns the critical underlying price used by the early-exercise approximation.
pub fn BaroneAdesiWhaleyApproximationEngine::critical_price(
  payoff : &@instruments.StrikedTypePayoff,
  risk_free_discount : Double,
  dividend_discount : Double,
  variance : Double,
  tolerance? : Double,
) -> Double raise {
  let tolerance = tolerance.unwrap_or(0.000001)
  @base.ql_require(
    risk_free_discount <= 1.0,
    "the Barone-Adesi-Whaley approximation is not applicable with negative interest rates (risk-free discount factor: " +
    risk_free_discount.to_string() +
    ")",
  )
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let option_type = @instruments.TypePayoff::option_type(payoff)
  let n = 2.0 * @math.ln(dividend_discount / risk_free_discount) / variance
  let m = -2.0 * @math.ln(risk_free_discount) / variance
  let b_t = @math.ln(dividend_discount / risk_free_discount)
  let seed = match option_type {
    Call => {
      let q_u = (-(n - 1.0) + ((n - 1.0) * (n - 1.0) + 4.0 * m).sqrt()) / 2.0
      let s_u = strike / (1.0 - 1.0 / q_u)
      let h = -(b_t + 2.0 * variance.sqrt()) * strike / (s_u - strike)
      strike + (s_u - strike) * (1.0 - @math.exp(h))
    }
    Put => {
      let q_u = (-(n - 1.0) - ((n - 1.0) * (n - 1.0) + 4.0 * m).sqrt()) / 2.0
      let s_u = strike / (1.0 - 1.0 / q_u)
      let h = (b_t - 2.0 * variance.sqrt()) * strike / (strike - s_u)
      let seed = s_u + (strike - s_u) * @math.exp(h)
      if !(seed > 0.0) || !seed.is_finite() {
        s_u
      } else {
        seed
      }
    }
  }
  let mut si = seed
  let mut forward_si = si * dividend_discount / risk_free_discount
  let mut d1 = (@math.ln(forward_si / strike) + 0.5 * variance) /
    variance.sqrt()
  let cumulative = @distributions.CumulativeNormalDistribution::new()
  let k = if @ql_math.close(risk_free_discount, 1.0, n=1000) {
    2.0 / variance
  } else {
    -2.0 *
    @math.ln(risk_free_discount) /
    (variance * (1.0 - risk_free_discount))
  }
  let temp = @formulas.black_formula(
      option_type,
      strike,
      forward_si,
      variance.sqrt(),
    ) *
    risk_free_discount
  let q = match option_type {
    Call => (-(n - 1.0) + ((n - 1.0) * (n - 1.0) + 4.0 * k).sqrt()) / 2.0
    Put => (-(n - 1.0) - ((n - 1.0) * (n - 1.0) + 4.0 * k).sqrt()) / 2.0
  }
  let mut lhs = 0.0
  let mut rhs = 0.0
  let mut bi = 0.0
  match option_type {
    Call => {
      lhs = si - strike
      rhs = temp + (1.0 - dividend_discount * cumulative.evaluate(d1)) * si / q
      bi = dividend_discount * cumulative.evaluate(d1) * (1.0 - 1.0 / q) +
        (1.0 - dividend_discount * cumulative.derivative(d1) / variance.sqrt()) /
        q
      while (lhs - rhs).abs() / strike > tolerance {
        si = (strike + rhs - bi * si) / (1.0 - bi)
        forward_si = si * dividend_discount / risk_free_discount
        d1 = (@math.ln(forward_si / strike) + 0.5 * variance) / variance.sqrt()
        lhs = si - strike
        let temp2 = @formulas.black_formula(
            option_type,
            strike,
            forward_si,
            variance.sqrt(),
          ) *
          risk_free_discount
        rhs = temp2 +
          (1.0 - dividend_discount * cumulative.evaluate(d1)) * si / q
        bi = dividend_discount * cumulative.evaluate(d1) * (1.0 - 1.0 / q) +
          (
            1.0 -
            dividend_discount * cumulative.derivative(d1) / variance.sqrt()
          ) /
          q
      }
    }
    Put => {
      lhs = strike - si
      rhs = temp - (1.0 - dividend_discount * cumulative.evaluate(-d1)) * si / q
      bi = -dividend_discount * cumulative.evaluate(-d1) * (1.0 - 1.0 / q) -
        (1.0 + dividend_discount * cumulative.derivative(-d1) / variance.sqrt()) /
        q
      while (lhs - rhs).abs() / strike > tolerance {
        si = (strike - rhs + bi * si) / (1.0 + bi)
        forward_si = si * dividend_discount / risk_free_discount
        d1 = (@math.ln(forward_si / strike) + 0.5 * variance) / variance.sqrt()
        lhs = strike - si
        let temp2 = @formulas.black_formula(
            option_type,
            strike,
            forward_si,
            variance.sqrt(),
          ) *
          risk_free_discount
        rhs = temp2 -
          (1.0 - dividend_discount * cumulative.evaluate(-d1)) * si / q
        bi = -dividend_discount * cumulative.evaluate(-d1) * (1.0 - 1.0 / q) -
          (
            1.0 +
            dividend_discount * cumulative.derivative(-d1) / variance.sqrt()
          ) /
          q
      }
    }
  }
  si
}

///|
pub impl @observe.Observable for BaroneAdesiWhaleyApproximationEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for BaroneAdesiWhaleyApproximationEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for BaroneAdesiWhaleyApproximationEngine with fn calculate(
  self,
) raise {
  let arguments = self.engine.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.American,
    "not an American Option",
  )
  let american = match exercise.as_american_exercise() {
    Some(american) => american
    None => @base.ql_fail("non-American exercise given")
  }
  @base.ql_require(
    !@valuation.EarlyExercise::payoff_at_expiry(american),
    "payoff at expiry not handled",
  )
  let payoff = match arguments.payoff {
    Some(payoff) =>
      match @instruments.as_striked_type_payoff(payoff) {
        Some(payoff) => payoff
        None => @base.ql_fail("non-striked payoff given")
      }
    None => @base.ql_fail("no payoff given")
  }
  let expiry = @valuation.Exercise::last_date(american)
  let volatility = self.process.black_volatility().get()
  let dividends = self.process.dividend_yield().get()
  let risk_free = self.process.risk_free_rate().get()
  let variance = @equityfx.BlackVolTermStructure::black_variance(
    volatility,
    expiry,
    @instruments.StrikedTypePayoff::strike(payoff),
  )
  let dividend_discount = @yield.YieldTermStructure::discount(dividends, expiry)
  let risk_free_discount = @yield.YieldTermStructure::discount(
    risk_free, expiry,
  )
  let spot = @quotes.Quote::value(self.process.state_variable().get())
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let forward_price = spot * dividend_discount / risk_free_discount
  let black = @formulas.BlackCalculator::from_payoff(
    payoff,
    forward_price,
    variance.sqrt(),
    discount=risk_free_discount,
  )
  let option_type = @instruments.TypePayoff::option_type(payoff)
  let never_early = (
      dividend_discount >= 1.0 &&
      dividend_discount >= risk_free_discount &&
      option_type == @valuation.Call
    ) ||
    (
      risk_free_discount >= 1.0 &&
      risk_free_discount >= dividend_discount &&
      option_type == @valuation.Put
    )
  let results = self.engine.get_results()
  if never_early {
    results.instrument_results.set_values(value=black.value())
    results.greeks.set_delta(Some(black.delta(spot)))
    results.more_greeks.set_delta_forward(Some(black.delta_forward()))
    results.more_greeks.set_elasticity(Some(black.elasticity(spot)))
    results.greeks.set_gamma(Some(black.gamma(spot)))
    let risk_free_time = @curvebase.TermStructure::day_counter(risk_free).year_fraction(
      @curvebase.TermStructure::reference_date(risk_free),
      expiry,
    )
    results.greeks.set_rho(Some(black.rho(risk_free_time)))
    let dividend_time = @curvebase.TermStructure::day_counter(dividends).year_fraction(
      @curvebase.TermStructure::reference_date(dividends),
      expiry,
    )
    results.greeks.set_dividend_rho(Some(black.dividend_rho(dividend_time)))
    let volatility_time = @curvebase.TermStructure::day_counter(volatility).year_fraction(
      @curvebase.TermStructure::reference_date(volatility),
      expiry,
    )
    results.greeks.set_vega(Some(black.vega(volatility_time)))
    results.greeks.set_theta(Some(black.theta(spot, volatility_time)))
    results.more_greeks.set_theta_per_day(
      Some(black.theta_per_day(spot, volatility_time)),
    )
    results.more_greeks.set_strike_sensitivity(Some(black.strike_sensitivity()))
    results.more_greeks.set_itm_cash_probability(
      Some(black.itm_cash_probability()),
    )
  } else if variance < @base.QL_EPSILON {
    results.instrument_results.set_values(
      value=black.value().max(@valuation.Payoff::evaluate(payoff, spot)),
    )
  } else {
    let critical = BaroneAdesiWhaleyApproximationEngine::critical_price(
      payoff,
      risk_free_discount,
      dividend_discount,
      variance,
      tolerance=0.000001,
    )
    let forward_critical = critical * dividend_discount / risk_free_discount
    let d1 = (
        @math.ln(
          forward_critical / @instruments.StrikedTypePayoff::strike(payoff),
        ) +
        0.5 * variance
      ) /
      variance.sqrt()
    let n = 2.0 * @math.ln(dividend_discount / risk_free_discount) / variance
    let k = if @ql_math.close(risk_free_discount, 1.0, n=1000) {
      2.0 / variance
    } else {
      -2.0 *
      @math.ln(risk_free_discount) /
      (variance * (1.0 - risk_free_discount))
    }
    let q = match option_type {
      Call => (-(n - 1.0) + ((n - 1.0) * (n - 1.0) + 4.0 * k).sqrt()) / 2.0
      Put => (-(n - 1.0) - ((n - 1.0) * (n - 1.0) + 4.0 * k).sqrt()) / 2.0
    }
    let cumulative = @distributions.CumulativeNormalDistribution::new()
    let value = match option_type {
      Call => {
        let coefficient = critical /
          q *
          (1.0 - dividend_discount * cumulative.evaluate(d1))
        if spot < critical {
          black.value() + coefficient * @math.pow(spot / critical, q)
        } else {
          spot - @instruments.StrikedTypePayoff::strike(payoff)
        }
      }
      Put => {
        let coefficient = -critical /
          q *
          (1.0 - dividend_discount * cumulative.evaluate(-d1))
        if spot > critical {
          black.value() + coefficient * @math.pow(spot / critical, q)
        } else {
          @instruments.StrikedTypePayoff::strike(payoff) - spot
        }
      }
    }
    results.instrument_results.set_values(value~)
  }
}

///|
pub impl @instruments.OneAssetOptionEngine for BaroneAdesiWhaleyApproximationEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for BaroneAdesiWhaleyApproximationEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
