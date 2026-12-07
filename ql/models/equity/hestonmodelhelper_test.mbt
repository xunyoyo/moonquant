///|
test "a digital American engine publishes its one-asset pricing interface" {
  let process = @processes.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(100.0),
    @observe.Handle::new(curve => @observe.Observable::node(curve)),
    @observe.Handle::new(curve => @observe.Observable::node(curve)),
    @observe.Handle::new(vol => @observe.Observable::node(vol)),
  )
  let engine = @american.AnalyticDigitalAmericanEngine::new(process)
  assert_true(@instruments.as_one_asset_option_engine(engine) is Some(_))
}

///|
test "explicit recalculation updates a frozen Heston helper's payoff and maturity" {
  let spot = @quotes.SimpleQuote::new(Some(90.0))
  let rate = @quotes.SimpleQuote::new(Some(0.0))
  let curve = test_curve_handle(@time.Date::new(2025, 1, 1), rate)
  let helper = HestonModelHelper::with_quote(
    @time.Period::new(1, @time.Years),
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @quotes.quote_handle(spot),
    100.0,
    @quotes.make_quote_handle(0.2),
    curve,
    curve,
  )
  let calibration : &@models.BlackCalibrationHelper = helper
  assert_eq(
    calibration.market_value(),
    @formulas.black_formula(@valuation.Call, 100.0, 90.0, 0.2),
  )
  @observe.LazyObjectBehavior::freeze(helper)
  spot.set_value(110.0)
  @models.BlackCalibrationHelper::perform_calculations(calibration)
  assert_eq(
    calibration.market_value(),
    @formulas.black_formula(@valuation.Put, 100.0, 110.0, 0.2),
  )
  let earlier_curve = @yield.FlatForward::new(
    @time.Date::new(2023, 3, 1),
    @quotes.quote_handle(rate),
  )
  curve.link_to(Some(earlier_curve))
  @observe.LazyObjectBehavior::perform_calculations(helper)
  let tau = 366.0 / 365.0
  assert_eq(helper.maturity(), tau)
  assert_eq(
    calibration.market_value(),
    @formulas.black_formula(@valuation.Put, 100.0, 110.0, 0.2 * tau.sqrt()),
  )
}
