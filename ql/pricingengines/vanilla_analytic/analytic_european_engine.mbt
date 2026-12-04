// Ported from QuantLib v1.44 `ql/pricingengines/vanilla/analyticeuropeanengine.cpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl
//
// Ported from QuantLib v1.44 `ql/pricingengines/blackcalculator.cpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004, 2005, 2006 Ferdinando Ametrano
// Copyright (C) 2006 StatPro Italia srl

///|
/// Builds a Black-Scholes engine with constant volatility based on the risk-free curve's time convention.
pub fn analytic_european_engine(
  spot : &@quotes.Quote,
  risk_free : @yield.FlatForward,
  dividends : @yield.FlatForward,
  volatility : Double,
) -> @valuation.PricingEngine[@options.EuropeanOptionArguments, Double] raise @base.QlError {
  @base.ql_require(
    volatility >= 0.0 && volatility.is_finite(),
    "volatility must be nonnegative and finite",
  )
  let engine = @valuation.PricingEngine::new(fn(
    arguments : @options.EuropeanOptionArguments,
  ) raise {
    let spot_value = @quotes.Quote::value(spot)
    @base.ql_require(
      spot_value > 0.0 && spot_value.is_finite(),
      "spot must be positive and finite",
    )
    @base.ql_require(
      arguments.strike >= 0.0 && arguments.strike.is_finite(),
      "strike must be nonnegative and finite",
    )
    let discount = risk_free.discount(arguments.expiry)
    let dividend_discount = dividends.discount(arguments.expiry)
    let forward = spot_value * dividend_discount / discount
    let standard_deviation = volatility *
      risk_free.time_from_reference(arguments.expiry).sqrt()
    @base.ql_require(
      discount > 0.0 &&
      discount.is_finite() &&
      forward > 0.0 &&
      forward.is_finite() &&
      standard_deviation.is_finite(),
      "invalid Black-Scholes inputs",
    )
    if arguments.strike == 0.0 {
      return match arguments.option_type {
        Call => discount * forward
        Put => 0.0
      }
    }
    let sign = match arguments.option_type {
      Call => 1.0
      Put => -1.0
    }
    if standard_deviation == 0.0 {
      return discount * @cmp.maximum(sign * (forward - arguments.strike), 0.0)
    }
    let d1 = (@math.ln(forward) - @math.ln(arguments.strike)) /
      standard_deviation +
      0.5 * standard_deviation
    let d2 = d1 - standard_deviation
    let forward_term = forward * normal_cdf(sign * d1)
    let strike_term = arguments.strike * normal_cdf(sign * d2)
    discount * @cmp.maximum(sign * (forward_term - strike_term), 0.0)
  })
  let node = @observe.Observable::node(engine)
  node.register_with(@observe.Observable::node(spot))
  node.register_with(@observe.Observable::node(risk_free))
  node.register_with(@observe.Observable::node(dividends))
  engine
}

///|
fn normal_cdf(x : Double) -> Double {
  0.5 * @special.erfc(-x * 0.7071067811865476)
}
