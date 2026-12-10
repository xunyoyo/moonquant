// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdblackscholesvanillaengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdblackscholesvanillaengine.cpp.
// Ported from QuantLib v1.44 test-suite/dividendoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2007 StatPro Italia srl
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008, 2009 Klaus Spanderen

///|
fn fd_vanilla_test_process(
  today : @time.Date,
  spot : @quotes.SimpleQuote,
  day_counter : @time.DayCounter,
  dividend_rate : Double,
  risk_free_rate : Double,
  volatility : Double,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, dividend_rate, day_counter,
  )
  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, risk_free_rate, day_counter,
  )
  let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    today,
    @time.Calendar::new(),
    volatility,
    day_counter,
  )
  let dividend_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  dividend_handle.link_to(Some(dividend_curve))
  let risk_free_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  risk_free_handle.link_to(Some(risk_free_curve))
  let volatility_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  volatility_handle.link_to(Some(volatility_curve))
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    dividend_handle,
    risk_free_handle,
    volatility_handle,
  )
}

///|
test "dividendoption.cpp::testEscrowedDividendModel" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 10, 12)
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let process = fd_vanilla_test_process(
      today, spot, day_counter, 0.063, 0.094, 0.3,
    )
    let maturity = today.add_days(365)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 100.0)
    let exercise = @valuation.EuropeanExercise::new(maturity)
    let dates = [today.add_days(91), today.add_days(274)]
    let amounts = [8.3, 6.8]
    let dividends = @core.dividend_vector(dates[:], amounts[:])

    let reference = @options.VanillaOption::new(payoff, exercise)
    reference.set_pricing_engine(
      @vanilla_analytic.AnalyticDividendEuropeanEngine::new(process, dividends),
    )
    let expected_value = @valuation.Instrument::npv(reference)
    let expected_delta = reference.option.delta()

    let option = @options.VanillaOption::new(payoff, exercise)
    option.set_pricing_engine(
      MakeFdBlackScholesVanillaEngine::new(process)
      .withTGrid(50)
      .withXGrid(200)
      .withDampingSteps(1)
      .withCashDividends(dates, amounts)
      .withCashDividendModel(Escrowed)
      .build(),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      expected_value,
      atol=0.0025,
      rtol=0.0,
    )
    @testkit.assert_golden(
      option.option.delta(),
      expected_delta,
      atol=0.0025,
      rtol=0.0,
    )
  })
}

///|
test "dividendoption.cpp::testFdEuropeanWithDividendToday" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2005, 2, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(54.625))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let process = fd_vanilla_test_process(
      today, spot, day_counter, 0.0, 0.0, 0.282922,
    )
    let maturity = @time.Date::new(2005, 4, 13)
    let dividend = @core.FixedDividend::new(1.0, today)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 55.0)
    let exercise = @valuation.EuropeanExercise::new(maturity)
    let dividends : @instruments.DividendSchedule = [dividend]

    let spot_option = @options.VanillaOption::new(payoff, exercise)
    spot_option.set_pricing_engine(
      MakeFdBlackScholesVanillaEngine::new(process)
      .withTGrid(50)
      .withXGrid(400)
      .withCashDividends([today], [1.0])
      .withCashDividendModel(Spot)
      .build(),
    )
    let spot_results = @valuation.Instrument::npv(spot_option)
    let spot_theta_error = european_test_error_message(fn() {
      spot_option.option.theta()
    })
    assert_true(!spot_theta_error.is_empty())

    let escrowed_option = @options.VanillaOption::new(payoff, exercise)
    escrowed_option.set_pricing_engine(
      MakeFdBlackScholesVanillaEngine::new(process)
      .withTGrid(50)
      .withXGrid(400)
      .withCashDividends([today], [1.0])
      .withCashDividendModel(Escrowed)
      .build(),
    )
    let escrowed_results = @valuation.Instrument::npv(escrowed_option)
    let _ = escrowed_option.option.theta()
    let reference = @options.VanillaOption::new(
      payoff,
      @valuation.EuropeanExercise::new(maturity),
    )
    reference.set_pricing_engine(
      @vanilla_analytic.AnalyticDividendEuropeanEngine::new(process, dividends),
    )
    let expected = @valuation.Instrument::npv(reference)
    @testkit.assert_golden(spot_results, expected, atol=1.0e-4, rtol=0.0)
    @testkit.assert_golden(escrowed_results, expected, atol=1.0e-4, rtol=0.0)
  })
}
