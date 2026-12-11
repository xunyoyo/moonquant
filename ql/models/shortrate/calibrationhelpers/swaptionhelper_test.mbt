// Ported from QuantLib v1.44 test-suite/shortratemodels.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2006 Chiara Fornarola
// Copyright (C) 2005 StatPro Italia srl
// Copyright (C) 2013 Peter Caspers

///|
fn swaption_helper_fixture() -> (
  @observe.Handle[&@yield.YieldTermStructure],
  @calibrationhelpers.SwaptionHelper,
) raise @base.QlError {
  let today = @time.Date::new(2025, 6, 16)
  @observe.Settings::set(evaluation_date=Some(today))
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.03, day_counter)))
  let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
  let helper = @calibrationhelpers.SwaptionHelper::new(
    @time.Period::new(1, @time.Years),
    @time.Period::new(5, @time.Years),
    @quotes.make_quote_handle(0.20),
    index,
    @time.Period::new(1, @time.Years),
    day_counter,
    @daycounters.Actual360::new().to_day_counter(),
    curve,
  )
  (curve, helper)
}

///|
fn check_model_value(
  helper : @calibrationhelpers.SwaptionHelper,
  engine : &@rates_options.SwaptionEngine,
) -> Unit raise {
  let swaption = helper.swaption()
  let reference = @rates_options.Swaption::new(
    swaption.underlying(),
    swaption.exercise(),
  )
  reference.set_pricing_engine(engine)
  let expected = @valuation.Instrument::npv(reference)
  assert_true(expected > 0.0)
  @models.BlackCalibrationHelper::set_pricing_engine(helper, Some(engine))
  assert_eq(helper.model_value(), expected)
}

///|
test "swaption helper model value binds a Black engine" {
  @observe.with_saved_settings(fn() raise {
    let (curve, helper) = swaption_helper_fixture()
    let engine = @swaption_basic.BlackSwaptionEngine::with_constant_vol(
      curve,
      0.30,
      day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
    )
    check_model_value(helper, engine)
    let swaption = helper.swaption()
    let model_price = @valuation.Instrument::npv(swaption)
    assert_true(helper.black_price(0.10) < model_price)
    assert_eq(@valuation.Instrument::npv(swaption), model_price)
    @models.BlackCalibrationHelper::set_pricing_engine(helper, None)
    assert_true(
      (Ok(helper.model_value()) catch { error => Err(error) })
      is Err(@base.QlError::Requirement("null pricing engine")),
    )
    assert_true(@valuation.Instrument::pricing_engine(swaption) is None)
    let unrelated = @swapbase.DiscountingSwapEngine::new(discount_curve=curve)
    @models.BlackCalibrationHelper::set_pricing_engine(helper, Some(unrelated))
    assert_true(
      (Ok(helper.model_value()) catch { error => Err(error) })
      is Err(
        @base.QlError::Failure(
          "pricing engine type not supported for swaptions",
        ),
      ),
    )
  })
}

///|
test "swaption helper model value binds a tree engine" {
  @observe.with_saved_settings(fn() raise {
    let (curve, helper) = swaption_helper_fixture()
    let model = @onefactor.HullWhite::new(curve)
    let engine = @swaption_basic.TreeSwaptionEngine::new(model, 32)
    check_model_value(helper, engine)
  })
}

///|
test "swaption helper prices an overnight swaption with explicit dates" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 6, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = model_curve_handle(
      @yield.FlatForward::with_rate(today, 0.03, dc),
    )
    let index = @ibor.Eonia::new(forwarding=curve)
      .as_overnight_index()
      .as_ibor_index()
    let exercise = @time.Date::new(2025, 7, 16)
    let end = @time.Date::new(2025, 8, 18)
    let helper = @calibrationhelpers.SwaptionHelper::with_dates(
      exercise,
      end,
      @quotes.make_quote_handle(0.01),
      index,
      @time.Period::new(1, @time.Months),
      dc,
      dc,
      curve,
      volatility_type=@volatility.Normal,
    )
    let swaption = helper.swaption()
    assert_eq(@valuation.Exercise::last_date(swaption.exercise()), exercise)
    assert_eq(@swapbase.Swap::maturity_date(helper.underlying()), end)
    let market = @models.BlackCalibrationHelper::market_value(helper)
    assert_true(market > 0.0)
    assert_eq(helper.black_price(0.01), market)
    let times = [-1.0]
    helper.add_times_to(times)
    assert_eq(times[0], -1.0)
    assert_true(times.contains(dc.year_fraction(today, exercise)))
  })
}
