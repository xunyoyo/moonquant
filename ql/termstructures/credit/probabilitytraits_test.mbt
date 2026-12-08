///|
test "survival bootstrap uses the last node for its warm lower bound" {
  let start = @time.Date::new(2025, 1, 2)
  let first = @time.Date::new(2026, 1, 2)
  let last = @time.Date::new(2027, 1, 2)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = SurvivalProbabilityCurve::new(
    [start, first, last],
    [1.0, 0.92, 0.8],
    day_counter,
    jumps=[@quotes.make_quote_handle(0.5)],
    jump_dates=[first],
  )
  assert_eq(SurvivalProbability::initial_date(curve), start)
  assert_eq(SurvivalProbability::initial_value(curve), 1.0)
  assert_eq(SurvivalProbability::max_iterations(), 50)
  assert_eq(SurvivalProbability::guess(1, curve, true, 3), 0.92)
  assert_eq(SurvivalProbability::guess(2, curve, true, 3), 0.8)
  assert_eq(SurvivalProbability::guess(1, curve, false, 3), 1.0 / 1.0025)
  assert_eq(SurvivalProbability::guess(2, curve, false, 3), 0.4)
  assert_eq(SurvivalProbability::min_value_after(1, curve, true, 3), 0.4)
  @testkit.assert_close_fraction(
    SurvivalProbability::min_value_after(2, curve, false, 3),
    0.33844908587772693,
    1.0e-14,
  )
  assert_eq(SurvivalProbability::max_value_after(2, curve, true, 3), 0.92)
  assert_eq(SurvivalProbability::max_value_after(2, curve, false, 3), 0.92)
}

///|
test "hazard and density bootstrap bound guesses using every stored node" {
  let start = @time.Date::new(2025, 1, 2)
  let dates = [start, @time.Date::new(2026, 1, 2), @time.Date::new(2027, 1, 2)]
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let hazard = HazardRateCurve::new(dates, [0.08, 0.02, 0.05], day_counter)
  let density = DefaultDensityCurve::new(dates, [0.01, 0.06, 0.03], day_counter)
  assert_eq(HazardRate::initial_date(hazard), start)
  assert_eq(DefaultDensity::initial_date(density), start)
  assert_eq(HazardRate::initial_value(hazard), 0.01)
  assert_eq(DefaultDensity::initial_value(density), 0.01)
  assert_eq(HazardRate::max_iterations(), 30)
  assert_eq(DefaultDensity::max_iterations(), 30)
  assert_eq(HazardRate::guess(1, hazard, true, 2), 0.02)
  assert_eq(DefaultDensity::guess(1, density, true, 2), 0.06)
  assert_eq(HazardRate::guess(1, hazard, false, 2), 0.01)
  assert_eq(DefaultDensity::guess(1, density, false, 2), 0.01)
  assert_eq(HazardRate::guess(2, hazard, false, 2), 0.05)
  assert_eq(DefaultDensity::guess(2, density, false, 2), 0.03)
  assert_eq(HazardRate::min_value_after(2, hazard, true, 2), 0.01)
  assert_eq(DefaultDensity::min_value_after(2, density, true, 2), 0.005)
  assert_eq(HazardRate::max_value_after(2, hazard, true, 2), 0.16)
  assert_eq(DefaultDensity::max_value_after(2, density, true, 2), 0.12)
  assert_eq(HazardRate::min_value_after(2, hazard, false, 2), @base.QL_EPSILON)
  assert_eq(
    DefaultDensity::min_value_after(2, density, false, 2),
    @base.QL_EPSILON,
  )
  assert_eq(HazardRate::max_value_after(2, hazard, false, 2), 1.0)
  assert_eq(DefaultDensity::max_value_after(2, density, false, 2), 1.0)
}

///|
test "probability bootstrap updates the reference node only for the first hazard or density pillar" {
  let survival = [1.0, 0.95, 0.9]
  SurvivalProbability::update_guess(survival, 0.97, 1)
  assert_eq(survival, [1.0, 0.97, 0.9])
  let hazard = [0.01, 0.01, 0.01]
  HazardRate::update_guess(hazard, 0.02, 1)
  assert_eq(hazard, [0.02, 0.02, 0.01])
  HazardRate::update_guess(hazard, 0.04, 2)
  assert_eq(hazard, [0.02, 0.02, 0.04])
  let density = [0.01, 0.01, 0.01]
  DefaultDensity::update_guess(density, 0.03, 1)
  assert_eq(density, [0.03, 0.03, 0.01])
  DefaultDensity::update_guess(density, 0.05, 2)
  assert_eq(density, [0.03, 0.03, 0.05])
}

///|
test "survival bootstrap propagates the curve query error" {
  let start = @time.Date::new(2025, 1, 2)
  let first = @time.Date::new(2026, 1, 2)
  let last = @time.Date::new(2027, 1, 2)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = SurvivalProbabilityCurve::new(
    [start, first, last],
    [1.0, 0.92, 0.8],
    day_counter,
    jumps=[@quotes.make_quote_handle(1.5)],
    jump_dates=[first],
  )
  assert_eq(SurvivalProbability::guess(2, curve, true, 0), 0.8)
  let result = Ok(SurvivalProbability::guess(2, curve, false, 0)) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Requirement(_)))
}
