///|
test "BlackConstantVol observes quote changes and relinks on a moving curve" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let quote = @quotes.SimpleQuote::new(Some(0.25))
    let handle = @quotes.quote_handle(quote)
    let curve = @equityfx.BlackConstantVol::with_settlement_days_quote(
      2, calendar, handle, day_counter,
    )
    let structure : &@equityfx.BlackVolatilityTermStructure = curve
    let node = @observe.Observable::node(curve)
    let initial_revision = node.verify()

    assert_eq(
      @curvebase.TermStructure::reference_date(curve),
      today.add_days(2),
    )
    assert_eq(
      @equityfx.BlackVolTermStructure::black_vol_time(structure, 1.0, -100.0),
      0.25,
    )

    quote.set_value(0.5)
    assert_true(node.verify() > initial_revision)
    assert_eq(
      @equityfx.BlackVolTermStructure::black_variance_time(
        structure, 2.0, 100.0,
      ),
      0.5,
    )

    let quote_revision = node.verify()
    handle.link_to(Some(@quotes.SimpleQuote::new(Some(0.125))))
    assert_true(node.verify() > quote_revision)
    assert_eq(
      @equityfx.BlackVolTermStructure::black_vol_time(structure, 0.0, 100.0),
      0.125,
    )

    @observe.Settings::set(evaluation_date=Some(today.add_days(1)))
    assert_eq(
      @curvebase.TermStructure::reference_date(curve),
      today.add_days(3),
    )
  })
}
