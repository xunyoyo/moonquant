///|
test "AnalyticHestonHullWhiteEngine refreshes parameters after model notification" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let model = analytic_heston_test_model()
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = @yield.FlatForward::with_rate(today, 0.05, day_counter)
    let term_structure : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    term_structure.link_to(Some(curve))
    let hull_white_model = @onefactormodels.HullWhite::new(
      term_structure,
      a=0.05,
      sigma=0.01,
    )
    let engine = AnalyticHestonHullWhiteEngine::new(
      model,
      hull_white_model,
      integration_order=64,
    )
    let option = @instruments.OneAssetOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    option.set_pricing_engine(engine)
    let initial_value = @valuation.Instrument::npv(option)

    let parameters = @models.CalibratedModel::params(hull_white_model)
    parameters[0] = 0.7
    parameters[1] = 0.15
    @models.CalibratedModel::set_params(hull_white_model, parameters)

    let updated_value = @valuation.Instrument::npv(option)
    assert_true((updated_value - initial_value).abs() > 1.0e-5)
  })
}
