///|
test "ConstantCapFloorTermVolatility supports fixed data and quote updates" {
  let reference_date = @time.Date::new(2024, 1, 2)
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let fixed = ConstantCapFloorTermVolatility::with_reference_date(
    reference_date,
    calendar,
    @time.Following,
    0.20,
  )
  assert_eq(
    CapFloorTermVolatilityStructure::volatility_time(fixed, 1.0, 0.05),
    0.20,
  )
  assert_eq(
    @volatility.VolatilityTermStructure::min_strike(fixed),
    @base.QL_MIN_REAL,
  )
  assert_eq(
    @volatility.VolatilityTermStructure::max_strike(fixed),
    @base.QL_MAX_REAL,
  )
  assert_eq(@curvebase.TermStructure::max_date(fixed), @time.Date::max_date())

  let quote = @quotes.SimpleQuote::new(Some(0.30))
  let observed = ConstantCapFloorTermVolatility::with_reference_date_quote(
    reference_date,
    calendar,
    @time.Following,
    @quotes.quote_handle(quote),
  )
  assert_eq(
    CapFloorTermVolatilityStructure::volatility_time(observed, 1.0, 0.05),
    0.30,
  )
  quote.set_value(0.35)
  assert_eq(
    CapFloorTermVolatilityStructure::volatility_time(observed, 1.0, 0.05),
    0.35,
  )
}
