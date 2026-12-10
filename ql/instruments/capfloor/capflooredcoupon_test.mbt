// Ported from QuantLib v1.44 test-suite/capflooredcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2008 StatPro Italia srl

///|
fn zero_fixed_leg(
  schedule : @schedules.Schedule,
) -> @core.Leg raise @base.QlError {
  @core.FixedRateLeg::new(schedule)
  .with_notionals(Array::make(20, 100.0))
  .with_coupon_rates(
    Array::make(20, 0.0),
    @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter(),
  )
  .build()
}

///|
fn capped_or_floored_leg(
  fixture : CapFloorFixture,
  schedule : @schedules.Schedule,
  caps : Array[Double],
  floors : Array[Double],
  gearing : Double,
  spread : Double,
) -> @core.Leg raise @base.QlError {
  let leg = fixture
    .leg_builder(schedule)
    .with_notionals(Array::make(20, 100.0))
    .with_gearings(Array::make(20, gearing))
    .with_spreads(Array::make(20, spread))
    .with_caps(caps)
    .with_floors(floors)
    .build()
  let vol : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  vol.link_to(
    Some(
      @optionlet.ConstantOptionletVolatility::with_settlement_days(
        0,
        fixture.calendar,
        @time.Following,
        0.20,
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
  )
  @coupons.setCouponPricer(
    leg,
    @coupons.BlackIborCouponPricer::new(volatility=vol),
  )
  leg
}

///|
fn coupon_swap_npv(
  fixed : @core.Leg,
  floating : @core.Leg,
  engine : @swapbase.DiscountingSwapEngine,
) -> Double raise {
  let swap = @swapbase.SwapBase::new(fixed, floating)
  @swapbase.set_swap_pricing_engine(swap, engine)
  @valuation.Instrument::npv(swap)
}

///|
test "capflooredcoupon.cpp::testLargeRates" {
  @observe.with_saved_settings(() => {
    let fixture = CapFloorFixture::new(capfloor_test_date(), annual=true)
    let schedule = fixture.schedule(20)
    let fixed = zero_fixed_leg(schedule)
    let floating = fixture
      .leg_builder(schedule)
      .with_notionals(Array::make(20, 100.0))
      .build()
    let collared = capped_or_floored_leg(
      fixture,
      schedule,
      Array::make(20, 100.0),
      Array::make(20, 0.0),
      1.0,
      0.0,
    )
    let engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve=fixture.curve,
    )
    @testkit.assert_golden(
      coupon_swap_npv(fixed, floating, engine),
      coupon_swap_npv(fixed, collared, engine),
      atol=1.0e-10,
      rtol=0.0,
    )
  })
}

///|
test "capflooredcoupon.cpp::testDecomposition" {
  @observe.with_saved_settings(() => {
    let fixture = CapFloorFixture::new(capfloor_test_date(), annual=true)
    let schedule = fixture.schedule(20)
    let fixed = zero_fixed_leg(schedule)
    let unit_leg = fixture
      .leg_builder(schedule)
      .with_notionals(Array::make(20, 100.0))
      .build()
    let swap_engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve=fixture.curve,
    )
    let capfloor_engine = fixture.engine(0.20)
    let cap_strike = 0.10
    let floor_strike = 0.05
    let caps = Array::make(20, cap_strike)
    let floors = Array::make(20, floor_strike)
    for (gearing, spread) in [(1.0, 0.0), (0.5, 0.002), (-1.5, 0.12)] {
      let floating = fixture
        .leg_builder(schedule)
        .with_notionals(Array::make(20, 100.0))
        .with_gearings(Array::make(20, gearing))
        .with_spreads(Array::make(20, spread))
        .build()
      let vanilla_npv = coupon_swap_npv(fixed, floating, swap_engine)
      let capped = capped_or_floored_leg(
        fixture,
        schedule,
        caps,
        [],
        gearing,
        spread,
      )
      let floored = capped_or_floored_leg(
        fixture,
        schedule,
        [],
        floors,
        gearing,
        spread,
      )
      let collared = capped_or_floored_leg(
        fixture, schedule, caps, floors, gearing, spread,
      )
      let (cap_adjustment, floor_adjustment, collar_adjustment) = if gearing >
        0.0 {
        let cap = priced_cap(floating, cap_strike, capfloor_engine)
        let floor = priced_floor(floating, floor_strike, capfloor_engine)
        let collar = @capfloor.Collar::new(floating, [cap_strike], [
          floor_strike,
        ])
        collar.set_pricing_engine(capfloor_engine)
        (
          -@valuation.Instrument::npv(cap),
          @valuation.Instrument::npv(floor),
          -@valuation.Instrument::npv(collar),
        )
      } else {
        let effective_cap = (floor_strike - spread) / gearing
        let effective_floor = (cap_strike - spread) / gearing
        let floor = priced_floor(unit_leg, effective_floor, capfloor_engine)
        let cap = priced_cap(unit_leg, effective_cap, capfloor_engine)
        let collar = @capfloor.Collar::new(unit_leg, [effective_cap], [
          effective_floor,
        ])
        collar.set_pricing_engine(capfloor_engine)
        (
          gearing * @valuation.Instrument::npv(floor),
          -gearing * @valuation.Instrument::npv(cap),
          -gearing * @valuation.Instrument::npv(collar),
        )
      }
      @testkit.assert_golden(
        coupon_swap_npv(fixed, capped, swap_engine),
        vanilla_npv + cap_adjustment,
        atol=1.0e-12,
        rtol=0.0,
      )
      @testkit.assert_golden(
        coupon_swap_npv(fixed, floored, swap_engine),
        vanilla_npv + floor_adjustment,
        atol=1.0e-12,
        rtol=0.0,
      )
      @testkit.assert_golden(
        coupon_swap_npv(fixed, collared, swap_engine),
        vanilla_npv + collar_adjustment,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}
