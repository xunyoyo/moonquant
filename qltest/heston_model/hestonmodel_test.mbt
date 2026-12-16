// Ported from QuantLib v1.44 test-suite/hestonmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2007, 2009, 2010, 2012, 2014, 2017 Klaus Spanderen
// Copyright (C) 2022 Ignacio Anguita

///|
fn heston_reference_curve(
  today : @time.Date,
  rate : Double,
  day_counter : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, rate, day_counter,
  )
  let handle = @observe.Handle::new(@observe.Observable::node)
  handle.link_to(Some(curve))
  handle
}

///|
test "hestonmodel.cpp::testFdBarrierVsCached" {
  @testkit.with_saved_settings(() => {
    let today = @observe.Settings::current()
      .evaluation_date()
      .unwrap_or(@time.Date::todays_date())
    let dc = @daycounters.Actual360::new().to_day_counter()
    let model = @equity.HestonModel::new(
      @heston.HestonProcess::new(
        heston_reference_curve(today, 0.08, dc),
        heston_reference_curve(today, 0.04, dc),
        @quotes.make_quote_handle(100.0),
        0.25 * 0.25,
        1.0,
        0.25 * 0.25,
        0.001,
        0.0,
      ),
    )
    let engine = @barrier.FdHestonBarrierEngine::new(
      model,
      t_grid=200,
      x_grid=400,
      v_grid=100,
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 90.0)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(180))
    for
      (kind, expected) in [
        (@instruments.DownOut, 9.0246),
        (@instruments.DownIn, 7.7627),
      ] {
      let option = @options.BarrierOption::new(
        kind, 95.0, 3.0, payoff, exercise,
      )
      option.set_pricing_engine(engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=1.0e-3,
        rtol=0.0,
      )
    }
  })
}

///|
fn heston_isda() -> @time.DayCounter {
  @daycounters.ActualActual::new(@daycounters.ActualActualConvention::ISDA).to_day_counter()
}

///|
fn heston_reference_option(
  option_type : @valuation.OptionType,
  strike : Double,
  maturity : @time.Date,
) -> @instruments.OneAssetOption raise {
  @instruments.OneAssetOption::new(
    @instruments.PlainVanillaPayoff::new(option_type, strike),
    @valuation.EuropeanExercise::new(maturity),
  )
}

///|
fn heston_reference_npv(
  option : @instruments.OneAssetOption,
  engine : &@instruments.OneAssetOptionEngine,
) -> Double raise {
  option.set_pricing_engine(engine)
  @valuation.Instrument::npv(option)
}

///|
test "hestonmodel.cpp::testHestonBlackVolSurfaceAtmLevel" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 3, 4)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let risk_free = heston_reference_curve(today, 0.05, dc)
    let dividend = heston_reference_curve(today, 0.02, dc)
    let spot = 100.0
    let process = @heston.HestonProcess::new(
      risk_free,
      dividend,
      @quotes.make_quote_handle(spot),
      0.04,
      1.0,
      0.04,
      0.3,
      -0.5,
    )
    let model = @equity.HestonModel::new(process)
    let handle = @observe.Handle::new(@observe.Observable::node)
    handle.link_to(Some(model))
    let surface = @equityfx_models.HestonBlackVolSurface::new(handle)
    for t in [0.25, 1.0, 5.0] {
      let rd = @yield.YieldTermStructure::discount_time(risk_free.get(), t)
      let qd = @yield.YieldTermStructure::discount_time(dividend.get(), t)
      @testkit.assert_golden(
        surface.atm_level(t),
        spot * qd / rd,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}

///|
test "hestonmodel.cpp::testMcVsCached" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2004, 12, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = heston_isda()
    let process = @heston.HestonProcess::new(
      heston_reference_curve(today, 0.7, dc),
      heston_reference_curve(today, 0.4, dc),
      @quotes.make_quote_handle(1.05),
      0.3,
      1.16,
      0.2,
      0.8,
      0.8,
      discretization=@heston.QuadraticExponentialMartingale,
    )
    let option = heston_reference_option(
      @valuation.Put,
      1.05,
      @time.Date::new(2005, 3, 28),
    )
    option.set_pricing_engine(
      @vanilla_mc.MakeMCEuropeanHestonEngine::new(process)
      .with_steps_per_year(11)
      .with_antithetic_variate()
      .with_samples(50000)
      .with_seed(1234UL)
      .operator(),
    )
    let npv = @valuation.Instrument::npv(option)
    let error_estimate = @valuation.Instrument::error_estimate(option)
    @testkit.assert_golden(
      npv,
      0.0632851308977151,
      atol=2.34 * error_estimate,
      rtol=0.0,
    )
    assert_true(error_estimate <= 7.5e-4)
  })
}

///|
test "hestonmodel.cpp::testKahlJaeckelCase" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2007, 3, 30)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = heston_isda()
    let rate = heston_reference_curve(today, 0.0, dc)
    let spot = @quotes.make_quote_handle(100.0)
    let option = heston_reference_option(
      @valuation.Call,
      200.0,
      @time.Date::new(2017, 3, 30),
    )
    let expected = 4.95212
    let tolerance = 0.2
    for
      row in [
        (@heston.NonCentralChiSquareVariance, 10),
        (@heston.QuadraticExponentialMartingale, 100),
      ] {
      let (discretization, steps) = row
      let process = @heston.HestonProcess::new(
        rate,
        rate,
        spot,
        0.16,
        1.0,
        0.16,
        2.0,
        -0.8,
        discretization~,
      )
      let engine = @vanilla_mc.MakeMCEuropeanHestonEngine::new(process)
        .with_steps(steps)
        .with_antithetic_variate()
        .with_absolute_tolerance(tolerance)
        .with_seed(1234UL)
        .operator()
      let value = heston_reference_npv(option, engine)
      let error = @valuation.Instrument::error_estimate(option)
      @testkit.assert_golden(value, expected, atol=2.34 * error, rtol=0.0)
      assert_true(error <= tolerance)
    }
    for
      discretization in [
        @heston.BroadieKayaExactSchemeLaguerre,
        @heston.BroadieKayaExactSchemeTrapezoidal,
        @heston.BroadieKayaExactSchemeLobatto,
      ] {
      let process = @heston.HestonProcess::new(
        rate,
        rate,
        spot,
        0.16,
        1.0,
        0.16,
        2.0,
        -0.8,
        discretization~,
      )
      let engine = @vanilla_mc.MakeMCEuropeanHestonEngine::new(process)
        .with_low_discrepancy()
        .with_steps(1)
        .with_samples(1023)
        .operator()
      @testkit.assert_golden(
        heston_reference_npv(option, engine),
        expected,
        atol=0.5 * tolerance,
        rtol=0.0,
      )
    }
    let model = @equity.HestonModel::new(
      @heston.HestonProcess::new(rate, rate, spot, 0.16, 1.0, 0.16, 2.0, -0.8),
    )
    let fd = @vanilla_heston.FdHestonVanillaEngine::new(
      model,
      t_grid=200,
      x_grid=401,
      v_grid=101,
    )
    @testkit.assert_golden(
      heston_reference_npv(option, fd),
      expected,
      atol=5.0e-2,
      rtol=0.0,
    )
    let engines : Array[&@instruments.OneAssetOptionEngine] = [
      @vanilla_heston.AnalyticHestonEngine::with_tolerance(model, 1.0e-6, 1000),
      @vanilla_heston.COSHestonEngine::new(model, l=16.0, n=400),
      @vanilla_heston.ExponentialFittingHestonEngine::new(model),
    ]
    for engine in engines {
      @testkit.assert_golden(
        heston_reference_npv(option, engine),
        expected,
        atol=0.00002,
        rtol=0.0,
      )
    }
  })
}

///|
test "hestonmodel.cpp::testLocalVolFromHestonModel" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2021, 6, 28)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let end = today.add_period(@time.Period::new(1, @time.Years))
    let rate : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    rate.link_to(
      Some(
        @yield.InterpolatedZeroCurve::new(
          [today, today.add_days(90), today.add_days(180), end],
          [0.075, 0.05, 0.075, 0.1],
          dc,
        ),
      ),
    )
    dividend.link_to(
      Some(
        @yield.InterpolatedZeroCurve::new(
          [today, today.add_days(90), end],
          [0.06, 0.04, 0.12],
          dc,
        ),
      ),
    )
    let model = @equity.HestonModel::new(
      @heston.HestonProcess::new(
        rate,
        dividend,
        @quotes.make_quote_handle(100.0),
        0.1,
        1.0,
        0.16,
        0.8,
        -0.75,
      ),
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 120.0)
    let exercise = @valuation.EuropeanExercise::new(end)
    let option = @instruments.OneAssetOption::new(payoff, exercise)
    option.set_pricing_engine(
      @vanilla_heston.AnalyticHestonEngine::with_integration(
        model,
        @vanilla_heston.OptimalCV,
        @integrals.FourierIntegration::gauss_laguerre(integration_order=192),
      ),
    )
    let expected = @valuation.Instrument::npv(option)
    let model_handle = @observe.Handle::new(@observe.Observable::node)
    model_handle.link_to(Some(model))
    let black_vol : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    black_vol.link_to(
      Some(
        @equityfx_models.HestonBlackVolSurface::new(
          model_handle,
          cpx_log_formula=@vanilla_heston.OptimalCV,
          integration=@integrals.FourierIntegration::gauss_laguerre(
            integration_order=24,
          ),
        ),
      ),
    )
    let bsm = @equity_processes.GeneralizedBlackScholesProcess::new(
      model.process().s0(),
      dividend,
      rate,
      black_vol,
    )
    option.set_pricing_engine(
      @vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
        bsm,
        t_grid=25,
        x_grid=125,
        damping_steps=1,
        scheme_desc=@fdm_solvers.FdmSchemeDesc::douglas(),
        local_vol=true,
        illegal_local_vol_overwrite=0.4,
      ),
    )
    let calculated = @valuation.Instrument::npv(option)
    @testkit.assert_golden(calculated, expected, atol=0.002, rtol=0.0)
  })
}
