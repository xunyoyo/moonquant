// Ported from QuantLib v1.44 test-suite/basketoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Yassine Idyiahia

///|
fn gaussian_copula_test_process(
  spot : Double,
  volatility : &@equityfx.BlackVolTermStructure,
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(vol => {
      @observe.Observable::node(vol)
    },
  )
  volatility_handle.link_to(Some(volatility))
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(spot),
    risk_free_rate,
    risk_free_rate,
    volatility_handle,
  )
}

///|
fn gaussian_copula_test_shared_rate(
  today : @time.Date,
  interest_rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let rate : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  rate.link_to(
    Some(@yield.FlatForward::with_rate(today, interest_rate, day_counter)),
  )
  rate
}

///|
fn gaussian_copula_test_volatility(
  today : @time.Date,
  volatility : Double,
) -> &@equityfx.BlackVolTermStructure {
  @equityfx.BlackConstantVol::new(
    today,
    @time.Calendar::new(),
    volatility,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
}

///|
test "basketoption.cpp::testGaussianCopulaSpreadEngineParityAcrossVols" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 3, 1)
    let maturity = today.add_period(@time.Period::new(12, @time.Months))
    let exercise = @valuation.EuropeanExercise::new(maturity)
    @observe.Settings::set(evaluation_date=Some(today))
    let rate = gaussian_copula_test_shared_rate(today, 0.0)
    let discount = @yield.YieldTermStructure::discount(rate.get(), maturity)
    for scale in [0.7, 1.0, 1.5, 2.0] {
      let params1 = [
        scale * scale * 0.1125,
        scale * scale * 0.10,
        0.10,
        0.525,
        0.0,
      ]
      let params2 = [
        scale * scale * 0.08,
        scale * scale * 0.10,
        0.10,
        0.18,
        0.0,
      ]
      let smile1 : &@volatility.SmileSection = @svi.SviSmileSection::with_exercise_time(
        365.0 / 365.0,
        50.0,
        params1,
      )
      let smile2 : &@volatility.SmileSection = @svi.SviSmileSection::with_exercise_time(
        365.0 / 365.0,
        30.0,
        params2,
      )
      let vol1 : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::with_single_section(
        today,
        maturity,
        smile1,
        day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
      )
      let vol2 : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::with_single_section(
        today,
        maturity,
        smile2,
        day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
      )
      let process1 = gaussian_copula_test_process(50.0, vol1, rate)
      let process2 = gaussian_copula_test_process(30.0, vol2, rate)
      let engine = @basket.GaussianCopulaSpreadEngine::new(
        process1, process2, 0.5,
      )
      let call = @options.BasketOption::new(
        @options.SpreadBasketPayoff::new(
          @instruments.PlainVanillaPayoff::new(@valuation.Call, 20.0),
        ),
        exercise,
      )
      call.set_pricing_engine(engine)
      let call_value = @valuation.Instrument::npv(call)
      let put = @options.BasketOption::new(
        @options.SpreadBasketPayoff::new(
          @instruments.PlainVanillaPayoff::new(@valuation.Put, 20.0),
        ),
        exercise,
      )
      put.set_pricing_engine(engine)
      let put_value = @valuation.Instrument::npv(put)
      let calculated_forward = (call_value - put_value) / discount
      assert_true(((calculated_forward - 0.0) / 50.0).abs() < 1.0e-4)
    }
  })
}

///|
test "basketoption.cpp::testGaussianCopulaSpreadEngineSVI" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 3, 1)
    let maturity = today.add_period(@time.Period::new(12, @time.Months))
    let exercise = @valuation.EuropeanExercise::new(maturity)
    @observe.Settings::set(evaluation_date=Some(today))
    let rate = gaussian_copula_test_shared_rate(today, 0.05)
    let discount = @yield.YieldTermStructure::discount(rate.get(), maturity)
    let forward1 = 100.0 / discount
    let forward2 = 96.0 / discount
    let smile1 : &@volatility.SmileSection = @svi.SviSmileSection::with_exercise_time(
      365.0 / 365.0,
      forward1,
      [0.04, 0.10, 0.30, -0.40, 0.0],
    )
    let smile2 : &@volatility.SmileSection = @svi.SviSmileSection::with_exercise_time(
      365.0 / 365.0,
      forward2,
      [0.02, 0.08, 0.25, -0.30, 0.0],
    )
    let vol1 : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::with_single_section(
      today,
      maturity,
      smile1,
      day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let vol2 : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::with_single_section(
      today,
      maturity,
      smile2,
      day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let process1 = gaussian_copula_test_process(100.0, vol1, rate)
    let process2 = gaussian_copula_test_process(96.0, vol2, rate)
    let engine = @basket.GaussianCopulaSpreadEngine::new(
      process1, process2, 0.5,
    )
    let pde = @basket.Fd2dBlackScholesVanillaEngine::new(
      process1,
      process2,
      0.5,
      x_grid=100,
      y_grid=100,
      t_grid=50,
      damping_steps=0,
      scheme_desc=@solvers.FdmSchemeDesc::hundsdorfer(),
      local_vol=true,
    )
    for strike in [-2.0, 0.0, 4.0, 8.0] {
      let option = @options.BasketOption::new(
        @options.SpreadBasketPayoff::new(
          @instruments.PlainVanillaPayoff::new(@valuation.Call, strike),
        ),
        exercise,
      )
      option.set_pricing_engine(engine)
      let copula_value = @valuation.Instrument::npv(option)
      option.set_pricing_engine(pde)
      let pde_value = @valuation.Instrument::npv(option)
      assert_true((copula_value - pde_value).abs() / forward1 < 5.0e-3)
    }
  })
}

///|
test "basketoption.cpp::testAccurateAmericanBasketOptions" {
  @observe.with_saved_settings(fn() raise {
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let today = @time.Date::new(2024, 10, 28)
    let maturity = today.add_period(@time.Period::new(18, @time.Months))
    @observe.Settings::set(evaluation_date=Some(today))
    let dividend_curve : &@yield.YieldTermStructure = @yield.ZeroCurve::new(
      [
        today,
        today.add_period(@time.Period::new(1, @time.Months)),
        today.add_period(@time.Period::new(2, @time.Years)),
      ],
      [0.05, 0.075, 0.02],
      dc,
    )
    let risk_free_curve : &@yield.YieldTermStructure = @yield.ZeroCurve::new(
      [
        today,
        today.add_period(@time.Period::new(3, @time.Months)),
        today.add_period(@time.Period::new(2, @time.Years)),
      ],
      [0.15, 0.1, 0.2],
      dc,
    )
    let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    dividend_handle.link_to(Some(dividend_curve))
    let risk_free_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    risk_free_handle.link_to(Some(risk_free_curve))
    let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    volatility_handle.link_to(
      Some(
        @equityfx.BlackConstantVol::new(today, @time.Calendar::new(), 0.25, dc),
      ),
    )
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(100.0),
      dividend_handle,
      risk_free_handle,
      volatility_handle,
    )
    let exercise = @valuation.AmericanExercise::new(today, maturity)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 120.0)
    let vanilla = @options.VanillaOption::new(payoff, exercise)
    vanilla.set_pricing_engine(
      @vanilla.FdBlackScholesVanillaEngine::new(process, t_grid=800, x_grid=200),
    )
    let basket = @options.BasketOption::new(
      @options.AverageBasketPayoff::new(
        payoff,
        @linear_algebra.QlArray::from_buffer([1.0]),
      ),
      exercise,
    )
    basket.set_pricing_engine(
      @basket.FdndimBlackScholesVanillaEngine::new(
        [process],
        @linear_algebra.Matrix::from_rows([[1.0]]),
        [200],
        t_grid=800,
      ),
    )
    let expected = @valuation.Instrument::npv(vanilla)
    let calculated = @valuation.Instrument::npv(basket)
    assert_true((expected - calculated).abs() <= 0.02)
  })
}

///|
test "basketoption.cpp::testLocalVolatilitySpreadOption" {
  @observe.with_saved_settings(fn() raise {
    let dc = @daycounters.Actual360::new().to_day_counter()
    let today = @time.Date::new(2017, 9, 21)
    let maturity = today.add_period(@time.Period::new(3, @time.Months))
    @observe.Settings::set(evaluation_date=Some(today))
    let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    risk_free.link_to(Some(@yield.FlatForward::with_rate(today, 0.07, dc)))
    let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    dividend.link_to(Some(@yield.FlatForward::with_rate(today, 0.03, dc)))
    let spot1 = @quotes.make_quote_handle(100.0)
    let spot2 = @quotes.make_quote_handle(110.0)
    let model1 = @models.HestonModel::new(
      @heston.HestonProcess::new(
        risk_free, dividend, spot1, 0.09, 1.0, 0.06, 0.6, -0.75,
      ),
    )
    let model2 = @models.HestonModel::new(
      @heston.HestonProcess::new(
        risk_free, dividend, spot2, 0.1, 2.0, 0.07, 0.8, 0.85,
      ),
    )
    let model1_handle = @observe.Handle::new(@observe.Observable::node)
    model1_handle.link_to(Some(model1))
    let model2_handle = @observe.Handle::new(@observe.Observable::node)
    model2_handle.link_to(Some(model2))
    let vol1 : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    vol1.link_to(
      Some(@equityfx_models.HestonBlackVolSurface::new(model1_handle)),
    )
    let vol2 : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    vol2.link_to(
      Some(@equityfx_models.HestonBlackVolSurface::new(model2_handle)),
    )
    let process1 = @equity.GeneralizedBlackScholesProcess::new(
      spot1, dividend, risk_free, vol1,
    )
    let process2 = @equity.GeneralizedBlackScholesProcess::new(
      spot2, dividend, risk_free, vol2,
    )
    let option = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 10.0),
      ),
      @valuation.EuropeanExercise::new(maturity),
    )
    option.set_pricing_engine(
      @basket.Fd2dBlackScholesVanillaEngine::new(
        process1,
        process2,
        -0.6,
        x_grid=11,
        y_grid=11,
        t_grid=6,
        damping_steps=0,
        scheme_desc=@solvers.FdmSchemeDesc::hundsdorfer(),
        local_vol=true,
        illegal_local_vol_overwrite=0.25,
      ),
    )
    let calculated = @valuation.Instrument::npv(option)
    assert_true((calculated - 2.561).abs() <= 0.01)
  })
}
