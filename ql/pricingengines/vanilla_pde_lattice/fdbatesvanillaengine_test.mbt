// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdbatesvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen

///|
test "FdBatesVanillaEngine prices cash dividends and observes model changes" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let risk_free = bates_yield_handle(
      @yield.FlatForward::with_rate(today, 0.03, dc),
    )
    let dividend_yield = bates_yield_handle(
      @yield.FlatForward::with_rate(today, 0.0, dc),
    )
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let process = @heston.BatesProcess::new(
      risk_free,
      dividend_yield,
      @quotes.quote_handle(spot),
      0.04,
      1.5,
      0.04,
      0.3,
      -0.7,
      0.2,
      -0.15,
      0.1,
    )
    let model = @equity_models.BatesModel::new(process)
    let option = @options.VanillaOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    let scheme_desc = @solvers.FdmSchemeDesc::douglas()
    let no_dividends = @vanilla_pde_lattice.FdBatesVanillaEngine::new(
      model,
      t_grid=25,
      x_grid=50,
      v_grid=15,
      damping_steps=1,
      scheme_desc~,
    )
    option.set_pricing_engine(no_dividends)
    let no_dividend_value = @valuation.Instrument::npv(option)

    let schedule : @instruments.DividendSchedule = [
      @core.FixedDividend::new(4.0, today.add_days(180)),
    ]
    let with_dividends = @vanilla_pde_lattice.FdBatesVanillaEngine::with_dividends(
      model,
      schedule,
      t_grid=25,
      x_grid=50,
      v_grid=15,
      damping_steps=1,
      scheme_desc~,
    )
    schedule.clear()
    option.set_pricing_engine(with_dividends)
    let initial = @valuation.Instrument::npv(option)
    assert_true(initial > 0.0 && initial < no_dividend_value)
    let delta = option.option.delta()
    assert_true(delta > 0.0 && delta < 1.0)
    assert_true(option.option.gamma() > 0.0)
    assert_true(option.option.theta() < 0.0)

    spot.set_value(105.0)
    let repriced = @valuation.Instrument::npv(option)
    assert_true(repriced > initial)

    let params = @models.CalibratedModel::params(model)
    params[4] = 0.09
    @models.CalibratedModel::set_params(model, params)
    assert_true(@valuation.Instrument::npv(option) > repriced)
  })
}

///|
priv struct BatesVarianceCalibration {
  model : @equity_models.BatesDetJumpModel
  target : Double
}

///|
impl @models.CalibrationHelper for BatesVarianceCalibration with fn calibration_error(
  self,
) raise {
  self.model.v0() - self.target
}

///|
test "Both FdBates constructors observe changes to the original deterministic jump model" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let risk_free = bates_yield_handle(
      @yield.FlatForward::with_rate(today, 0.03, dc),
    )
    let dividend_yield = bates_yield_handle(
      @yield.FlatForward::with_rate(today, 0.0, dc),
    )
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let process = @heston.BatesProcess::new(
      risk_free,
      dividend_yield,
      @quotes.quote_handle(spot),
      0.04,
      1.5,
      0.04,
      0.3,
      -0.7,
      0.2,
      -0.15,
      0.1,
    )
    let model = @equity_models.BatesDetJumpModel::new(process)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 100.0)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(365))
    let without_dividends = @options.VanillaOption::new(payoff, exercise)
    let with_dividends = @options.VanillaOption::new(payoff, exercise)
    without_dividends.set_pricing_engine(
      @vanilla_pde_lattice.FdBatesVanillaEngine::new(
        model,
        t_grid=25,
        x_grid=50,
        v_grid=15,
      ),
    )
    with_dividends.set_pricing_engine(
      @vanilla_pde_lattice.FdBatesVanillaEngine::with_dividends(
        model,
        [@core.FixedDividend::new(4.0, today.add_days(180))],
        t_grid=25,
        x_grid=50,
        v_grid=15,
      ),
    )
    let initial = @valuation.Instrument::npv(without_dividends)
    let dividend_value = @valuation.Instrument::npv(with_dividends)
    assert_true(dividend_value > initial)
    spot.set_value(95.0)
    let after_spot = @valuation.Instrument::npv(without_dividends)
    let dividend_after_spot = @valuation.Instrument::npv(with_dividends)
    assert_true(after_spot > initial)
    assert_true(dividend_after_spot > dividend_value)

    let params = @models.CalibratedModel::params(model)
    params[4] = 0.07
    @models.CalibratedModel::set_params(model, params)
    let after_params = @valuation.Instrument::npv(without_dividends)
    let dividend_after_params = @valuation.Instrument::npv(with_dividends)
    assert_true(after_params > after_spot)
    assert_true(dividend_after_params > dividend_after_spot)

    let calibration : &@models.CalibrationHelper = BatesVarianceCalibration::{
      model,
      target: 0.10,
    }
    @models.CalibratedModel::calibrate(
      model,
      [calibration][:],
      @optimization.LevenbergMarquardt::new(),
      @optimization.EndCriteria::new(100, 10, 1.0e-8, 1.0e-8, 1.0e-8),
      fix_parameters=[
          true, true, true, true, false, true, true, true, true, true,
        ][:],
    )
    @testkit.assert_golden(model.v0(), 0.10, atol=1.0e-8, rtol=0.0)
    assert_true(@valuation.Instrument::npv(without_dividends) > after_params)
    assert_true(
      @valuation.Instrument::npv(with_dividends) > dividend_after_params,
    )
  })
}
