///|
test "piecewise spreads integrate forwards and clamp zero spreads after the last node" {
  let today = @time.Date::new(2025, 1, 1)
  let year = today.add_days(365)
  let base = relink_curve_handle()
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let last_spread = @quotes.SimpleQuote::new(Some(0.03))
  let spreads = [
    @quotes.make_quote_handle(0.01),
    @quotes.quote_handle(last_spread),
  ]
  let linear = @interpolations.InterpolationFactory::with_update_flag((
    times,
    values,
    update,
  ) => @interpolations.Linear::interpolate(times, values, update~))
  let forward = InterpolatedPiecewiseForwardSpreadedTermStructure::new(
    base,
    spreads,
    [today, year],
    linear,
  )
  let zero = PiecewiseZeroSpreadedTermStructure::new(base, spreads, [
    today, year,
  ])
  base.link_to(Some(FlatForward::with_rate(today, 0.04, counter)))
  assert_true(forward.max_date_checked() == year)
  assert_true(zero.max_date_checked() == year)
  let forward : &YieldTermStructure = forward
  let zero : &YieldTermStructure = zero
  assert_true(
    (forward.discount_time(0.5) - @math.exp(-0.025 - 0.0025)).abs() < 1.0e-12,
  )
  assert_true((zero.discount_time(0.5) - @math.exp(-0.03)).abs() < 1.0e-12)
  assert_true(
    (forward.discount_time(2.0, extrapolate=true) - @math.exp(-0.13)).abs() <
    1.0e-12,
  )
  assert_true(
    (zero.discount_time(2.0, extrapolate=true) - @math.exp(-0.14)).abs() <
    1.0e-12,
  )
  @curvebase.TermStructure::enable_extrapolation(forward)
  assert_true((forward.discount_time(2.0) - @math.exp(-0.13)).abs() < 1.0e-12)
  last_spread.set_value(0.05)
  assert_false(@curvebase.TermStructure::allows_extrapolation(forward))
  assert_true((forward.discount_time(1.0) - @math.exp(-0.07)).abs() < 1.0e-12)
  assert_true((zero.discount_time(1.0) - @math.exp(-0.09)).abs() < 1.0e-12)
}
