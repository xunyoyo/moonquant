///|
fn cap_floor_test_curve(
  reference_date : @time.Date,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let dc = @daycounters.Actual360::new().to_day_counter()
  handle.link_to(Some(@yield.FlatForward::with_rate(reference_date, rate, dc)))
  handle
}

///|
fn cap_floor_test_index(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  @indexes.IborIndex::new(
    "CapFloorBuilderTestIbor",
    @time.Period::new(3, @time.Months),
    0,
    @currencies.eur_currency(),
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @time.ModifiedFollowing,
    false,
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
}

///|
test "MakeCapFloor applies first-caplet and final-optionlet selection" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let builder = @builders.MakeCapFloor::new(
        @capfloor.Cap,
        @time.Period::new(1, @time.Years),
        cap_floor_test_index(),
      )
      .with_strike(0.04)
      .with_nominal(100.0)
    let spot_cap : @builders.CapFloor = builder.build()
    assert_eq(spot_cap.floatingLeg().length(), 3)
    assert_eq(spot_cap.startDate(), @time.Date::new(2025, 4, 2))
    assert_true(@valuation.Instrument::pricing_engine(spot_cap) is None)

    let forward_cap = builder
      .with_forward_start(@time.Period::new(3, @time.Months))
      .build()
    assert_eq(forward_cap.floatingLeg().length(), 4)
    assert_eq(forward_cap.startDate(), @time.Date::new(2025, 4, 2))
    let optionlet = builder
      .with_effective_date(today, false)
      .with_forward_start(@time.Period::new(0, @time.Weeks))
      .as_optionlet()
      .build()
    assert_eq(optionlet.floatingLeg().length(), 1)
    assert_eq(optionlet.startDate(), @time.Date::new(2025, 10, 2))
    assert_eq(optionlet.maturityDate(), @time.Date::new(2026, 1, 2))
    assert_eq(optionlet.capRates(), [0.04])
    guard optionlet.lastFloatingRateCoupon() is Some(coupon) else {
      fail("expected a floating rate coupon")
    }
    assert_eq(@core.Coupon::nominal(coupon), 100.0)
    let full_leg = builder
      .with_effective_date(today, false)
      .as_optionlet(flag=false)
      .build()
    assert_eq(full_leg.floatingLeg().length(), 4)
    assert_eq(full_leg.startDate(), today)
  })
}

///|
test "MakeCapFloor computes ATM strikes from either engine's discount curve" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let forwarding = cap_floor_test_curve(today, 0.05)
    let discount_reference = @time.Date::new(2025, 10, 2)
    let black_curve = cap_floor_test_curve(discount_reference, 0.02)
    let bachelier_curve = cap_floor_test_curve(discount_reference, 0.10)
    let black : &@capfloor.CapFloorEngine = @capfloor.BlackCapFloorEngine::with_volatility(
      black_curve, 0.20,
    )
    let bachelier : &@capfloor.CapFloorEngine = @capfloor.BachelierCapFloorEngine::with_volatility(
      bachelier_curve, 0.01,
    )
    let builder = @builders.MakeCapFloor::new(
      @capfloor.Floor,
      @time.Period::new(2, @time.Years),
      cap_floor_test_index(forwarding~),
    ).with_effective_date(@time.Date::new(2025, 4, 2), true)
    let black_floor = builder.with_pricing_engine(Some(black)).build()
    let bachelier_floor = builder.with_pricing_engine(Some(bachelier)).build()
    for
      (floor, handle) in [
        (black_floor, black_curve),
        (bachelier_floor, bachelier_curve),
      ] {
      let expected_strike = @core.CashFlows::atmRate(
        floor.floatingLeg(),
        handle.get(),
        include_settlement_date_flows=Some(false),
        settlement_date=discount_reference,
      )
      assert_eq(floor.floorRates()[0], expected_strike)
      assert_true(@valuation.Instrument::npv(floor) > 0.0)
    }
    assert_true(black_floor.floorRates()[0] != bachelier_floor.floorRates()[0])
  })
}

///|
struct UnsupportedAtmEngine {
  core : @valuation.GenericEngine[
    @capfloor.CapFloorArguments,
    @valuation.InstrumentResults,
  ]
}

///|
impl @observe.Observable for UnsupportedAtmEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for UnsupportedAtmEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for UnsupportedAtmEngine with fn calculate(
  self,
) {
  self.core.get_results().set_values(value=1.0)
}

///|
impl @capfloor.CapFloorEngine for UnsupportedAtmEngine with fn core(self) {
  self.core
}

///|
test "MakeCapFloor requires a supported engine only for ATM strikes" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let index = cap_floor_test_index(
      forwarding=cap_floor_test_curve(today, 0.05),
    )
    let unsupported : &@capfloor.CapFloorEngine = UnsupportedAtmEngine::{
      core: @valuation.GenericEngine::new(
        @capfloor.CapFloorArguments::new(),
        @valuation.InstrumentResults::new(),
      ),
    }
    let builder = @builders.MakeCapFloor::new(
      @capfloor.Cap,
      @time.Period::new(1, @time.Years),
      index,
    ).with_effective_date(@time.Date::new(2025, 4, 2), false)
    for engine in [None, Some(unsupported)] {
      let result = Ok(builder.with_pricing_engine(engine).build()) catch {
        error => Err(error)
      }
      guard result is Err(@base.Failure(message)) else {
        fail("expected a failure for an ATM strike without a supported engine")
      }
      assert_eq(
        message, "cannot calculate ATM without a BlackCapFloorEngine or BachelierCapFloorEngine",
      )
    }
    let cap = builder
      .with_pricing_engine(Some(unsupported))
      .with_strike(0.04)
      .build()
    assert_eq(cap.capRates()[0], 0.04)
    assert_eq(@valuation.Instrument::npv(cap), 1.0)
  })
}
