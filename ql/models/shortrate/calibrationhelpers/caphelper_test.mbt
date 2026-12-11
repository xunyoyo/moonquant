///|
test "Black cap/floor engine converts and unrelated conversion clears its slot" {
  let reference_date = @time.Date::new(2025, 6, 15)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @yield.FlatForward::with_rate(reference_date, 0.03, day_counter)
  let curve_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    },
  )
  curve_handle.link_to(Some(curve))
  let black = @capfloor.BlackCapFloorEngine::with_volatility(curve_handle, 0.20)
  let black_erased : &@valuation.AbstractPricingEngine = black

  match @capfloor.as_cap_floor_engine(black_erased) {
    Some(engine) => {
      let arguments = @capfloor.CapFloorEngine::core(engine).get_arguments()
      arguments.type_ = Some(@capfloor.Cap)
    }
    None => assert_true(false)
  }
  let arguments = @capfloor.CapFloorEngine::core(black).get_arguments()
  assert_true(arguments.type_ == Some(@capfloor.Cap))

  let unrelated : &@valuation.AbstractPricingEngine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=curve_handle,
  )
  assert_true(@capfloor.as_cap_floor_engine(unrelated) is None)

  match @capfloor.as_cap_floor_engine(black_erased) {
    Some(engine) => {
      let arguments = @capfloor.CapFloorEngine::core(engine).get_arguments()
      arguments.type_ = Some(@capfloor.Collar)
    }
    None => assert_true(false)
  }
  assert_true(arguments.type_ == Some(@capfloor.Collar))
}

///|
test "Bachelier cap/floor engine converts to its own instance" {
  let reference_date = @time.Date::new(2025, 6, 15)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @yield.FlatForward::with_rate(reference_date, 0.03, day_counter)
  let curve_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    },
  )
  curve_handle.link_to(Some(curve))
  let bachelier = @capfloor.BachelierCapFloorEngine::with_volatility(
    curve_handle, 0.01,
  )
  let erased : &@valuation.AbstractPricingEngine = bachelier

  match @capfloor.as_cap_floor_engine(erased) {
    Some(engine) => {
      let arguments = @capfloor.CapFloorEngine::core(engine).get_arguments()
      arguments.type_ = Some(@capfloor.Floor)
    }
    None => assert_true(false)
  }
  let arguments = @capfloor.CapFloorEngine::core(bachelier).get_arguments()
  assert_true(arguments.type_ == Some(@capfloor.Floor))
}

///|
test "analytic and Monte Carlo conversions update their own engine arguments" {
  let reference_date = @time.Date::new(2025, 6, 15)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @yield.FlatForward::with_rate(reference_date, 0.03, day_counter)
  let curve_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    },
  )
  curve_handle.link_to(Some(curve))
  let model = @onefactor.HullWhite::new(curve_handle)
  let analytic = @capfloor_models.AnalyticCapFloorEngine::new(model)
  let erased : &@valuation.AbstractPricingEngine = analytic

  match @capfloor.as_cap_floor_engine(erased) {
    Some(engine) => {
      let arguments = @capfloor.CapFloorEngine::core(engine).get_arguments()
      arguments.type_ = Some(@capfloor.Collar)
    }
    None => assert_true(false)
  }
  let arguments = @capfloor.CapFloorEngine::core(analytic).get_arguments()
  assert_true(arguments.type_ == Some(@capfloor.Collar))
  let mc = @capfloor_models.MakeMCHullWhiteCapFloorEngine::new(model)
    .withSamples(32)
    .build()
  guard @capfloor.as_cap_floor_engine(mc) is Some(converted) else {
    fail("missing Monte Carlo cap/floor engine")
  }
  @capfloor.CapFloorEngine::core(converted).get_arguments().type_ = Some(
    @capfloor.Cap,
  )
  let mc_arguments = @capfloor.CapFloorEngine::core(mc).get_arguments()
  assert_true(mc_arguments.type_ == Some(@capfloor.Cap))
  assert_true(arguments.type_ == Some(@capfloor.Collar))
  let tree = @capfloor_models.TreeCapFloorEngine::new(model, 8)
  guard @capfloor.as_cap_floor_engine(tree) is Some(converted_tree) else {
    fail("missing tree cap/floor engine")
  }
  @capfloor.CapFloorEngine::core(converted_tree).get_arguments().type_ = Some(
    @capfloor.Floor,
  )
  let tree_arguments = @capfloor.CapFloorEngine::core(tree).get_arguments()
  assert_true(tree_arguments.type_ == Some(@capfloor.Floor))
}

///|
test "cap helper prices the market independently of the configured model engine" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 6, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.03, counter)))
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let helper = @calibrationhelpers.CapHelper::new(
      @time.Period::new(2, @time.Years),
      @quotes.make_quote_handle(0.20),
      index,
      @time.Annual,
      counter,
      false,
      curve,
      shift=0.01,
    )
    let unrelated = @swapbase.DiscountingSwapEngine::new(discount_curve=curve)
    @models.BlackCalibrationHelper::set_pricing_engine(helper, Some(unrelated))
    let market = @models.BlackCalibrationHelper::market_value(helper)
    assert_true(market > 0.0)
    assert_eq(helper.black_price(0.20), market)
    assert_true(
      (Ok(helper.model_value()) catch { error => Err(error) })
      is Err(@base.QlError::Requirement("wrong argument type")),
    )
    let engine = @capfloor.BlackCapFloorEngine::with_volatility(
      curve,
      0.30,
      day_counter=counter,
      displacement=0.01,
    )
    @models.BlackCalibrationHelper::set_pricing_engine(helper, Some(engine))
    let model = helper.model_value()
    assert_true(model > market)
    assert_eq(helper.black_price(0.30), model)
    assert_eq(helper.model_value(), model)
    @models.BlackCalibrationHelper::set_pricing_engine(helper, None)
    assert_eq(helper.black_price(0.20), market)
    assert_true(
      (Ok(helper.model_value()) catch { error => Err(error) })
      is Err(@base.QlError::Requirement("null pricing engine")),
    )
    let times = [-1.0]
    helper.add_times_to(times)
    assert_eq(times.length(), 7)
    assert_eq(times[0], -1.0)
    assert_true(times[1] > 0.0)
  })
}
