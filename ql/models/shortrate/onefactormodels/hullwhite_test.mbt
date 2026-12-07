// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/hullwhite.cpp.

///|
test "HullWhite r0 follows quote updates and relinked curves" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let first_quote = @quotes.SimpleQuote::new(Some(0.03))
    let quote : &@quotes.Quote = first_quote
    let first_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      @quotes.quote_handle(quote),
      day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let second_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today,
      0.05,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let term_structure : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    term_structure.link_to(Some(first_curve))
    let model = @onefactormodels.HullWhite::new(term_structure)
    assert_true((model.r0() - 0.03).abs() < 1.0e-12)

    first_quote.set_value(0.05)
    assert_true((model.r0() - 0.05).abs() < 1.0e-12)

    @models.CalibratedModel::update(model)
    @models.CalibratedModel::generate_arguments(model)
    assert_true((model.r0() - 0.05).abs() < 1.0e-12)

    first_quote.set_value(0.03)
    assert_true((model.r0() - 0.03).abs() < 1.0e-12)
    term_structure.link_to(Some(second_curve))
    assert_true((model.r0() - 0.05).abs() < 1.0e-12)

    let parameters = @models.CalibratedModel::params(model)
    @models.CalibratedModel::set_params(model, parameters)
    assert_true((model.r0() - 0.05).abs() < 1.0e-12)
  })
}
