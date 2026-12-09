// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdhestonvanillaengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer

///|
/// A changed spot quote invalidates the precomputed strike cache.
test "FdHestonVanillaEngine clears cached prices after model updates" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let risk_free_curve = @yield.FlatForward::with_rate(
      today, 0.05, day_counter,
    )
    let dividend_curve = @yield.FlatForward::with_rate(today, 0.02, day_counter)
    let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    risk_free.link_to(Some(risk_free_curve))
    dividend.link_to(Some(dividend_curve))
    let spot_quote = @quotes.SimpleQuote::new(Some(100.0))
    let spot : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(quote => {
      @observe.Observable::node(quote)
    })
    spot.link_to(Some(spot_quote))
    let process = @heston.HestonProcess::new(
      risk_free, dividend, spot, 0.04, 1.5, 0.04, 0.3, -0.7,
    )
    let model = @equity.HestonModel::new(process)
    let engine = FdHestonVanillaEngine::new(
      model,
      t_grid=32,
      x_grid=32,
      v_grid=16,
    )
    engine.enableMultipleStrikesCaching([90.0, 100.0, 110.0])
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(365))
    let option = @instruments.OneAssetOption::new(payoff, exercise)
    option.set_pricing_engine(engine)
    let cached_value = @valuation.Instrument::npv(option)
    spot_quote.set_value(120.0)
    let updated_value = @valuation.Instrument::npv(option)
    assert_true((updated_value - cached_value).abs() > 1.0e-4)
  })
}
