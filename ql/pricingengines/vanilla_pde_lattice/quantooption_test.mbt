// Ported from QuantLib v1.44 test-suite/quantooption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
struct QuantoTestMarket {
  today : @time.Date
  day_counter : @time.DayCounter
  spot : @quotes.SimpleQuote
  dividend_rate : @quotes.SimpleQuote
  domestic_rate : @quotes.SimpleQuote
  foreign_rate : @quotes.SimpleQuote
  volatility : @quotes.SimpleQuote
  fx_volatility : @quotes.SimpleQuote
  correlation : @quotes.SimpleQuote
  process : @equity.GeneralizedBlackScholesProcess
  foreign_curve : &@yield.YieldTermStructure
  fx_vol_curve : &@equityfx.BlackVolTermStructure
}

///|
fn quanto_test_market(
  today : @time.Date,
  spot_value : Double,
  dividend_rate_value : Double,
  domestic_rate_value : Double,
  volatility_value : Double,
  foreign_rate_value : Double,
  fx_volatility_value : Double,
  correlation_value : Double,
  day_counter : @time.DayCounter,
) -> QuantoTestMarket raise {
  let spot = @quotes.SimpleQuote::new(Some(spot_value))
  let dividend_rate = @quotes.SimpleQuote::new(Some(dividend_rate_value))
  let domestic_rate = @quotes.SimpleQuote::new(Some(domestic_rate_value))
  let foreign_rate = @quotes.SimpleQuote::new(Some(foreign_rate_value))
  let volatility = @quotes.SimpleQuote::new(Some(volatility_value))
  let fx_volatility = @quotes.SimpleQuote::new(Some(fx_volatility_value))
  let correlation = @quotes.SimpleQuote::new(Some(correlation_value))
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days(
    0,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @quotes.quote_handle(dividend_rate),
    day_counter,
  )
  let domestic_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days(
    0,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @quotes.quote_handle(domestic_rate),
    day_counter,
  )
  let foreign_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days(
    0,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @quotes.quote_handle(foreign_rate),
    day_counter,
  )
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_settlement_days_quote(
    0,
    calendar,
    @quotes.quote_handle(volatility),
    day_counter,
  )
  let fx_vol_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_settlement_days_quote(
    0,
    calendar,
    @quotes.quote_handle(fx_volatility),
    day_counter,
  )
  let dividend_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  dividend_handle.link_to(Some(dividend_curve))
  let domestic_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  domestic_handle.link_to(Some(domestic_curve))
  let vol_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  vol_handle.link_to(Some(volatility_curve))
  let process = @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    dividend_handle,
    domestic_handle,
    vol_handle,
  )
  {
    today,
    day_counter,
    spot,
    dividend_rate,
    domestic_rate,
    foreign_rate,
    volatility,
    fx_volatility,
    correlation,
    process,
    foreign_curve,
    fx_vol_curve,
  }
}

///|
fn quanto_test_rate_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(curve))
  handle
}

///|
fn quanto_test_vol_handle(
  curve : &@equityfx.BlackVolTermStructure,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] raise {
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(curve))
  handle
}

///|
fn quanto_test_helper(market : QuantoTestMarket) -> @fdm.FdmQuantoHelper raise {
  @fdm.FdmQuantoHelper::new(
    market.process.risk_free_rate().get(),
    market.foreign_curve,
    market.fx_vol_curve,
    @quotes.Quote::value(market.correlation),
    1.0,
  )
}

///|
fn quanto_test_analytic_engine(
  market : QuantoTestMarket,
) -> @quanto.QuantoEngine[@valuation.OptionArguments] raise {
  @quanto.QuantoEngine::new(
    market.process,
    quanto_test_rate_handle(market.foreign_curve),
    quanto_test_vol_handle(market.fx_vol_curve),
    @quotes.quote_handle(market.correlation),
    process => @vanilla_analytic.AnalyticEuropeanEngine::new(process),
    engine => @instruments.OneAssetOptionEngine::core(engine),
  )
}

///|
test "quantooption.cpp::testValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let market = quanto_test_market(
      today, 100.0, 0.04, 0.08, 0.2, 0.05, 0.1, 0.3, day_counter,
    )
    let option = @options.QuantoVanillaOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 105.0),
      @valuation.EuropeanExercise::new(today.add_days(180)),
    )
    option.set_pricing_engine(quanto_test_analytic_engine(market))
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      5.3280 / 1.5,
      atol=1.0e-4,
      rtol=0.0,
    )

    let put = @options.QuantoVanillaOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Put, 105.0),
      @valuation.EuropeanExercise::new(today.add_days(180)),
    )
    put.set_pricing_engine(quanto_test_analytic_engine(market))
    @testkit.assert_golden(
      @valuation.Instrument::npv(put),
      8.1636,
      atol=1.0e-4,
      rtol=0.0,
    )
  })
}

///|
test "quantooption.cpp::testFDMQuantoHelper" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 4, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let market = quanto_test_market(
      today, 100.0, 0.3, 0.1, 0.3, 0.2, 0.2, -0.75, day_counter,
    )
    let helper = quanto_test_helper(market)
    let expected_adjustment = 0.1 - 0.2 + -0.75 * 0.3 * 0.2
    @testkit.assert_golden(
      helper.quanto_adjustment(0.3, 0.0, 1.0),
      expected_adjustment,
      atol=1.0e-10,
      rtol=0.0,
    )

    let maturity_date = today.add_period(@time.Period::new(6, @time.Months))
    let maturity = day_counter.year_fraction(today, maturity_date)
    let mesher = @fdm.FdmBlackScholesMesher::new(
      3,
      market.process,
      maturity,
      100.0,
      eps=0.0002,
      scale_factor=1.25,
      fdm_quanto_helper=Some(helper),
    )
    let norm_inv_eps = @distributions.InverseCumulativeNormal::standard_value(
      1.0 - 0.0002,
    )
    let sigma_sqrt_t = 0.3 * maturity.sqrt()
    let expected_drift = 0.1 - (0.3 + expected_adjustment)
    let expected_min = @core_math.ln(100.0) +
      expected_drift * maturity -
      sigma_sqrt_t * norm_inv_eps * 1.25
    let expected_max = @core_math.ln(100.0) + sigma_sqrt_t * norm_inv_eps * 1.25
    let locations = mesher.locations()
    @testkit.assert_golden(locations[0], expected_min, atol=1.0e-10, rtol=0.0)
    @testkit.assert_golden(
      locations[locations.length() - 1],
      expected_max,
      atol=1.0e-10,
      rtol=0.0,
    )
  })
}

///|
test "quantooption.cpp::testPDEOptionValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 4, 21)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let rows = [
      (@valuation.Call, 105.0, 0.04, 0.08, 0.5, 0.2, 0.05, 0.1, 0.3),
      (@valuation.Call, 100.0, 0.16, 0.08, 0.25, 0.15, 0.05, 0.2, -0.3),
      (@valuation.Call, 105.0, 0.04, 0.08, 0.5, 0.2, 0.05, 0.1, 0.3),
      (@valuation.Put, 105.0, 0.04, 0.08, 0.5, 0.2, 0.05, 0.1, 0.3),
      (@valuation.Call, 0.0, 0.04, 0.08, 0.3, 0.3, 0.05, 0.1, 0.75),
    ]
    for
      (option_type, strike, q, domestic, term, vol, foreign, fx_vol, corr) in rows {
      let market = quanto_test_market(
        today, 100.0, q, domestic, vol, foreign, fx_vol, corr, day_counter,
      )
      let expiry = today.add_days((term * 360.0).to_int())
      let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
      let exercise = @valuation.EuropeanExercise::new(expiry)
      let option = @options.VanillaOption::new(payoff, exercise)
      option.set_pricing_engine(
        FdBlackScholesVanillaEngine::with_quanto_helper(
          market.process,
          Some(quanto_test_helper(market)),
          t_grid=(term * 200.0).to_int(),
          x_grid=500,
          damping_steps=1,
        ),
      )
      let fd_value = @valuation.Instrument::npv(option)
      let fd_delta = option.option.delta()
      let analytic = @options.QuantoVanillaOption::new(payoff, exercise)
      analytic.set_pricing_engine(quanto_test_analytic_engine(market))
      @testkit.assert_golden(
        fd_value,
        @valuation.Instrument::npv(analytic),
        atol=2.0e-4,
        rtol=0.0,
      )
      // The C++ source assigns delta to all three Greek comparison entries.
      @testkit.assert_golden(
        fd_delta,
        analytic.option.delta(),
        atol=1.0e-4,
        rtol=0.0,
      )
    }
  })
}

///|
test "quantooption.cpp::testAmericanQuantoOption" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 4, 21)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let market = quanto_test_market(
      today, 100.0, 0.03, 0.025, 0.3, 0.075, 0.15, -0.75, day_counter,
    )
    let maturity = today.add_period(@time.Period::new(9, @time.Months))
    let dividend_date = today.add_period(@time.Period::new(6, @time.Months))
    let dates = [dividend_date]
    let amounts = [8.0]
    let helper = quanto_test_helper(market)
    let engine = FdBlackScholesVanillaEngine::with_dividends_and_quanto(
      market.process,
      @core.dividend_vector(dates[:], amounts[:]),
      Some(helper),
      t_grid=100,
      x_grid=400,
      damping_steps=1,
    )
    let option = @options.VanillaOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 105.0),
      @valuation.AmericanExercise::from_latest(maturity),
    )
    option.set_pricing_engine(engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      8.90611734,
      atol=1.0e-4,
      rtol=0.0,
    )
    let bsm_value = @valuation.Instrument::npv(option)
    let second_engine = FdBlackScholesVanillaEngine::with_dividends_and_quanto(
      market.process,
      @core.dividend_vector(dates[:], amounts[:]),
      Some(helper),
      t_grid=100,
      x_grid=400,
      damping_steps=1,
    )
    option.set_pricing_engine(second_engine)
    let local_vol_value = @valuation.Instrument::npv(option)
    @testkit.assert_golden(bsm_value, local_vol_value, atol=1.0e-6, rtol=0.0)

    let heston_process = @heston.HestonProcess::new(
      market.process.risk_free_rate(),
      market.process.dividend_yield(),
      market.process.state_variable(),
      0.09,
      1.0,
      0.09,
      1.0e-4,
      0.0,
    )
    let heston_model = @equity_models.HestonModel::new(heston_process)
    let heston_engine = @heston_engine.FdHestonVanillaEngine::with_dividends_and_quanto(
      heston_model,
      @core.dividend_vector(dates[:], amounts[:]),
      Some(helper),
      t_grid=100,
      x_grid=400,
      v_grid=3,
      damping_steps=1,
    )
    let heston_option = @options.VanillaOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 105.0),
      @valuation.AmericanExercise::from_latest(maturity),
    )
    heston_option.set_pricing_engine(heston_engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(heston_option),
      8.90611734,
      atol=1.0e-4,
      rtol=0.0,
    )

    let local_constant_vol = @equityfx.LocalConstantVol::new(
      today, 2.0, day_counter,
    )
    let reduced_heston_process = @heston.HestonProcess::new(
      market.process.risk_free_rate(),
      market.process.dividend_yield(),
      market.process.state_variable(),
      0.25 * 0.09,
      1.0,
      0.25 * 0.09,
      1.0e-4,
      0.0,
    )
    let reduced_heston_model = @equity_models.HestonModel::new(
      reduced_heston_process,
    )
    let slv_engine = @heston_engine.FdHestonVanillaEngine::with_dividends_and_quanto(
      reduced_heston_model,
      @core.dividend_vector(dates[:], amounts[:]),
      Some(helper),
      t_grid=100,
      x_grid=400,
      v_grid=3,
      damping_steps=1,
      leverage_fct=Some(local_constant_vol),
    )
    heston_option.set_pricing_engine(slv_engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(heston_option),
      8.90611734,
      atol=1.0e-4,
      rtol=0.0,
    )
  })
}

///|
test "quantooption.cpp::testGreeks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let market = quanto_test_market(
      today, 100.0, 0.04, 0.05, 0.2, 0.05, 0.1, 0.3, dc,
    )
    let exercise = @valuation.EuropeanExercise::new(
      today.add_period(@time.Period::new(2, @time.Years)),
    )
    let option = @options.QuantoVanillaOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      exercise,
    )
    option.set_pricing_engine(quanto_test_analytic_engine(market))
    let base_value = @valuation.Instrument::npv(option)
    let calculated_delta = option.option.delta()
    let calculated_gamma = option.option.gamma()
    let calculated_rho = option.option.rho()
    let calculated_dividend_rho = option.option.dividend_rho()
    let calculated_vega = option.option.vega()
    let calculated_qrho = option.qrho()
    let calculated_qvega = option.qvega()
    let calculated_qlambda = option.qlambda()

    let up_spot = 100.01
    market.spot.set_value(up_spot)
    let up_value = @valuation.Instrument::npv(option)
    let up_delta = option.option.delta()
    market.spot.set_value(99.99)
    let down_value = @valuation.Instrument::npv(option)
    let down_delta = option.option.delta()
    market.spot.set_value(100.0)
    @testkit.assert_golden(
      calculated_delta,
      (up_value - down_value) / 0.02,
      atol=1.0e-3,
      rtol=0.0,
    )
    @testkit.assert_golden(
      calculated_gamma,
      (up_delta - down_delta) / 0.02,
      atol=1.0e-3,
      rtol=0.0,
    )

    let rate_step = 0.05 * 1.0e-4
    market.domestic_rate.set_value(0.05 + rate_step)
    let up_value = @valuation.Instrument::npv(option)
    market.domestic_rate.set_value(0.05 - rate_step)
    let down_value = @valuation.Instrument::npv(option)
    market.domestic_rate.set_value(0.05)
    @testkit.assert_golden(
      calculated_rho,
      (up_value - down_value) / (2.0 * rate_step),
      atol=1.0e-3,
      rtol=0.0,
    )

    let dividend_step = 0.04 * 1.0e-4
    market.dividend_rate.set_value(0.04 + dividend_step)
    let up_value = @valuation.Instrument::npv(option)
    market.dividend_rate.set_value(0.04 - dividend_step)
    let down_value = @valuation.Instrument::npv(option)
    market.dividend_rate.set_value(0.04)
    @testkit.assert_golden(
      calculated_dividend_rho,
      (up_value - down_value) / (2.0 * dividend_step),
      atol=1.0e-3,
      rtol=0.0,
    )

    let vol_step = 0.2 * 1.0e-4
    market.volatility.set_value(0.2 + vol_step)
    let up_value = @valuation.Instrument::npv(option)
    market.volatility.set_value(0.2 - vol_step)
    let down_value = @valuation.Instrument::npv(option)
    market.volatility.set_value(0.2)
    @testkit.assert_golden(
      calculated_vega,
      (up_value - down_value) / (2.0 * vol_step),
      atol=1.0e-3,
      rtol=0.0,
    )

    let fx_rate_step = 0.05 * 1.0e-4
    market.foreign_rate.set_value(0.05 + fx_rate_step)
    let up_value = @valuation.Instrument::npv(option)
    market.foreign_rate.set_value(0.05 - fx_rate_step)
    let down_value = @valuation.Instrument::npv(option)
    market.foreign_rate.set_value(0.05)
    @testkit.assert_golden(
      calculated_qrho,
      (up_value - down_value) / (2.0 * fx_rate_step),
      atol=1.0e-3,
      rtol=0.0,
    )

    let fx_vol_step = 0.1 * 1.0e-4
    market.fx_volatility.set_value(0.1 + fx_vol_step)
    let up_value = @valuation.Instrument::npv(option)
    market.fx_volatility.set_value(0.1 - fx_vol_step)
    let down_value = @valuation.Instrument::npv(option)
    market.fx_volatility.set_value(0.1)
    @testkit.assert_golden(
      calculated_qvega,
      (up_value - down_value) / (2.0 * fx_vol_step),
      atol=1.0e-3,
      rtol=0.0,
    )

    let correlation_step = 0.3 * 1.0e-4
    market.correlation.set_value(0.3 + correlation_step)
    let up_value = @valuation.Instrument::npv(option)
    market.correlation.set_value(0.3 - correlation_step)
    let down_value = @valuation.Instrument::npv(option)
    market.correlation.set_value(0.3)
    @testkit.assert_golden(
      calculated_qlambda,
      (up_value - down_value) / (2.0 * correlation_step),
      atol=1.0e-3,
      rtol=0.0,
    )

    let before = today.sub_days(1)
    let after = today.add_days(1)
    @observe.Settings::set(evaluation_date=Some(before))
    let before_value = @valuation.Instrument::npv(option)
    @observe.Settings::set(evaluation_date=Some(after))
    let after_value = @valuation.Instrument::npv(option)
    @observe.Settings::set(evaluation_date=Some(today))
    let theta = option.option.theta()
    let d_time = dc.year_fraction(before, after)
    @testkit.assert_golden(
      theta,
      (after_value - before_value) / d_time,
      atol=1.0e-3,
      rtol=0.0,
    )
    assert_true(base_value > 0.0)
  })
}
