// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mchestonhullwhiteengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2008 Klaus Spanderen

///|
priv suberror MissingFixing {
  Missing
}

///|
priv struct MissingFixingPayoff {}

///|
impl @valuation.Payoff for MissingFixingPayoff with fn name(_) {
  "missing-fixing payoff"
}

///|
impl @valuation.Payoff for MissingFixingPayoff with fn description(_) {
  "payoff requiring a fixing"
}

///|
impl @valuation.Payoff for MissingFixingPayoff with fn evaluate(_, _) raise {
  raise MissingFixing::Missing
}

///|
test "HestonHullWhitePathPricer propagates payoff errors" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let (rate, dividend) = vanilla_mc_test_flat_curves(
      today,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let heston = @heston.HestonProcess::new(
      rate,
      dividend,
      @quotes.quote_handle(@quotes.SimpleQuote::new(Some(100.0))),
      0.04,
      1.0,
      0.04,
      0.3,
      -0.5,
    )
    let hw = @rates.HullWhiteForwardProcess::new(rate, 0.05, 0.01)
    @rates.ForwardMeasureProcess1D::setForwardMeasureTime(hw, 2.0)
    let process = @heston.HybridHestonHullWhiteProcess::new(heston, hw, 0.0)
    let grid = @lattice.TimeGrid::new(1.0, 1)
    let paths = [0, 1, 2].map(fn(index) {
      let path = @montecarlo.Path::new(grid)
      path.set_front(if index == 0 { 100.0 } else { 0.0 })
      path
    })
    let path = @montecarlo.MultiPath::from_paths(paths)
    let pricer = HestonHullWhitePathPricer::new(
      1.0,
      MissingFixingPayoff::{ },
      process,
    )
    let result : Result[Double, Error] = Ok(pricer.operator(path)) catch {
      error => Err(error)
    }
    match result {
      Err(MissingFixing::Missing) => ()
      Err(error) => raise error
      Ok(_) => fail("payoff error was swallowed")
    }
  })
}

///|
test "HestonHullWhiteEngine propagates payoff errors during Monte Carlo pricing" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let (rate, dividend) = vanilla_mc_test_flat_curves(
      today,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let heston = @heston.HestonProcess::new(
      rate,
      dividend,
      @quotes.quote_handle(@quotes.SimpleQuote::new(Some(100.0))),
      0.04,
      1.0,
      0.04,
      0.3,
      -0.5,
    )
    let hw = @rates.HullWhiteForwardProcess::new(rate, 0.05, 0.01)
    @rates.ForwardMeasureProcess1D::setForwardMeasureTime(hw, 2.0)
    let process = @heston.HybridHestonHullWhiteProcess::new(heston, hw, 0.0)
    let option = @instruments.OneAssetOption::new(
      MissingFixingPayoff::{ },
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    let engine = @vanilla_mc.MakeMCHestonHullWhiteEngine::new(process)
      .withSteps(1)
      .withSamples(1)
      .withSeed(42UL)
      .operator()
    option.set_pricing_engine(engine)
    let result : Result[Double, Error] = Ok(@valuation.Instrument::npv(option)) catch {
      error => Err(error)
    }
    match result {
      Err(MissingFixing::Missing) => ()
      Err(error) => raise error
      Ok(_) => fail("payoff error was swallowed")
    }
  })
}

///|
test "zero equity-rate correlation cancels the simulated Heston-Hull-White control paths" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let (rate, dividend) = vanilla_mc_test_flat_curves(
      today,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let heston = @heston.HestonProcess::new(
      rate,
      dividend,
      @quotes.quote_handle(@quotes.SimpleQuote::new(Some(100.0))),
      0.04,
      1.0,
      0.04,
      0.3,
      -0.5,
    )
    let hw = @rates.HullWhiteForwardProcess::new(rate, 0.05, 0.01)
    @rates.ForwardMeasureProcess1D::setForwardMeasureTime(hw, 2.0)
    let hybrid = @heston.HybridHestonHullWhiteProcess::new(heston, hw, 0.0)
    let option = @options.VanillaOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    let analytic = @heston_analytic.AnalyticHestonHullWhiteEngine::new(
      @equity_models.HestonModel::new(heston),
      @onefactormodels.HullWhite::new(rate, a=0.05, sigma=0.01),
      integration_order=144,
    )
    option.set_pricing_engine(analytic)
    let expected = @valuation.Instrument::npv(option)
    option.set_pricing_engine(
      @vanilla_mc.MakeMCHestonHullWhiteEngine::new(hybrid)
      .withSteps(4)
      .withSamples(16)
      .withSeed(42UL)
      .withAntitheticVariate()
      .withControlVariate()
      .operator(),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      expected,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}
