///|
test "analytic American call derivatives match local price changes" {
  let spot = 120.0
  let strike = 100.0
  let risk_free_discount = 0.95
  let dividend_discount = 0.97
  let variance = 0.04
  let approximation = bs_american_call(
    spot, strike, risk_free_discount, dividend_discount, variance,
  )
  assert_eq(approximation.exercise_type, "American")

  let spot_step = 0.01
  let spot_up = bs_american_call(
      spot + spot_step,
      strike,
      risk_free_discount,
      dividend_discount,
      variance,
    ).price.value
  let spot_down = bs_american_call(
      spot - spot_step,
      strike,
      risk_free_discount,
      dividend_discount,
      variance,
    ).price.value
  let delta = (spot_up - spot_down) / (2.0 * spot_step)
  let gamma = (spot_up - 2.0 * approximation.price.value + spot_down) /
    (spot_step * spot_step)
  assert_true((approximation.price.spot - delta).abs() < 0.00001)
  assert_true((approximation.price.spot2 - gamma).abs() < 0.0001)

  let discount_step = 0.00001
  let rf_up = bs_american_call(
      spot,
      strike,
      risk_free_discount + discount_step,
      dividend_discount,
      variance,
    ).price.value
  let rf_down = bs_american_call(
      spot,
      strike,
      risk_free_discount - discount_step,
      dividend_discount,
      variance,
    ).price.value
  let risk_free_discount_derivative = (rf_up - rf_down) / (2.0 * discount_step)
  assert_true(
    (approximation.price.risk_free_discount - risk_free_discount_derivative).abs() <
    0.0001,
  )

  let dividend_up = bs_american_call(
      spot,
      strike,
      risk_free_discount,
      dividend_discount + discount_step,
      variance,
    ).price.value
  let dividend_down = bs_american_call(
      spot,
      strike,
      risk_free_discount,
      dividend_discount - discount_step,
      variance,
    ).price.value
  let dividend_discount_derivative = (dividend_up - dividend_down) /
    (2.0 * discount_step)
  assert_true(
    (approximation.price.dividend_discount - dividend_discount_derivative).abs() <
    0.0001,
  )

  let variance_step = 0.000001
  let variance_up = bs_american_call(
      spot,
      strike,
      risk_free_discount,
      dividend_discount,
      variance + variance_step,
    ).price.value
  let variance_down = bs_american_call(
      spot,
      strike,
      risk_free_discount,
      dividend_discount,
      variance - variance_step,
    ).price.value
  let variance_derivative = (variance_up - variance_down) /
    (2.0 * variance_step)
  assert_true(
    (approximation.price.variance - variance_derivative).abs() < 0.001,
  )
}

///|
test "immediate exercise result is capped by the European call" {
  let approximation = bs_american_call(
    140.0,
    100.0,
    @math.exp(0.001),
    1.0,
    0.04,
  )
  assert_eq(approximation.exercise_type, "European")
  assert_true((approximation.price.value - 40.355692).abs() < 0.00001)

  // Put-call symmetry maps S=100, K=140, r=0, q=-0.1% to the same call.
  let transformed_put = bs_american_call(
    140.0,
    100.0,
    @math.exp(0.001),
    1.0,
    0.04,
  )
  assert_eq(transformed_put.exercise_type, "European")
  assert_true((transformed_put.price.value - 40.355692).abs() < 0.00001)
}

///|
test "American rate sensitivities include the term year fractions" {
  let approximation = bs_american_call_with_times(
    120.0,
    100.0,
    @math.exp(-0.05),
    @math.exp(-0.03),
    0.04,
    2.0,
    2.0,
    2.0,
  )
  assert_eq(approximation.exercise_type, "American")
  let rho = -2.0 * @math.exp(-0.05) * approximation.price.risk_free_discount
  let dividend_rho = -2.0 *
    @math.exp(-0.03) *
    approximation.price.dividend_discount
  assert_true((rho - 155.399).abs() < 0.02)
  assert_true((dividend_rho + 201.117).abs() < 0.02)
}

///|
test "infinite exercise boundary uses its limiting market derivatives" {
  let approximation = bs_american_call_with_times(
    120.0,
    100.0,
    @math.exp(0.01),
    1.0,
    0.04,
    1.0,
    1.0,
    1.0,
  )
  assert_eq(approximation.exercise_type, "American")
  let dividend_rho = -approximation.price.dividend_discount
  assert_true((dividend_rho + 64.8721).abs() < 0.01)
}

///|
test "zero beta radicand leaves spot derivatives finite" {
  let approximation = bs_american_call(120.0, 100.0, @math.exp(0.02), 1.0, 0.04)
  assert_eq(approximation.exercise_type, "American")
  assert_true(approximation.price.spot.is_finite())
  assert_true(approximation.price.spot2.is_finite())
}

///|
test "zero curve year fractions preserve zero market sensitivities" {
  let zero_dividend_time = bs_american_call_with_times(
    100.0,
    100.0,
    @math.exp(0.01),
    1.0,
    0.04,
    1.0,
    0.0,
    1.0,
  )
  assert_true(zero_dividend_time.price.dividend_discount.is_finite())
  let dividend_rho = -0.0 * zero_dividend_time.price.dividend_discount
  assert_true(dividend_rho.is_finite())
  assert_eq(dividend_rho, 0.0)

  let zero_volatility_time = bs_american_call_with_times(
    100.0,
    100.0,
    @math.exp(0.01),
    1.0,
    0.04,
    1.0,
    1.0,
    0.0,
  )
  assert_true(zero_volatility_time.price.variance.is_finite())
  let vega = zero_volatility_time.price.variance * 2.0 * (0.04 * 0.0).sqrt()
  assert_true(vega.is_finite())
  assert_eq(vega, 0.0)
}
