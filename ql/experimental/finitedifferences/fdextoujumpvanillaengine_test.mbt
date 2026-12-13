// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdextoujumpvanillaengine.cpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdsimpleextoujumpswingengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
test "jump engine prices stay cached until explicit recalculation" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_days(180)
    let process = swingoption_kluge_process()
    let rate = @quotes.SimpleQuote::new(Some(0.01))
    let curve = @yield.FlatForward::new(
      today,
      @quotes.quote_handle(rate),
      day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let payoff = @instruments.PlainVanillaPayoff::new(Call, 10.0)
    let vanilla = @options.VanillaOption::new(
      payoff,
      @valuation.EuropeanExercise::new(expiry),
    )
    vanilla.set_pricing_engine(
      FdExtOUJumpVanillaEngine::new(
        process,
        curve,
        t_grid=12,
        x_grid=21,
        y_grid=9,
      ),
    )
    let swing = @options.VanillaSwingOption::new(
      payoff,
      @options.SwingExercise::new([expiry]),
      0,
      1,
    )
    swing.set_pricing_engine(
      FdSimpleExtOUJumpSwingEngine::new(
        process,
        curve,
        t_grid=12,
        x_grid=21,
        y_grid=9,
      ),
    )
    let options : Array[&@valuation.Instrument] = [vanilla, swing]
    let prices = options.map(option => option.npv())
    @observe.Observable::node(process).touch()
    for i, option in options {
      assert_true(option.is_calculated())
      assert_eq(option.npv(), prices[i])
    }
    rate.set_value(0.12)
    for i, option in options {
      assert_true(option.is_calculated())
      assert_eq(option.npv(), prices[i])
      option.recalculate()
      assert_true(option.npv() < prices[i])
    }
  })
}
