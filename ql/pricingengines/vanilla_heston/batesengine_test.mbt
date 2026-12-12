///|
test "Bates engine shares calibrated Heston state and recalculates" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let heston_model = analytic_heston_test_model()
    let heston_process = heston_model.process()
    let bates_process = @heston.BatesProcess::new(
      heston_process.risk_free_rate(),
      heston_process.dividend_yield(),
      heston_process.s0(),
      heston_process.v0(),
      heston_process.kappa(),
      heston_process.theta(),
      heston_process.sigma(),
      heston_process.rho(),
      0.2,
      -0.1,
      0.25,
    )
    let model = @equity.BatesModel::new(bates_process)
    let heston_view = model.heston_model()
    let engine = BatesEngine::new(model, integration_order=48)
    let zero = @complex.Complex::new(0.0)
    assert_eq(engine.number_of_evaluations(), 0)
    assert_true((engine.chf(zero, 1.0).real() - 1.0).abs() < 1.0e-12)
    assert_true(engine.ln_chf(zero, 1.0).abs() < 1.0e-12)
    assert_true(engine.operator(100.0) > 0.0)
    assert_true(
      BatesEngine::optimal_control_variate(1.0, 0.04, 1.5, 0.04, 0.3, -0.7) ==
      AnalyticHestonEngine::optimal_control_variate(
        1.0, 0.04, 1.5, 0.04, 0.3, -0.7,
      ),
    )
    let option = @instruments.OneAssetOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    option.set_pricing_engine(engine)
    let initial_price = @valuation.Instrument::npv(option)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    assert_true(engine.price_vanilla_payoff(payoff, 1.0) > 0.0)
    assert_true(
      engine.price_vanilla_payoff_at_date(payoff, today.add_days(365)) > 0.0,
    )

    let parameters = @models.CalibratedModel::params(model)
    parameters[0] = 0.10
    parameters[4] = 0.16
    @models.CalibratedModel::set_params(model, parameters)
    assert_eq(heston_view.theta(), 0.10)
    assert_eq(heston_view.v0(), 0.16)

    let recalculated_price = @valuation.Instrument::npv(option)
    assert_true((recalculated_price - initial_price).abs() > 1.0e-6)
  })
}

///|
/// Regression for the EquityOption example Bates row (r = 6%, q = 0, S = 36,
/// K = 40, sigma = 20%, T = 1y). QuantLib-Python 1.44 gives
/// 3.844306356886257 for the put; the buggy log-moneyness gave 3.414584.
test "Bates engine matches QuantLib EquityOption example when r differs from q" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(1998, 5, 15)
    let settlement = @time.Date::new(1998, 5, 17)
    let maturity = @time.Date::new(1999, 5, 17)
    @observe.Settings::set(evaluation_date=Some(today))
    let variance = 0.2 * 0.2
    let process = @heston.BatesProcess::new(
      flat_curve_handle(settlement, 0.06),
      flat_curve_handle(settlement, 0.0),
      @quotes.make_quote_handle(36.0),
      variance,
      1.0,
      variance,
      0.001,
      0.0,
      1.0e-14,
      1.0e-14,
      1.0e-14,
    )
    let engine = BatesEngine::new(
      @equity.BatesModel::new(process),
      integration_order=144,
    )
    for
      kind in [
        (@valuation.Put, 3.844306356886257),
        (@valuation.Call, 2.1737250135163144),
      ] {
      let option = @instruments.OneAssetOption::new(
        @instruments.PlainVanillaPayoff::new(kind.0, 40.0),
        @valuation.EuropeanExercise::new(maturity),
      )
      option.set_pricing_engine(engine)
      let value = @valuation.Instrument::npv(option)
      assert_true((value - kind.1).abs() / kind.1 < 1.0e-8)
    }
  })
}
