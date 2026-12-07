///|
test "implied discounts refresh the fixed and moving anchors" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let base = relink_curve_handle()
    let quote = @quotes.SimpleQuote::new(Some(0.04))
    base.link_to(
      Some(
        FlatForward::new(
          today,
          @quotes.quote_handle(quote),
          day_counter=counter,
          compounding=@curvebase.Simple,
        ),
      ),
    )
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let fixed : &YieldTermStructure = ImpliedTermStructure::new(
      base,
      today.add_days(365),
    )
    let moving : &YieldTermStructure = ImpliedTermStructure::with_settlement_days(
      base, 365, calendar,
    )
    assert_true((fixed.discount_time(1.0) - 1.04 / 1.08).abs() < 1.0e-12)
    assert_true((moving.discount_time(1.0) - 1.04 / 1.08).abs() < 1.0e-12)
    quote.set_value(0.08)
    @observe.Settings::set(evaluation_date=Some(today.add_days(365)))
    assert_true((fixed.discount_time(1.0) - 1.08 / 1.16).abs() < 1.0e-12)
    assert_true((moving.discount_time(1.0) - 1.16 / 1.24).abs() < 1.0e-12)
    YieldTermStructure::update(fixed)
    assert_true((fixed.discount_time(1.0) - 1.08 / 1.16).abs() < 1.0e-12)
  })
}
