///|
test "Heston expansion implied volatilities match QuantLib formulas" {
  // Reference values from the QuantLib v1.44 expansion implementations.
  let cases = [
    (0.1, 73.0, 0.24132482424259255, 0.23142738910979532, 0.24197542091778529),
    (0.1, 100.0, 0.20004063798048924, 0.20004133828271117, 0.20000624990234683),
    (0.1, 123.0, 0.18511512934234217, 0.18783618489103432, 0.18490541446947173),
    (1.0, 73.0, 0.22822737206105764, 0.2257800805834107, 0.2243866289322769),
    (1.0, 100.0, 0.20183929656327804, 0.20188055894068682, 0.20006249023742559),
    (1.0, 123.0, 0.19021976154806428, 0.19088006372951655, 0.18714014751556624),
    (5.0, 73.0, 0.21701651022931367, 0.21677282556007235, 0.11786735944479688),
    (5.0, 100.0, 0.20793699694146286, 0.20805932921655243, 0.20031225624010129),
    (5.0, 123.0, 0.20279856630158147, 0.20311151256885143, 0.19676545930799097),
    (10.0, 73.0, 0.21494041496382774, 0.21491635144635426, 0.0001),
    (10.0, 100.0, 0.21015300357957267, 0.21024565836271455, 0.20062402647738875),
    (10.0, 123.0, 0.20724777105541778, 0.20740710597447376, 0.20817218818169633),
  ]
  for (term, strike, expected_lpp2, expected_lpp3, expected_forde) in cases {
    let lpp2 : &@vanilla_heston.HestonExpansion = @vanilla_heston.LPP2HestonExpansion::new(
      1.15, 0.047, 0.2, 0.04, -0.4, term,
    )
    let lpp3 : &@vanilla_heston.HestonExpansion = @vanilla_heston.LPP3HestonExpansion::new(
      1.15, 0.047, 0.2, 0.04, -0.4, term,
    )
    let forde : &@vanilla_heston.HestonExpansion = @vanilla_heston.FordeHestonExpansion::new(
      1.15, 0.047, 0.2, 0.04, -0.4, term,
    )
    @testkit.assert_golden(
      lpp2.implied_volatility(strike, 100.0),
      expected_lpp2,
      atol=2.0e-9,
      rtol=0.0,
    )
    @testkit.assert_golden(
      lpp3.implied_volatility(strike, 100.0),
      expected_lpp3,
      atol=2.0e-9,
      rtol=0.0,
    )
    @testkit.assert_golden(
      forde.implied_volatility(strike, 100.0),
      expected_forde,
      atol=1.0e-13,
      rtol=0.0,
    )
  }
}

///|
test "Heston expansion preserves the QuantLib bounds for NaN" {
  let lpp2 = @vanilla_heston.LPP2HestonExpansion::new(
    1.15, 0.047, 0.2, 0.04, -0.4, 0.0,
  )
  let lpp3 = @vanilla_heston.LPP3HestonExpansion::new(
    1.15, 0.047, 0.2, 0.04, -0.4, 0.0,
  )
  let forde = @vanilla_heston.FordeHestonExpansion::new(
    1.15, 0.047, 0.2, 0.04, -0.4, 1.0,
  )
  assert_eq(lpp2.implied_volatility(100.0, 100.0), 1.0e-8)
  assert_eq(lpp3.implied_volatility(100.0, 100.0), 1.0e-8)
  assert_eq(forde.implied_volatility(-100.0, 100.0), 1.0e-4)
}

///|
test "HestonExpansionEngine prices calls and puts and refreshes after calibration" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = @valuation.EuropeanExercise::new(today.add_days(365))
    let cases : Array[
      (@vanilla_heston.HestonExpansionFormula, Double, Double, Double, Double),
    ] = [
      (
        LPP2,
        12.024828428717607,
        4.3717564256099202,
        13.929029853979371,
        6.2759578508716842,
      ),
      (
        LPP3,
        12.035312836236841,
        4.3822408331291545,
        13.940862099177316,
        6.2877900960696298,
      ),
      (
        Forde,
        11.601058098388497,
        3.947986095280811,
        12.508037096621388,
        4.8549650935137016,
      ),
    ]
    for
      (formula, expected_call, expected_put, updated_call, updated_put) in cases {
      let model = analytic_heston_test_model()
      let engine = @vanilla_heston.HestonExpansionEngine::new(model, formula)
      let call = @options.VanillaOption::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 95.0),
        expiry,
      )
      let put = @options.VanillaOption::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Put, 95.0),
        expiry,
      )
      call.set_pricing_engine(engine)
      put.set_pricing_engine(engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(call),
        expected_call,
        atol=1.0e-10,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(put),
        expected_put,
        atol=1.0e-10,
        rtol=0.0,
      )

      let parameters = @models.CalibratedModel::params(model)
      parameters[4] = 0.09
      @models.CalibratedModel::set_params(model, parameters)
      @testkit.assert_golden(
        @valuation.Instrument::npv(call),
        updated_call,
        atol=1.0e-10,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(put),
        updated_put,
        atol=1.0e-10,
        rtol=0.0,
      )
    }
  })
}

///|
test "HestonExpansionEngine checks exercise, payoff and spot in QuantLib order" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let maturity = today.add_days(365)
    let american = @valuation.AmericanExercise::new(today, maturity)
    let european = @valuation.EuropeanExercise::new(maturity)
    let model = analytic_heston_test_model()
    let engine = @vanilla_heston.HestonExpansionEngine::new(model, LPP2)
    let cash_payoff = @instruments.CashOrNothingPayoff::new(
      @valuation.Call,
      95.0,
      10.0,
    )
    let plain_payoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      95.0,
    )
    model.process().s0().link_to(Some(@quotes.SimpleQuote::new(Some(0.0))))
    let cases : Array[(&@valuation.Payoff, &@valuation.Exercise, String)] = [
      (cash_payoff, american, "not an European option"),
      (cash_payoff, european, "non plain vanilla payoff given"),
      (plain_payoff, european, "negative or null underlying given"),
    ]
    for (payoff, exercise, expected) in cases {
      let option = @instruments.OneAssetOption::new(payoff, exercise)
      option.set_pricing_engine(engine)
      let result = Ok(@valuation.Instrument::npv(option)) catch {
        error => Err(error)
      }
      match result {
        Err(@base.QlError::Requirement(message)) => assert_eq(message, expected)
        _ => fail("expected Heston expansion requirement error")
      }
    }
  })
}
