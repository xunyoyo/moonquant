// Ported from QuantLib v1.44 test-suite/inflationcapflooredcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2004, 2005, 2006, 2007, 2008 StatPro Italia srl
// Copyright (C) 2009 Chris Kenyon

///|
fn capped_floored_yoy_leg(
  fixture : YoYCapFloorFixture,
  model : YoYCapFloorModel,
  length : Int32,
  caps : Array[Double],
  floors : Array[Double],
  volatility : Double,
  gearing : Double,
  spread : Double,
) -> Array[&@core.CashFlow] raise @base.QlError {
  let vol = fixture.vol_handle(Value(volatility))
  let nominal = fixture.nominal
  let pricer : &@inflation_cashflows.InflationCouponPricer = match model {
    Black =>
      @inflation_cashflows.BlackYoYInflationCouponPricer::new(
        volatility=vol,
        nominal_term_structure=nominal,
      )
      as &@inflation_cashflows.InflationCouponPricer
    DisplacedBlack =>
      @inflation_cashflows.UnitDisplacedBlackYoYInflationCouponPricer::new(
        volatility=vol,
        nominal_term_structure=nominal,
      )
      as &@inflation_cashflows.InflationCouponPricer
    Bachelier =>
      @inflation_cashflows.BachelierYoYInflationCouponPricer::new(
        volatility=vol,
        nominal_term_structure=nominal,
      )
      as &@inflation_cashflows.InflationCouponPricer
  }
  let leg = fixture
    .leg_builder(length)
    .withGearingsArray(Array::make(length, gearing))
    .withSpreadsArray(Array::make(length, spread))
    .withCapsArray(caps)
    .withFloorsArray(floors)
    .build()
  @inflation_cashflows.setCouponPricer(leg, pricer)
  leg
}

///|
test "inflationcapflooredcoupon.cpp::testDecomposition" {
  with_inflation_test_settings(() => {
    let fixture = yoy_cap_floor_fixture()
    let length = 7
    let volatility = 0.01
    let cap_strike = 0.10
    let floor_strike = 0.05
    let fixed_end = fixture.calendar.advance(
      fixture.today,
      length,
      @time.Years,
      convention=@time.ModifiedFollowing,
    )
    let fixed_schedule = @schedules.Schedule::new(
      fixture.today,
      fixed_end,
      years(1),
      fixture.calendar,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      @time.Forward,
      false,
    )
    let fixed_leg = @core.FixedRateLeg::new(fixed_schedule)
      .with_notional(1000000.0)
      .with_coupon_rates(Array::make(length, 0.0), fixture.dc)
      .build()
    let engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve=fixture.nominal,
    )
    let swap_npv = (leg : Array[&@core.CashFlow]) => {
      let swap = @swapbase.SwapBase::new(fixed_leg, leg)
      @swapbase.set_swap_pricing_engine(swap, engine)
      @valuation.Instrument::npv(swap)
    }
    let plain = fixture
      .leg_builder(length)
      .withGearingsArray(Array::make(length, 1.0))
      .withSpreadsArray(Array::make(length, 0.0))
      .build()
    for (gearing, spread) in [(1.0, 0.0), (0.5, 0.002), (-1.5, 0.12)] {
      let leg = fixture
        .leg_builder(length)
        .withGearingsArray(Array::make(length, gearing))
        .withSpreadsArray(Array::make(length, spread))
        .build()
      let vanilla = swap_npv(leg)
      let caps = Array::make(length, cap_strike)
      let floors = Array::make(length, floor_strike)
      let capped = capped_floored_yoy_leg(
        fixture,
        Black,
        length,
        caps,
        [],
        volatility,
        gearing,
        spread,
      )
      let floored = capped_floored_yoy_leg(
        fixture,
        Black,
        length,
        [],
        floors,
        volatility,
        gearing,
        spread,
      )
      let collared = capped_floored_yoy_leg(
        fixture,
        Black,
        length,
        caps,
        floors,
        volatility,
        gearing,
        spread,
      )
      let (cap_adjustment, floor_adjustment, collar_adjustment) = if gearing >
        0.0 {
        let cap = yoy_option(
          @rates_options.Cap,
          leg,
          cap_strike,
          fixture.engine(Black, Value(volatility)),
        )
        let floor = yoy_option(
          @rates_options.Floor,
          leg,
          floor_strike,
          fixture.engine(Black, Value(volatility)),
        )
        let collar = @rates_options.YoYInflationCollar::new(leg, [cap_strike], [
          floor_strike,
        ])
        collar.set_pricing_engine(fixture.engine(Black, Value(volatility)))
        (
          -@valuation.Instrument::npv(cap),
          @valuation.Instrument::npv(floor),
          -@valuation.Instrument::npv(collar),
        )
      } else {
        let cap_as_floor = (cap_strike - spread) / gearing
        let floor_as_cap = (floor_strike - spread) / gearing
        let floor = yoy_option(
          @rates_options.Floor,
          plain,
          cap_as_floor,
          fixture.engine(Black, Value(volatility)),
        )
        let cap = yoy_option(
          @rates_options.Cap,
          plain,
          floor_as_cap,
          fixture.engine(Black, Value(volatility)),
        )
        let collar = @rates_options.YoYInflationCollar::new(
          plain,
          [floor_as_cap],
          [cap_as_floor],
        )
        collar.set_pricing_engine(fixture.engine(Black, Value(volatility)))
        (
          gearing * @valuation.Instrument::npv(floor),
          -gearing * @valuation.Instrument::npv(cap),
          -gearing * @valuation.Instrument::npv(collar),
        )
      }
      @testkit.assert_golden(
        swap_npv(capped),
        vanilla + cap_adjustment,
        atol=1.0e-10,
        rtol=0.0,
      )
      @testkit.assert_golden(
        swap_npv(floored),
        vanilla + floor_adjustment,
        atol=1.0e-10,
        rtol=0.0,
      )
      @testkit.assert_golden(
        swap_npv(collared),
        vanilla + collar_adjustment,
        atol=1.0e-10,
        rtol=0.0,
      )
    }
  })
}

///|
test "inflationcapflooredcoupon.cpp::testInstrumentEquality" {
  with_inflation_test_settings(() => {
    let fixture = yoy_cap_floor_fixture()
    for model in [Black, DisplacedBlack, Bachelier] {
      for length in [1, 2, 3, 5, 7, 10, 15, 20] {
        let leg = fixture.leg_builder(length).build()
        let swap_price = @valuation.Instrument::npv(
          yoy_cap_floor_swap(fixture, length, 0.0),
        )
        for strike in [0.01, 0.025, 0.029, 0.03, 0.031, 0.035, 0.07] {
          for vol in [0.001, 0.005, 0.010, 0.015, 0.020] {
            let cap = yoy_option(
              @rates_options.Cap,
              leg,
              strike,
              fixture.engine(model, Value(vol)),
            )
            let floor = yoy_option(
              @rates_options.Floor,
              leg,
              strike,
              fixture.engine(model, Value(vol)),
            )
            let capped_leg = capped_floored_yoy_leg(
              fixture,
              model,
              length,
              Array::make(length, strike),
              [],
              vol,
              1.0,
              0.0,
            )
            let floored_leg = capped_floored_yoy_leg(
              fixture,
              model,
              length,
              [],
              Array::make(length, strike),
              vol,
              1.0,
              0.0,
            )
            let discount = fixture.nominal.get()
            let capped = @core.CashFlows::npv(
              capped_leg,
              discount,
              include_settlement_date_flows=Some(false),
            )
            let floored = @core.CashFlows::npv(
              floored_leg,
              discount,
              include_settlement_date_flows=Some(false),
            )
            @testkit.assert_golden(
              capped,
              swap_price - @valuation.Instrument::npv(cap),
              atol=1.0e-6,
              rtol=0.0,
            )
            @testkit.assert_golden(
              floored,
              swap_price + @valuation.Instrument::npv(floor),
              atol=1.0e-6,
              rtol=0.0,
            )
          }
        }
      }
    }
  })
}
