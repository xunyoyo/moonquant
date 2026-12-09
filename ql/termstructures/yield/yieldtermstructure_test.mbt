///|
struct YieldTermStructureRegressionCurve {
  yield_base : YieldTermStructureBase
}

///|
pub impl @observe.Observable for YieldTermStructureRegressionCurve with fn node(
  self,
) {
  self.yield_base.term_structure().node
}

///|
pub impl @curvebase.TermStructure for YieldTermStructureRegressionCurve with fn base(
  self,
) {
  self.yield_base.term_structure()
}

///|
pub impl @curvebase.TermStructure for YieldTermStructureRegressionCurve with fn max_date(
  _,
) {
  @time.Date::max_date()
}

///|
pub impl YieldTermStructure for YieldTermStructureRegressionCurve with fn yield_base(
  self,
) {
  self.yield_base
}

///|
pub impl YieldTermStructure for YieldTermStructureRegressionCurve with fn discount_impl(
  _,
  _,
) {
  1.0
}

///|
fn yield_regression_curve(
  yield_base : YieldTermStructureBase,
) -> YieldTermStructureRegressionCurve {
  { yield_base, }
}

///|
fn actual_365_fixed() -> @time.DayCounter {
  @daycounters.Actual365Fixed::new().to_day_counter()
}

///|
test "yield term structures recover all interpolated curve types" {
  let reference_date = @time.Date::new(2025, 1, 2)
  let pillar_date = reference_date.add_days(365)
  let jump_date = reference_date.add_days(180)
  let day_counter = actual_365_fixed()

  let discount_quote = @quotes.SimpleQuote::new(Some(0.99))
  let discount_curve = @yield.InterpolatedDiscountCurve::new(
    [reference_date, pillar_date],
    [1.0, 0.97],
    day_counter,
    jumps=[@quotes.quote_handle(discount_quote)],
    jump_dates=[jump_date],
  )
  let discount_structure : &@curvebase.TermStructure = discount_curve
  guard as_yield_term_structure(discount_structure) is Some(discount) else {
    fail("discount curve was not recovered")
  }
  discount_quote.set_value(0.98)
  assert_true(
    (YieldTermStructure::discount(discount, pillar_date) - 0.97 * 0.98).abs() <
    1.0e-12,
  )

  let zero_quote = @quotes.SimpleQuote::new(Some(0.99))
  let zero_curve = @yield.InterpolatedZeroCurve::new(
    [reference_date, pillar_date],
    [0.03, 0.03],
    day_counter,
    jumps=[@quotes.quote_handle(zero_quote)],
    jump_dates=[jump_date],
  )
  let zero_structure : &@curvebase.TermStructure = zero_curve
  guard as_yield_term_structure(zero_structure) is Some(zero) else {
    fail("zero curve was not recovered")
  }
  zero_quote.set_value(0.97)
  assert_true(
    (YieldTermStructure::discount(zero, pillar_date) - @math.exp(-0.03) * 0.97).abs() <
    1.0e-12,
  )

  let forward_quote = @quotes.SimpleQuote::new(Some(0.99))
  let forward_curve = @yield.InterpolatedForwardCurve::new(
    [reference_date, pillar_date],
    [0.04, 0.04],
    day_counter,
    jumps=[@quotes.quote_handle(forward_quote)],
    jump_dates=[jump_date],
  )
  let forward_structure : &@curvebase.TermStructure = forward_curve
  guard as_yield_term_structure(forward_structure) is Some(forward) else {
    fail("forward curve was not recovered")
  }
  forward_quote.set_value(0.96)
  assert_true(
    (YieldTermStructure::discount(forward, pillar_date) -
    @math.exp(-0.04) * 0.96).abs() <
    1.0e-12,
  )

  let simple_zero_quote = @quotes.SimpleQuote::new(Some(0.99))
  let simple_zero_curve = @yield.InterpolatedSimpleZeroCurve::new(
    [reference_date, pillar_date],
    [0.05, 0.05],
    day_counter,
    jumps=[@quotes.quote_handle(simple_zero_quote)],
    jump_dates=[jump_date],
  )
  let simple_zero_structure : &@curvebase.TermStructure = simple_zero_curve
  guard as_yield_term_structure(simple_zero_structure) is Some(simple_zero) else {
    fail("simple zero curve was not recovered")
  }
  simple_zero_quote.set_value(0.95)
  assert_true(
    (YieldTermStructure::discount(simple_zero, pillar_date) - 1.0 / 1.05 * 0.95).abs() <
    1.0e-12,
  )
}

///|
test "yield term structure recovery clears its slot after misses" {
  let reference_date = @time.Date::new(2025, 1, 2)
  let unrelated = yield_regression_curve(
    YieldTermStructureBase::with_reference_date(
      reference_date,
      day_counter=actual_365_fixed(),
    ),
  )
  let unrelated_structure : &@curvebase.TermStructure = unrelated
  assert_true(as_yield_term_structure(unrelated_structure) is None)

  let curve = @yield.InterpolatedDiscountCurve::new(
    [reference_date, reference_date.add_days(365)],
    [1.0, 0.97],
    actual_365_fixed(),
  )
  let structure : &@curvebase.TermStructure = curve
  guard as_yield_term_structure(structure) is Some(recovered) else {
    fail("discount curve was not recovered after a miss")
  }
  assert_true(
    (YieldTermStructure::discount(recovered, reference_date.add_days(365)) -
    0.97).abs() <
    1.0e-12,
  )
}

///|
fn null_calendar() -> @time.Calendar {
  let implementation : &@time.CalendarImpl = @time.NullCalendar::new()
  @time.Calendar::new(implementation=Some(implementation))
}

///|
test "moving yield curve refreshes jump times on the next discount lookup" {
  @observe.with_saved_settings(fn() raise {
    let first_evaluation_date = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(first_evaluation_date))
    let jump_date = @time.Date::new(2025, 1, 6)
    let quote = @quotes.SimpleQuote::new(Some(0.98))
    let jump = @quotes.quote_handle(quote)
    let base = YieldTermStructureBase::with_settlement_days(
      0,
      null_calendar(),
      day_counter=actual_365_fixed(),
      jumps=[jump],
      jump_dates=[jump_date],
    )
    let curve = yield_regression_curve(base)
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 3)))
    let jump_times = YieldTermStructure::jump_times(curve)
    assert_eq(jump_times[0], 3.0 / 365.0)
    assert_eq(
      YieldTermStructure::discount(curve, @time.Date::new(2025, 1, 7)),
      0.98,
    )
    quote.set_value(0.97)
    assert_eq(
      YieldTermStructure::discount(curve, @time.Date::new(2025, 1, 7)),
      0.97,
    )
  })
}

///|
test "jump inspectors return copies of the curve state" {
  let reference_date = @time.Date::new(2025, 1, 2)
  let jump_date = @time.Date::new(2025, 1, 6)
  let base = YieldTermStructureBase::with_reference_date(
    reference_date,
    day_counter=actual_365_fixed(),
    jumps=[@quotes.make_quote_handle(0.98)],
    jump_dates=[jump_date],
  )
  let curve = yield_regression_curve(base)
  let jump_times = YieldTermStructure::jump_times(curve)
  jump_times[0] = 0.0
  let jump_dates = YieldTermStructure::jump_dates(curve)
  jump_dates[0] = @time.Date::new(2025, 1, 9)
  assert_eq(
    YieldTermStructure::discount(curve, @time.Date::new(2025, 1, 7)),
    0.98,
  )
}

///|
test "yield structure constructors copy jump input arrays" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2025, 1, 2)
    let jump_date = @time.Date::new(2025, 1, 6)
    let jumps = [@quotes.make_quote_handle(0.98)]
    let jump_dates = [jump_date]
    let base = YieldTermStructureBase::with_reference_date(
      reference_date,
      day_counter=actual_365_fixed(),
      jumps~,
      jump_dates~,
    )
    let curve = yield_regression_curve(base)
    jumps.push(@quotes.make_quote_handle(0.95))
    jump_dates.push(@time.Date::new(2025, 1, 8))
    assert_eq(
      YieldTermStructure::discount(curve, @time.Date::new(2025, 1, 7)),
      0.98,
    )

    @observe.Settings::set(evaluation_date=Some(reference_date))
    let moving_jumps = [@quotes.make_quote_handle(0.98)]
    let moving_jump_dates = [jump_date]
    let moving_base = YieldTermStructureBase::with_settlement_days(
      0,
      null_calendar(),
      day_counter=actual_365_fixed(),
      jumps=moving_jumps,
      jump_dates=moving_jump_dates,
    )
    let moving_curve = yield_regression_curve(moving_base)
    moving_jumps.push(@quotes.make_quote_handle(0.95))
    moving_jump_dates.push(@time.Date::new(2025, 1, 8))
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 3)))
    assert_eq(
      YieldTermStructure::discount(moving_curve, @time.Date::new(2025, 1, 7)),
      0.98,
    )
  })
}

///|
test "zero and forward rate methods default to annual frequency" {
  let reference_date = @time.Date::new(2025, 1, 2)
  let curve = yield_regression_curve(
    YieldTermStructureBase::with_reference_date(
      reference_date,
      day_counter=actual_365_fixed(),
    ),
  )
  let zero = YieldTermStructure::zero_rate(curve, 1.0, @curvebase.Compounded)
  let forward = YieldTermStructure::forward_rate_times(
    curve,
    0.0,
    1.0,
    @curvebase.Compounded,
  )
  let zero_date = YieldTermStructure::zero_rate_date(
    curve,
    @time.Date::new(2026, 1, 2),
    actual_365_fixed(),
    @curvebase.Compounded,
  )
  let forward_dates = YieldTermStructure::forward_rate_dates(
    curve,
    reference_date,
    @time.Date::new(2026, 1, 2),
    actual_365_fixed(),
    @curvebase.Compounded,
  )
  let forward_period = YieldTermStructure::forward_rate_period(
    curve,
    reference_date,
    @time.Period::new(1, @time.Years),
    actual_365_fixed(),
    @curvebase.Compounded,
  )
  assert_eq(zero.frequency(), @time.Annual)
  assert_eq(forward.frequency(), @time.Annual)
  assert_eq(zero_date.frequency(), @time.Annual)
  assert_eq(forward_dates.frequency(), @time.Annual)
  assert_eq(forward_period.frequency(), @time.Annual)
}
