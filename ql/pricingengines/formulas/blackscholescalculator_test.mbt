// Ported from QuantLib v1.44 ql/pricingengines/blackscholescalculator.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "BlackScholesCalculator exposes inherited BlackCalculator methods" {
  let spot = 98.0
  let growth = 1.02
  let discount = 0.95
  let std_dev = 0.20
  let maturity = 1.0
  let calculator = BlackScholesCalculator::new(
    @valuation.Call,
    105.0,
    spot,
    growth,
    std_dev,
    discount,
  )
  let black = BlackCalculator::new(
    @valuation.Call,
    105.0,
    spot * growth / discount,
    std_dev,
    discount~,
  )

  assert_eq(calculator.value(), black.value())
  assert_eq(calculator.alpha(), black.alpha())
  assert_eq(calculator.beta(), black.beta())
  assert_eq(calculator.delta_forward(), black.delta_forward())
  assert_eq(calculator.elasticity_forward(), black.elasticity_forward())
  assert_eq(calculator.gamma_forward(), black.gamma_forward())
  assert_eq(calculator.rho(maturity), black.rho(maturity))
  assert_eq(calculator.dividend_rho(maturity), black.dividend_rho(maturity))
  assert_eq(calculator.vega(maturity), black.vega(maturity))
  assert_eq(calculator.itm_cash_probability(), black.itm_cash_probability())
  assert_eq(calculator.itm_asset_probability(), black.itm_asset_probability())
  assert_eq(calculator.strike_sensitivity(), black.strike_sensitivity())
  assert_eq(calculator.strike_gamma(), black.strike_gamma())
  assert_eq(calculator.vanna(spot, maturity), black.vanna(spot, maturity))
  assert_eq(calculator.volga(maturity), black.volga(maturity))
  assert_eq(calculator.delta(), black.delta(spot))
  assert_eq(calculator.elasticity(), black.elasticity(spot))
  assert_eq(calculator.gamma(), black.gamma(spot))
  assert_eq(calculator.theta(maturity), black.theta(spot, maturity))
  assert_eq(
    calculator.theta_per_day(maturity),
    black.theta_per_day(spot, maturity),
  )

  let other_spot = 101.0
  assert_eq(calculator.delta_at_spot(other_spot), black.delta(other_spot))
  assert_eq(
    calculator.elasticity_at_spot(other_spot),
    black.elasticity(other_spot),
  )
  assert_eq(calculator.gamma_at_spot(other_spot), black.gamma(other_spot))
  assert_eq(
    calculator.theta_at_spot(other_spot, maturity),
    black.theta(other_spot, maturity),
  )
  assert_eq(
    calculator.theta_per_day_at_spot(other_spot, maturity),
    black.theta_per_day(other_spot, maturity),
  )
}
