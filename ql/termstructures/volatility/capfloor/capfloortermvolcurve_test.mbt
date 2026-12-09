///|
test "CapFloorTermVolCurve interpolates quotes and updates after quote changes" {
  let reference_date = @time.Date::new(2024, 1, 2)
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let first_quote = @quotes.SimpleQuote::new(Some(0.20))
  let second_quote = @quotes.SimpleQuote::new(Some(0.30))
  let curve = CapFloorTermVolCurve::with_reference_date_handles(
    reference_date,
    calendar,
    @time.Following,
    [@time.Period::new(1, @time.Months), @time.Period::new(2, @time.Months)],
    [@quotes.quote_handle(first_quote), @quotes.quote_handle(second_quote)],
  )
  let dates = curve.option_dates()
  let times = curve.option_times()
  assert_eq(dates.length(), 2)
  assert_eq(times.length(), 2)
  assert_eq(@curvebase.TermStructure::max_date(curve), dates[1])
  assert_eq(curve.option_tenors().length(), 2)
  assert_eq(
    @volatility.VolatilityTermStructure::min_strike(curve),
    @base.QL_MIN_REAL,
  )
  assert_eq(
    @volatility.VolatilityTermStructure::max_strike(curve),
    @base.QL_MAX_REAL,
  )
  assert_eq(
    CapFloorTermVolatilityStructure::volatility_time(curve, times[0], 0.05),
    0.20,
  )
  first_quote.set_value(0.25)
  assert_eq(
    CapFloorTermVolatilityStructure::volatility_time(curve, times[0], 0.05),
    0.25,
  )
  let fixed_curve = CapFloorTermVolCurve::with_reference_date_volatilities(
    reference_date,
    calendar,
    @time.Following,
    [@time.Period::new(1, @time.Months), @time.Period::new(2, @time.Months)],
    [0.12, 0.22],
  )
  let fixed_times = fixed_curve.option_times()
  assert_eq(
    CapFloorTermVolatilityStructure::volatility_time(
      fixed_curve,
      fixed_times[1],
      0.05,
    ),
    0.22,
  )
}

///|
test "CapFloorTermVolCurve moves its option dates with the reference date" {
  @observe.with_saved_settings(fn() raise {
    let first_reference_date = @time.Date::new(2024, 1, 2)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    @observe.Settings::set(evaluation_date=Some(first_reference_date))
    let curve = CapFloorTermVolCurve::with_settlement_days_volatilities(
      0,
      calendar,
      @time.Following,
      [@time.Period::new(1, @time.Months), @time.Period::new(2, @time.Months)],
      [0.1, 0.2],
    )
    let second_reference_date = first_reference_date.add_days(10)
    @observe.Settings::set(evaluation_date=Some(second_reference_date))
    let dates = curve.option_dates()
    assert_eq(
      @curvebase.TermStructure::reference_date(curve),
      second_reference_date,
    )
    assert_eq(@curvebase.TermStructure::max_date(curve), dates[1])
  })
}
