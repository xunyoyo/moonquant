// Ported from QuantLib v1.44 test-suite/zabr.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2026 Aaditya Panikath

///|
test "zabr.cpp::testConsistency" {
  let tolerance = 1.0e-4
  let alpha = 0.08
  let beta = 0.70
  let nu = 0.20
  let rho = -0.30
  let tau = 5.0
  let forward = 0.03
  let sabr = @parametric.SabrSmileSection::with_exercise_time(tau, forward, [
    alpha, beta, nu, rho,
  ])
  let params = [alpha, beta, nu, rho, 1.0]
  let lognormal = @zabr.ZabrSmileSection::with_exercise_time(
    tau,
    forward,
    params,
    ZabrShortMaturityLognormal,
  )
  let normal = @zabr.ZabrSmileSection::with_exercise_time(
    tau,
    forward,
    params,
    ZabrShortMaturityNormal,
  )
  let local_vol = @zabr.ZabrSmileSection::with_exercise_time(
    tau,
    forward,
    params,
    ZabrLocalVolatility,
  )
  let full = @zabr.ZabrSmileSection::with_exercise_time(
    tau,
    forward,
    params,
    ZabrFullFd,
    fd_refinement=2,
  )
  let mut strike = 0.0001
  while strike <= 0.70 {
    let c0 = @volatility.SmileSection::option_price(sabr, strike)
    let z0 = lognormal.option_price(strike)
    let z1 = normal.option_price(strike)
    let z2 = local_vol.option_price(strike)
    let z3 = full.option_price(strike)
    @testkit.assert_golden(z0, c0, atol=tolerance, rtol=0.0)
    @testkit.assert_golden(z1, c0, atol=tolerance, rtol=0.0)
    @testkit.assert_golden(z2, c0, atol=tolerance, rtol=0.0)
    @testkit.assert_golden(z3, c0, atol=tolerance, rtol=0.0)
    strike += 0.0001
  }
}

///|
test "ZABR date constructor uses the floating Actual/365 Fixed exercise time" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2025, 1, 1)
    let expiry = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference))
    let params = [0.08, 0.70, 0.20, -0.30, 1.0]
    let dated = @zabr.ZabrSmileSection::with_exercise_date(
      expiry,
      0.03,
      params,
      ZabrShortMaturityLognormal,
    )
    let timed = @zabr.ZabrSmileSection::with_exercise_time(
      1.0,
      0.03,
      params,
      ZabrShortMaturityLognormal,
    )
    let smile : &@volatility.SmileSection = dated
    assert_eq(smile.exercise_time(), 1.0)
    assert_eq(smile.reference_date(), reference)
    assert_true(smile.volatility_type() is ShiftedLognormal)
    assert_eq(dated.min_strike(), 0.0)
    assert_eq(dated.max_strike(), @base.QL_MAX_REAL)
    assert_eq(dated.atm_level(), 0.03)
    assert_eq(dated.model().expiry_time(), 1.0)
    assert_eq(dated.model().forward(), 0.03)
    assert_eq(smile.option_price(0.03), timed.option_price(0.03))
    assert_eq(smile.option_price(0.0), 0.03)
    assert_eq(smile.volatility(0.0), dated.model().lognormal_volatility(1.0e-6))
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 2)))
    assert_eq(smile.exercise_time(), 364.0 / 365.0)
    assert_eq(dated.model().expiry_time(), 1.0)
  })
}

///|
test "ZABR normal and local volatility invert their own option prices" {
  let forward = 0.03
  let params = [0.08, 0.70, 0.20, -0.30, 1.0]
  let normal = @zabr.ZabrSmileSection::with_exercise_time(
    1.0,
    forward,
    params,
    ZabrShortMaturityNormal,
  )
  let local_vol = @zabr.ZabrSmileSection::with_exercise_time(
    1.0,
    forward,
    params,
    ZabrLocalVolatility,
    moneyness=[-1.0, 0.0, 0.75, 1.0, 1.25, 1.5],
    fd_refinement=1,
  )
  for section in [normal, local_vol] {
    let smile : &@volatility.SmileSection = section
    for
      (strike, option_type, formula_type) in [
        (0.028, @volatility.OptionType::Put, @valuation.OptionType::Put),
        (0.032, @volatility.OptionType::Call, @valuation.OptionType::Call),
      ] {
      let implied_vol = smile.volatility(strike)
      assert_true(implied_vol > 0.0)
      let expected = @formulas.black_formula(
        formula_type, strike, forward, implied_vol,
      )
      @testkit.assert_golden(
        smile.option_price(strike, option_type~),
        expected,
        atol=1.0e-7,
        rtol=0.0,
      )
    }
    assert_eq(smile.volatility(-0.001), 0.0)
  }
  assert_eq(local_vol.option_price(0.0), forward)
  let strike = 0.05
  let tail_price = local_vol.option_price(strike)
  assert_true(tail_price > 0.0)
  assert_true(tail_price < local_vol.option_price(1.5 * forward))
  assert_eq(
    local_vol.option_price(strike, option_type=Put, discount=0.9),
    (tail_price - (forward - strike)) * 0.9,
  )
}
