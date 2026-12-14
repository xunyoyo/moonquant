///|
fn gaussian_smile_inputs(
  today : @time.Date,
  calendar : @time.Calendar,
  day_counter : @time.DayCounter,
) -> (&@gaussian.Gaussian1dModel, @indexes.IborIndex) raise {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.03, day_counter,
  )
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  let model : &@gaussian.Gaussian1dModel = @gaussian.Gsr::new(
    handle,
    [],
    [0.01],
    0.03,
  )
  let index = @indexes.IborIndex::new(
    "SmileIbor",
    @time.Period::new(6, @time.Months),
    0,
    @currencies.eur_currency(),
    calendar,
    @time.ModifiedFollowing,
    false,
    day_counter,
    forwarding=handle,
  )
  (model, index)
}

///|
test "Gaussian swaption smile prices through the SmileSection interface" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    let fixing = @time.Date::new(2026, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let (model, ibor_index) = gaussian_smile_inputs(today, calendar, dc)
    let tenor = @time.Period::new(5, @time.Years)
    let index : &@coupons.SwapIndex = @coupons.SwapIndexBase::new(
      "SmileSwap",
      tenor,
      0,
      @currencies.eur_currency(),
      calendar,
      @time.Period::new(1, @time.Years),
      @time.ModifiedFollowing,
      dc,
      ibor_index,
    )
    let section = @swaption_gaussian.Gaussian1dSmileSection::new_with_swap_index(
      fixing, index, model, dc,
    )
    let smile : &@volatility.SmileSection = section
    assert_eq(smile.exercise_date(), Some(fixing))
    assert_eq(smile.reference_date(), today)
    assert_eq(section.min_strike(), 0.0)
    assert_eq(section.max_strike(), @base.QL_MAX_REAL)
    let atm = model.swap_rate(fixing, tenor, swap_index=index)
    assert_eq(section.atm_level(), atm)
    assert_eq(smile.atm_level(), atm)
    let call = smile.option_price(atm)
    let put = smile.option_price(atm, option_type=@volatility.Put)
    assert_true(call > 0.0 && put > 0.0)
    assert_eq(section.option_price(atm, discount=0.75), call * 0.75)
    @testkit.assert_golden(put, call, atol=1.0e-7, rtol=0.0)
    let vol = smile.volatility(atm)
    assert_true(vol > 0.0)
    @testkit.assert_golden(
      @formulas.black_formula(@valuation.Call, atm, atm, vol),
      call,
      atol=1.0e-8,
      rtol=0.0,
    )
    assert_eq(smile.volatility(-0.01), 0.0)

    let engine = @swaption_gaussian1d.Gaussian1dSwaptionEngine::new(
      model,
      integration_points=16,
      std_devs=3.0,
      extrapolate_payoff=false,
    )
    let custom_section = @swaption_gaussian.Gaussian1dSmileSection::new_with_swap_index(
      fixing,
      index,
      model,
      dc,
      swaption_engine=engine,
    )
    let engine_ref : &@rates_options.SwaptionEngine = engine
    let swaption = @builders.MakeSwaption::new_with_fixing_date(
        index,
        fixing,
        strike=atm,
      )
      .with_pricing_engine(Some(engine_ref))
      .build()
    let annuity = model.swap_annuity(fixing, tenor, swap_index=index)
    let expected = @valuation.Instrument::npv(swaption) / annuity
    let custom_price = custom_section.option_price(atm)
    assert_eq(custom_price, expected)
    assert_true((custom_price - call).abs() > 1.0e-8)
  })
}

///|
test "Gaussian Ibor smile preserves the QuantLib cap builder ATM error" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    let fixing = @time.Date::new(2026, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let (model, index) = gaussian_smile_inputs(today, calendar, dc)
    let engine = @capfloor_models.Gaussian1dCapFloorEngine::new(model)
    for cap_engine in [None, Some(engine)] {
      let result = Ok(
        @swaption_gaussian.Gaussian1dSmileSection::new_with_ibor_index(
          fixing,
          index,
          model,
          dc,
          cap_engine?,
        ),
      ) catch {
        error => Err(error)
      }
      guard result is Err(@base.QlError::Failure(message)) else {
        fail("expected the MakeCapFloor ATM error")
      }
      assert_eq(
        message, "cannot calculate ATM without a BlackCapFloorEngine or BachelierCapFloorEngine",
      )
    }
  })
}
