// Ported from QuantLib v1.44 test-suite/hestonmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2007, 2009, 2010, 2012, 2014, 2017 Klaus Spanderen
// Copyright (C) 2022 Ignacio Anguita

///|
test "hestonmodel.cpp::testAnalyticPDFHestonEngine" {
  @observe.with_saved_settings(fn() raise {
    let settlement_date = @time.Date::new(2014, 1, 5)
    @observe.Settings::set(evaluation_date=Some(settlement_date))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let risk_free_curve = @yield.FlatForward::with_rate(
      settlement_date, 0.07, day_counter,
    )
    let dividend_curve = @yield.FlatForward::with_rate(
      settlement_date, 0.185, day_counter,
    )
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
    let process = @heston.HestonProcess::new(
      risk_free,
      dividend,
      @quotes.make_quote_handle(100.0),
      0.1,
      4.0,
      0.05,
      1.0,
      -0.5,
    )
    let model = @equity.HestonModel::new(process)
    let tol = 1.0e-6
    let pdf_engine = AnalyticPDFHestonEngine::new(model, integration_eps=tol)
    let analytic_engine = AnalyticHestonEngine::new(
      model,
      integration_order=178,
    )
    let maturity_date = @time.Date::new(2014, 7, 5)
    let maturity = @processes.StochasticProcess::time(process, maturity_date)
    let exercise = @valuation.EuropeanExercise::new(maturity_date)

    // Original parameter rows: call strikes 40, 60, ..., 180.
    let mut strike = 40.0
    while strike < 190.0 {
      let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, strike)
      let option = @instruments.OneAssetOption::new(payoff, exercise)
      option.set_pricing_engine(pdf_engine)
      let calculated = @valuation.Instrument::npv(option)
      option.set_pricing_engine(analytic_engine)
      let expected = @valuation.Instrument::npv(option)
      assert_true((calculated - expected).abs() <= 3.0 * tol)
      strike += 20.0
    }

    // Original parameter rows: digital call strikes 40, 50, ..., 180.
    let discount = @yield.YieldTermStructure::discount(
      risk_free.get(),
      maturity_date,
    )
    strike = 40.0
    while strike < 190.0 {
      let digital = @instruments.CashOrNothingPayoff::new(
        @valuation.Call,
        strike,
        1.0,
      )
      let digital_option = @instruments.OneAssetOption::new(digital, exercise)
      digital_option.set_pricing_engine(pdf_engine)
      let calculated = @valuation.Instrument::npv(digital_option)

      let eps = 0.01
      let long_call = @instruments.OneAssetOption::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, strike - eps),
        exercise,
      )
      long_call.set_pricing_engine(analytic_engine)
      let short_call = @instruments.OneAssetOption::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, strike + eps),
        exercise,
      )
      short_call.set_pricing_engine(analytic_engine)
      let expected = (
          @valuation.Instrument::npv(long_call) -
          @valuation.Instrument::npv(short_call)
        ) /
        (2.0 * eps)
      assert_true((calculated - expected).abs() <= tol)

      let expected_cdf = 1.0 - expected / discount
      let calculated_cdf = pdf_engine.cdf(strike, maturity)
      assert_true((expected_cdf - calculated_cdf).abs() <= tol)
      strike += 10.0
    }
  })
}
