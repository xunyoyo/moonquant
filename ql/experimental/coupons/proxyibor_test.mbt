///|
test "ProxyIbor uses the underlying fixing and observes the underlying index" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(
      evaluation_date=Some(today),
      enforces_todays_historic_fixings=false,
    )
    let tenor = @time.Period::new(3, @time.Months)
    let currency : @currency.Currency = Default::default()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let underlying = @indexes.IborIndex::new(
      "ProxyIbor test underlying",
      tenor,
      0,
      currency,
      calendar,
      @time.Following,
      false,
      day_counter,
    )
    defer @curvebase.Index::clear_fixings(underlying)
    @curvebase.Index::add_fixing(underlying, today, 0.125)
    let gearing = @quotes.SimpleQuote::new(Some(3.0))
    let spread = @observe.Handle::new(fn(quote : &@quotes.Quote) {
      @observe.Observable::node(quote)
    })
    spread.link_to(Some(@quotes.SimpleQuote::new(Some(0.5))))
    let proxy = @coupons.ProxyIbor::new(
      "ProxyIbor test proxy",
      tenor,
      2,
      currency,
      calendar,
      @time.ModifiedFollowing,
      true,
      day_counter,
      @quotes.quote_handle(gearing),
      underlying,
      spread,
    )
    defer @curvebase.Index::clear_fixings(proxy)
    let index : &@curvebase.Index = proxy
    @curvebase.Index::add_fixing(index, today, 0.0625)
    assert_eq(@curvebase.Index::fixing(index, today), 0.0625)
    assert_eq(proxy.fixing(today), 0.0625)
    assert_eq(proxy.forecast_fixing(today), 0.875)
    assert_eq(proxy.fixing(today, forecast_todays_fixing=true), 0.875)
    assert_eq(
      @curvebase.Index::fixing(index, today, forecast_todays_fixing=true),
      0.875,
    )

    let node = @observe.Observable::node(proxy)
    let revision = node.verify()
    gearing.set_value(4.0)
    spread.link_to(Some(@quotes.SimpleQuote::new(Some(0.25))))
    assert_eq(node.verify(), revision)
    assert_eq(
      @curvebase.Index::fixing(index, today, forecast_todays_fixing=true),
      0.75,
    )

    @curvebase.Index::add_fixing(underlying, today, 0.25, force_overwrite=true)
    assert_true(node.verify() > revision)
    assert_eq(
      @indexes.InterestRateIndex::fixing(
        proxy,
        today,
        forecast_todays_fixing=true,
      ),
      1.25,
    )
  })
}
