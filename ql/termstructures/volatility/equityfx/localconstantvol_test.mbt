///|
test "LocalConstantVol reads and observes a quote" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let quote = @quotes.SimpleQuote::new(Some(0.2))
    let handle = @quotes.quote_handle(quote)
    let surface = @equityfx.LocalConstantVol::with_settlement_days_quote(
      0, calendar, handle, day_counter,
    )
    let local_vol : &@equityfx.LocalVolTermStructure = surface

    assert_eq(local_vol.local_vol_time(1.0, 100.0), 0.2)
    quote.set_value(0.35)
    assert_eq(local_vol.local_vol_time(1.0, 100.0), 0.35)
  })
}

///|
test "LocalConstantVol fixed-date constructors use the default calendar" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let from_value = @equityfx.LocalConstantVol::new(
    reference_date, 0.20, day_counter,
  )
  let from_quote = @equityfx.LocalConstantVol::with_reference_date_quote(
    reference_date,
    @quotes.make_quote_handle(0.20),
    day_counter,
  )
  assert_true(@curvebase.TermStructure::calendar(from_value).empty())
  assert_true(@curvebase.TermStructure::calendar(from_quote).empty())
}
