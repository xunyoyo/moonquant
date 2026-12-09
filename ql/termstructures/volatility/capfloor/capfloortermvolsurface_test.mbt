///|
test "CapFloorTermVolSurface interpolates a strike-time grid and refreshes quotes" {
  let reference_date = @time.Date::new(2024, 1, 2)
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let q00 = @quotes.SimpleQuote::new(Some(0.10))
  let q01 = @quotes.SimpleQuote::new(Some(0.20))
  let q10 = @quotes.SimpleQuote::new(Some(0.30))
  let q11 = @quotes.SimpleQuote::new(Some(0.40))
  let surface = CapFloorTermVolSurface::with_reference_date_handles(
    reference_date,
    calendar,
    @time.Following,
    [@time.Period::new(1, @time.Months), @time.Period::new(2, @time.Months)],
    [0.01, 0.05],
    [
      [@quotes.quote_handle(q00), @quotes.quote_handle(q01)],
      [@quotes.quote_handle(q10), @quotes.quote_handle(q11)],
    ],
  )
  let dates = surface.option_dates()
  let times = surface.option_times()
  assert_eq(dates.length(), 2)
  assert_eq(times.length(), 2)
  assert_eq(@curvebase.TermStructure::max_date(surface), dates[1])
  assert_eq(surface.option_tenors().length(), 2)
  assert_eq(surface.strikes(), [0.01, 0.05])
  assert_eq(@volatility.VolatilityTermStructure::min_strike(surface), 0.01)
  assert_eq(@volatility.VolatilityTermStructure::max_strike(surface), 0.05)
  assert_eq(
    CapFloorTermVolatilityStructure::volatility_time(surface, times[0], 0.01),
    0.10,
  )
  q00.set_value(0.15)
  assert_eq(
    CapFloorTermVolatilityStructure::volatility_time(surface, times[0], 0.01),
    0.15,
  )
  let fixed_surface = CapFloorTermVolSurface::with_reference_date_volatilities(
    reference_date,
    calendar,
    @time.Following,
    [@time.Period::new(1, @time.Months), @time.Period::new(2, @time.Months)],
    [0.01, 0.05],
    @linear_algebra.Matrix::from_rows([[0.11, 0.21], [0.31, 0.41]]),
  )
  let fixed_times = fixed_surface.option_times()
  assert_true(
    (CapFloorTermVolatilityStructure::volatility_time(
      fixed_surface,
      fixed_times[1],
      0.05,
    ) -
    0.41).abs() <
    1.0e-14,
  )
}
