///|
test "COSHestonEngine refreshes parameters after model notification" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let model = analytic_heston_test_model()
    let engine = COSHestonEngine::new(model, l=16.0, n=128)
    let option = @instruments.OneAssetOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    option.set_pricing_engine(engine)
    let initial_value = @valuation.Instrument::npv(option)

    let parameters = @models.CalibratedModel::params(model)
    parameters[0] = 0.09
    parameters[2] = 0.55
    parameters[3] = -0.35
    @models.CalibratedModel::set_params(model, parameters)

    let updated_value = @valuation.Instrument::npv(option)
    assert_true((updated_value - initial_value).abs() > 1.0e-4)
  })
}
