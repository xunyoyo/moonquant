// Ported from QuantLib v1.44 ql/pricingengines/vanilla/juquadraticengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/juquadraticengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Neil Firth
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2013 Fabien Le Floc'h

///|
/// Pricing engine for American options with Ju's quadratic approximation.
pub struct JuQuadraticApproximationEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
/// Constructs the engine and registers it with its process.
pub fn JuQuadraticApproximationEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> JuQuadraticApproximationEngine raise @base.QlError {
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
/// Calculates the Ju quadratic approximation and its available Greeks.
pub impl @valuation.AbstractPricingEngine for JuQuadraticApproximationEngine with fn calculate(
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
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let variance = @equityfx.BlackVolTermStructure::black_variance(
    volatility, expiry, strike,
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
  let results = self.engine.get_results()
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
    let cumulative = @distributions.CumulativeNormalDistribution::new()
    let normal = @distributions.NormalDistribution::new()
    let critical = BaroneAdesiWhaleyApproximationEngine::critical_price(
      payoff,
      risk_free_discount,
      dividend_discount,
      variance,
      tolerance=0.000001,
    )
    let forward_critical = critical * dividend_discount / risk_free_discount
    let alpha = -2.0 * @math.ln(risk_free_discount) / variance
    let beta = 2.0 * @math.ln(dividend_discount / risk_free_discount) / variance
    let h = 1.0 - risk_free_discount
    let phi = match option_type {
      @valuation.Call => 1.0
      @valuation.Put => -1.0
    }
    let alpha_over_h = if !@ql_math.close(risk_free_discount, 1.0, n=1000) {
      alpha / h
    } else {
      2.0 / variance
    }
    let temp_root = ((beta - 1.0) * (beta - 1.0) + 4.0 * alpha_over_h).sqrt()
    let lambda = (-(beta - 1.0) + phi * temp_root) / 2.0
    let alpha_lambda_prime = -phi * alpha_over_h * alpha_over_h / temp_root
    let black_critical = @formulas.black_formula(
        option_type,
        strike,
        forward_critical,
        variance.sqrt(),
      ) *
      risk_free_discount
    let h_a = phi * (critical - strike) - black_critical
    let d1_critical = (@math.ln(forward_critical / strike) + 0.5 * variance) /
      variance.sqrt()
    let d2_critical = d1_critical - variance.sqrt()
    let part1 = forward_critical *
      normal.evaluate(d1_critical) /
      variance.sqrt()
    let part2 = 2.0 *
      phi *
      forward_critical *
      cumulative.evaluate(phi * d1_critical) *
      @math.ln(dividend_discount) /
      variance
    let part3 = phi * alpha * strike * cumulative.evaluate(phi * d2_critical)
    let alpha_v_e_h = part1 + part2 + part3
    let b = (1.0 - h) * alpha_lambda_prime / (2.0 * (2.0 * lambda + beta - 1.0))
    let c = -((1.0 - h) / (2.0 * lambda + beta - 1.0)) *
      (
        alpha_v_e_h / h_a +
        alpha_over_h +
        alpha_lambda_prime / (2.0 * lambda + beta - 1.0)
      )
    let spot_critical_log = @math.ln(spot / critical)
    let chi = spot_critical_log * (b * spot_critical_log + c)
    if phi * (critical - spot) > 0.0 {
      let power = @math.pow(spot / critical, lambda)
      let mut value = black.value() + h_a * power / (1.0 - chi)
      let temp_chi_prime = 2.0 * b / spot * spot_critical_log
      let chi_prime = temp_chi_prime + c / spot
      let chi_double_prime = 2.0 * b / (spot * spot) -
        temp_chi_prime / spot -
        c / (spot * spot)
      let d1_spot = (@math.ln(forward_price / strike) + 0.5 * variance) /
        variance.sqrt()
      let mut delta = phi *
        dividend_discount *
        cumulative.evaluate(phi * d1_spot) +
        (
          lambda / (spot * (1.0 - chi)) +
          chi_prime / ((1.0 - chi) * (1.0 - chi))
        ) *
        h_a *
        power
      let mut gamma = dividend_discount *
        normal.evaluate(phi * d1_spot) /
        (spot * variance.sqrt()) +
        (
          2.0 * lambda * chi_prime / (spot * (1.0 - chi) * (1.0 - chi)) +
          2.0 *
          chi_prime *
          chi_prime /
          ((1.0 - chi) * (1.0 - chi) * (1.0 - chi)) +
          chi_double_prime / ((1.0 - chi) * (1.0 - chi)) +
          lambda * (lambda - 1.0) / (spot * spot * (1.0 - chi))
        ) *
        h_a *
        power
      let exercise_value = @valuation.Payoff::evaluate(payoff, spot)
      if value < exercise_value {
        value = exercise_value
        delta = phi
        gamma = 0.0
      }
      results.instrument_results.set_values(value~)
      results.greeks.set_delta(Some(delta))
      results.greeks.set_gamma(Some(gamma))
    } else {
      results.instrument_results.set_values(value=phi * (spot - strike))
      results.greeks.set_delta(Some(phi))
      results.greeks.set_gamma(Some(0.0))
    }
  }
}

///|
pub impl @observe.Observable for JuQuadraticApproximationEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for JuQuadraticApproximationEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @instruments.OneAssetOptionEngine for JuQuadraticApproximationEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for JuQuadraticApproximationEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
