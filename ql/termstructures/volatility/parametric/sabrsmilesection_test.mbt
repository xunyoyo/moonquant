///|
test "SABR smile prices both volatility types at the shifted strike floor" {
  let forward = -0.01
  let shift = 0.025
  let expiry = 2.0
  for volatility_type in [@volatility.ShiftedLognormal, @volatility.Normal] {
    let section = @parametric.SabrSmileSection::with_exercise_time(
      expiry,
      forward,
      [0.04, 0.5, 0.3, -0.1],
      shift~,
      volatility_type~,
    )
    assert_eq(section.alpha(), 0.04)
    assert_eq(section.beta(), 0.5)
    assert_eq(section.nu(), 0.3)
    assert_eq(section.rho(), -0.1)
    let smile : &@volatility.SmileSection = section
    assert_eq(smile.atm_level(), forward)
    assert_eq(smile.min_strike(), -shift)
    assert_eq(smile.max_strike(), @base.QL_MAX_REAL)
    let floor = 0.00001 - shift
    let expected = @parametric.shifted_sabr_volatility(
      floor,
      forward,
      expiry,
      0.04,
      0.5,
      0.3,
      -0.1,
      shift,
      volatility_type~,
    )
    assert_eq(smile.volatility(-shift), expected)
    assert_eq(smile.variance(floor), expected * expected * expiry)
    assert_true(smile.volatility(forward) != expected)
  }
}

///|
test "SABR smile derives expiry from fixed and floating reference dates" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2025, 1, 1)
    let expiry = @time.Date::new(2026, 1, 1)
    let parameters = [0.04, 0.5, 0.3, -0.1]
    @observe.Settings::set(evaluation_date=Some(reference))
    let fixed : &@volatility.SmileSection = @parametric.SabrSmileSection::with_exercise_date(
      expiry,
      0.03,
      parameters,
      reference_date=reference,
    )
    let floating : &@volatility.SmileSection = @parametric.SabrSmileSection::with_exercise_date(
      expiry, 0.03, parameters,
    )
    assert_eq(fixed.exercise_time(), 1.0)
    assert_eq(floating.volatility(0.03), fixed.volatility(0.03))
    @observe.Settings::set(evaluation_date=Some(reference.add_days(73)))
    assert_eq(fixed.exercise_time(), 1.0)
    let expected = @parametric.sabr_volatility(
      0.03, 0.03, 0.8, 0.04, 0.5, 0.3, -0.1,
    )
    assert_eq(floating.variance(0.03), expected * expected * 0.8)
  })
}

///|
test "SABR smile reports invalid parameter length and shifted forward" {
  let short = Ok(
    @parametric.SabrSmileSection::with_exercise_time(1.0, 0.03, [0.04]),
  ) catch {
    error => Err(error)
  }
  assert_true(
    short
    is Err(
      @base.Requirement(
        "SABR parameter vector must contain alpha, beta, nu, and rho",
      ),
    ),
  )
  let bad_forward = Ok(
    @parametric.SabrSmileSection::with_exercise_time(
      1.0,
      -0.025,
      [0.04, 0.5, 0.3, -0.1],
      shift=0.025,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(bad_forward is Err(@base.Requirement(_)))
}
