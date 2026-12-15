// Ported from QuantLib v1.44 test-suite/fdcir.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Lew Wei Hao

///|
test "fdcir.cpp::testFdmCIRConvergence" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let spot_quote = @quotes.SimpleQuote::new(Some(36.0))
    let spot = @quotes.quote_handle(spot_quote)
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.06, day_counter,
    )
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.0, day_counter,
    )
    let risk_free = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    risk_free.link_to(Some(risk_free_curve))
    let dividend = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    dividend.link_to(Some(dividend_curve))
    let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
      today,
      @time.Calendar::new(),
      0.20,
      day_counter,
    )
    let volatility = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    volatility.link_to(Some(volatility_curve))
    let bs_process = @equity.GeneralizedBlackScholesProcess::new(
      spot, dividend, risk_free, volatility,
    )
    let speed = 1.2188
    let cir_sigma = 0.02438
    let level = 0.0183
    let rho = 0.00789
    let lambda = -0.5726
    let adjusted_speed = speed + cir_sigma * lambda
    let adjusted_level = level * speed / adjusted_speed
    let cir_process = @process_core.CoxIngersollRossProcess::new(
      adjusted_speed,
      cir_sigma,
      x0=0.06,
      level=adjusted_level,
    )
    let option = @options.VanillaOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Put, 40.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    let schemes = [
      @solvers.FdmSchemeDesc::hundsdorfer(),
      @solvers.FdmSchemeDesc::modified_craig_sneyd(),
      @solvers.FdmSchemeDesc::modified_hundsdorfer(),
      @solvers.FdmSchemeDesc::craig_sneyd(),
      @solvers.FdmSchemeDesc::tr_bdf2(),
      @solvers.FdmSchemeDesc::crank_nicolson(),
    ]
    for scheme in schemes {
      let engine = MakeFdCIRVanillaEngine::new(cir_process, bs_process, rho)
        .withFdmSchemeDesc(scheme)
        .build()
      option.set_pricing_engine(engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        4.275,
        atol=0.0003,
        rtol=0.0,
      )
    }
  })
}

///|
test "fdcir.cpp::builder setters update the builder when their return is ignored" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.03, day_counter,
    )
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.01, day_counter,
    )
    let risk_free = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    risk_free.link_to(Some(risk_free_curve))
    let dividend = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    dividend.link_to(Some(dividend_curve))
    let vol_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
      today,
      @time.Calendar::new(),
      0.20,
      day_counter,
    )
    let vol_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    vol_handle.link_to(Some(vol_curve))
    let bs_process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.quote_handle(spot),
      dividend,
      risk_free,
      vol_handle,
    )
    let cir_process = @process_core.CoxIngersollRossProcess::new(
      1.0,
      0.02,
      x0=0.03,
      level=0.03,
    )
    let quanto = @models.FdmQuantoHelper::new(
      risk_free_curve, dividend_curve, vol_curve, 0.4, 1.0,
    )
    let builder = MakeFdCIRVanillaEngine::new(cir_process, bs_process, 0.0)
    ignore(builder.withQuantoHelper(Some(quanto)))
    ignore(builder.withTGrid(50))
    ignore(builder.withXGrid(80))
    ignore(builder.withRGrid(60))
    ignore(builder.withDampingSteps(2))
    ignore(builder.withFdmSchemeDesc(@solvers.FdmSchemeDesc::crank_nicolson()))
    ignore(builder.withCashDividends([today.add_days(180)], [2.0]))
    let engine = builder.build()
    assert_eq(builder.t_grid, 50)
    assert_eq(builder.x_grid, 80)
    assert_eq(builder.r_grid, 60)
    assert_eq(builder.damping_steps, 2)
    assert_true(builder.scheme_desc.type_() == @solvers.CrankNicolsonType)
    assert_eq(builder.dividends.length(), 1)
    assert_true(builder.quanto_helper is Some(_))
    assert_eq(engine.t_grid, 50)
    assert_eq(engine.damping_steps, 2)
    assert_eq(engine.dividends.length(), 1)
    assert_true(engine.quanto_helper is Some(_))
    let arguments = @instruments.OneAssetOptionEngine::core(engine).get_arguments()
    let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      100.0,
    )
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      today.add_days(365),
    )
    arguments.set_payoff(Some(payoff))
    arguments.set_exercise(Some(exercise))
    let desc = engine.getSolverDesc(1.5)
    assert_eq(desc.time_steps, 50)
    assert_eq(desc.damping_steps, 2)
    assert_eq(@grid.FdmMesher::layout(desc.mesher).dim(), [80, 60])
  })
}

///|
test "fdcir.cpp::CIR engine does not subscribe to its pricing processes" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let risk_free_rate = @quotes.SimpleQuote::new(Some(0.03))
    let dividend_rate = @quotes.SimpleQuote::new(Some(0.01))
    let volatility = @quotes.SimpleQuote::new(Some(0.20))
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      @quotes.quote_handle(risk_free_rate),
      day_counter~,
    )
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      today,
      @quotes.quote_handle(dividend_rate),
      day_counter~,
    )
    let vol_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
      today,
      @time.Calendar::new(),
      @quotes.quote_handle(volatility),
      day_counter,
    )
    let risk_free = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    risk_free.link_to(Some(risk_free_curve))
    let dividend = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    dividend.link_to(Some(dividend_curve))
    let vol_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    vol_handle.link_to(Some(vol_curve))
    let bs_process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.quote_handle(spot),
      dividend,
      risk_free,
      vol_handle,
    )
    let cir_process = @process_core.CoxIngersollRossProcess::new(
      1.0,
      0.02,
      x0=0.03,
      level=0.03,
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(360))
    let plain_engine = FdCIRVanillaEngine::new(
      cir_process, bs_process, 15, 30, 20, 0, 0.0,
    )
    let dividends = @core.dividend_vector([today.add_days(180)], [2.0])
    let dividend_engine = FdCIRVanillaEngine::with_dividends(
      cir_process, bs_process, dividends, 15, 30, 20, 0, 0.0,
    )
    let builder = MakeFdCIRVanillaEngine::new(cir_process, bs_process, 0.0)
    ignore(builder.withTGrid(15))
    ignore(builder.withXGrid(30))
    ignore(builder.withRGrid(20))
    ignore(builder.withCashDividends([today.add_days(180)], [2.0]))
    let builder_engine = builder.build()
    let plain_option = @options.VanillaOption::new(payoff, exercise)
    let dividend_option = @options.VanillaOption::new(payoff, exercise)
    let builder_option = @options.VanillaOption::new(payoff, exercise)
    plain_option.set_pricing_engine(plain_engine)
    dividend_option.set_pricing_engine(dividend_engine)
    builder_option.set_pricing_engine(builder_engine)
    let plain_cached = @valuation.Instrument::npv(plain_option)
    let dividend_cached = @valuation.Instrument::npv(dividend_option)
    let builder_cached = @valuation.Instrument::npv(builder_option)
    spot.set_value(110.0)
    volatility.set_value(0.30)
    risk_free_rate.set_value(0.06)
    @testkit.assert_golden(
      @valuation.Instrument::npv(plain_option),
      plain_cached,
      atol=0.0,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(dividend_option),
      dividend_cached,
      atol=0.0,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(builder_option),
      builder_cached,
      atol=0.0,
      rtol=0.0,
    )
    @valuation.Instrument::recalculate(plain_option)
    @valuation.Instrument::recalculate(dividend_option)
    @valuation.Instrument::recalculate(builder_option)
    assert_true(@valuation.Instrument::npv(plain_option) > plain_cached)
    assert_true(@valuation.Instrument::npv(dividend_option) > dividend_cached)
    assert_true(@valuation.Instrument::npv(builder_option) > builder_cached)
  })
}

///|
test "europeanoption.cpp::testFdEnginesWithNonStrikedPayoff" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 5, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.0, day_counter,
    )
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.03, day_counter,
    )
    let volatility_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
      today,
      @time.Calendar::new(),
      0.2,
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
    let bs_process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.quote_handle(spot),
      dividend_handle,
      risk_free_handle,
      volatility_handle,
    )
    let cir_process = @process_core.CoxIngersollRossProcess::new(
      1.0,
      0.02,
      x0=0.03,
      level=0.03,
    )
    let payoff : &@valuation.Payoff = CirCappedCallPayoff::{ }
    let exercise = @valuation.EuropeanExercise::new(today.add_days(360))
    let option = @instruments.OneAssetOption::new(payoff, exercise)
    let cir_engine = MakeFdCIRVanillaEngine::new(cir_process, bs_process, 0.0).build()
    let bs_engine = FdBlackScholesVanillaEngine::new(bs_process)
    let heston_process = @heston.HestonProcess::new(
      risk_free_handle,
      dividend_handle,
      @quotes.quote_handle(spot),
      0.04,
      1.0,
      0.04,
      0.5,
      -0.7,
    )
    let heston_model = @equity_models.HestonModel::new(heston_process)
    let heston_engine = @heston_engine.FdHestonVanillaEngine::new(
      heston_model,
      t_grid=10,
      x_grid=10,
      v_grid=10,
    )
    let check_error = fn(
      engine : &@instruments.OneAssetOptionEngine,
    ) -> Unit raise {
      option.set_pricing_engine(engine)
      let _ = @valuation.Instrument::npv(option) catch {
        @base.QlError::Requirement(message)
        | @base.QlError::Failure(message)
        | @base.QlError::Postcondition(message)
        | @base.QlError::Assertion(message) => {
          assert_eq(message, "non-striked payoff given")
          return
        }
        other => raise other
      }
      fail("expected non-striked payoff error")
    }
    check_error(bs_engine)
    check_error(heston_engine)
    check_error(cir_engine)
  })
}

///|
pub struct CirCappedCallPayoff {}

///|
pub impl @valuation.Payoff for CirCappedCallPayoff with fn name(_self) {
  "CappedCall"
}

///|
pub impl @valuation.Payoff for CirCappedCallPayoff with fn description(_self) {
  "CappedCall"
}

///|
pub impl @valuation.Payoff for CirCappedCallPayoff with fn evaluate(_self, spot) raise {
  (spot - 100.0).max(0.0).min(20.0)
}
