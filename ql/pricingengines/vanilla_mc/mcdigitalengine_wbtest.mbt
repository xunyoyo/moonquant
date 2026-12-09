// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mcdigitalengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2003 Neil Firth
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
test "digital path pricer uses injected uniform generator and live discount handle" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dividend_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    dividend_curve.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)),
    )
    let risk_free_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    risk_free_curve.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.10, day_counter)),
    )
    let volatility_curve : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    volatility_curve.link_to(
      Some(@equityfx.BlackConstantVol::new(today, calendar, 0.20, day_counter)),
    )
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(100.0),
      dividend_curve,
      risk_free_curve,
      volatility_curve,
    )
    let discount_curve = process.risk_free_rate()
    let discount_10 = @yield.FlatForward::with_rate(today, 0.10, day_counter)
    let discount_5 = @yield.FlatForward::with_rate(today, 0.05, day_counter)
    let payoff = @instruments.CashOrNothingPayoff::new(
      @valuation.Call,
      110.0,
      15.0,
    )
    let exercise = @valuation.AmericanExercise::new(today, today.add_days(360))
    let process_1d : &@processes.StochasticProcess1D = process
    let pricer = DigitalPathPricer::new(
      payoff,
      exercise,
      discount_curve,
      process_1d,
      @randomnumbers.RandomSequenceGenerator::from_seed(1, seed=1UL),
    )
    let default_seed_pricer = DigitalPathPricer::new(
      payoff,
      exercise,
      discount_curve,
      process_1d,
      @randomnumbers.RandomSequenceGenerator::from_seed(1, seed=76UL),
    )
    let grid = @lattice.TimeGrid::new(1.0, 1)
    let path = @montecarlo.Path::new(
      grid,
      values=@linear_algebra.QlArray::from_iter([100.0, 100.0].iter()),
    )
    let hit_value = pricer.operator(path)
    assert_true((hit_value - 13.57).abs() < 0.01)
    assert_eq(default_seed_pricer.operator(path), 0.0)
    let always_hit_payoff = @instruments.CashOrNothingPayoff::new(
      @valuation.Call,
      100.0,
      15.0,
    )
    let always_hit_pricer = DigitalPathPricer::new(
      always_hit_payoff,
      exercise,
      discount_curve,
      process_1d,
      @randomnumbers.RandomSequenceGenerator::from_seed(1, seed=1UL),
    )
    let always_hit_path = @montecarlo.Path::new(
      grid,
      values=@linear_algebra.QlArray::from_iter([120.0, 120.0].iter()),
    )
    discount_curve.link_to(Some(discount_5))
    assert_true(
      (always_hit_pricer.operator(always_hit_path) - 14.27).abs() < 0.01,
    )
    discount_curve.link_to(Some(discount_10))
    assert_true(
      (always_hit_pricer.operator(always_hit_path) - 13.57).abs() < 0.01,
    )
  })
}
