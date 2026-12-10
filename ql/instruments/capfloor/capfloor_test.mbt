// Ported from QuantLib v1.44 test-suite/capfloor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2004, 2005, 2006, 2007, 2008 StatPro Italia srl
// Copyright (C) 2019 Wojciech Ślusarski

///|
priv struct CapFloorFixture {
  settlement : @time.Date
  calendar : @time.Calendar
  tenor : @time.Period
  index : @indexes.IborIndex
  curve : @observe.Handle[&@yield.YieldTermStructure]
  day_counter : @time.DayCounter
}

///|
fn CapFloorFixture::new(
  today : @time.Date,
  annual? : Bool,
  cached? : Bool,
) -> Self raise @base.QlError {
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  let tenor = if annual.unwrap_or(false) {
    @time.Period::new(1, @time.Years)
  } else {
    @time.Period::new(6, @time.Months)
  }
  let index = @ibor.Euribor::new(tenor, forwarding=curve).as_ibor_index()
  let calendar = @curvebase.Index::fixing_calendar(index)
  let today = if annual.unwrap_or(false) {
    calendar.adjust(today)
  } else {
    today
  }
  @observe.Settings::set(evaluation_date=Some(today))
  let settlement = if cached.unwrap_or(false) {
    @time.Date::new(2002, 3, 18)
  } else {
    calendar.advance(today, 2, @time.Days)
  }
  let curve_counter = if cached.unwrap_or(false) {
    @daycounters.Actual360::new().to_day_counter()
  } else {
    @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
  }
  curve.link_to(
    Some(@yield.FlatForward::with_rate(settlement, 0.05, curve_counter)),
  )
  let day_counter = @indexes.InterestRateIndex::day_counter(index)
  { settlement, calendar, tenor, index, curve, day_counter, }
}

///|
fn CapFloorFixture::schedule(
  self : Self,
  years : Int32,
) -> @schedules.Schedule raise @base.QlError {
  let maturity = self.calendar.advance(
    self.settlement,
    years,
    @time.Years,
    convention=@time.ModifiedFollowing,
  )
  @schedules.Schedule::new(
    self.settlement,
    maturity,
    self.tenor,
    self.calendar,
    @time.ModifiedFollowing,
    @time.ModifiedFollowing,
    @time.Forward,
    false,
  )
}

///|
fn CapFloorFixture::leg_builder(
  self : Self,
  schedule : @schedules.Schedule,
) -> @coupons.IborLeg {
  @coupons.IborLeg::new(schedule, self.index)
  .with_notional(100.0)
  .with_payment_day_counter(self.day_counter)
  .with_payment_adjustment(@time.ModifiedFollowing)
  .with_fixing_days(2)
}

///|
fn CapFloorFixture::engine(
  self : Self,
  vol : Double,
  normal~ : Bool = false,
) -> &@capfloor.CapFloorEngine raise @base.QlError {
  let quote = @quotes.make_quote_handle(vol)
  if normal {
    let engine : &@capfloor.CapFloorEngine = @capfloor.BachelierCapFloorEngine::with_quote(
      self.curve,
      quote,
    )
    engine
  } else {
    let engine : &@capfloor.CapFloorEngine = @capfloor.BlackCapFloorEngine::with_quote(
      self.curve,
      quote,
    )
    engine
  }
}

///|
fn priced_cap(
  leg : @core.Leg,
  strike : Double,
  engine : &@capfloor.CapFloorEngine,
) -> @capfloor.Cap raise @base.QlError {
  let cap = @capfloor.Cap::new(leg, [strike])
  cap.set_pricing_engine(engine)
  cap
}

///|
fn priced_floor(
  leg : @core.Leg,
  strike : Double,
  engine : &@capfloor.CapFloorEngine,
) -> @capfloor.Floor raise @base.QlError {
  let floor = @capfloor.Floor::new(leg, [strike])
  floor.set_pricing_engine(engine)
  floor
}

///|
fn priced_capfloor(
  kind : @capfloor.CapFloorType,
  leg : @core.Leg,
  strike : Double,
  engine : &@capfloor.CapFloorEngine,
) -> @capfloor.CapFloor raise @base.QlError {
  match kind {
    Cap => priced_cap(leg, strike, engine).instrument()
    Floor => priced_floor(leg, strike, engine).instrument()
    Collar => @base.ql_fail("unknown cap/floor type")
  }
}

///|
fn capfloor_vector(
  instrument : &@valuation.Instrument,
  key : String,
) -> Array[Double] raise {
  guard @valuation.Instrument::result(instrument, key)
    is @valuation.Vector(values) else {
    fail("expected vector result for \{key}")
  }
  values
}

///|
fn capfloor_test_date() -> @time.Date raise @base.QlError {
  @time.Date::new(2024, 9, 16)
}

///|
let capfloor_lengths : Array[Int32] = [1, 2, 3, 5, 7, 10, 15, 20]

///|
let capfloor_vols : Array[Double] = [0.01, 0.05, 0.10, 0.15, 0.20]

///|
let capfloor_strikes : Array[Double] = [0.03, 0.04, 0.05, 0.06, 0.07]

///|
test "capfloor.cpp::testVega" {
  @observe.with_saved_settings(() => {
    let fixture = CapFloorFixture::new(capfloor_test_date())
    let shift = 1.0e-8
    for length in [1, 2, 3, 4, 5, 6, 7, 10, 15, 20, 30] {
      let leg = fixture.leg_builder(fixture.schedule(length)).build()
      for vol in capfloor_vols {
        let central = fixture.engine(vol)
        let up = fixture.engine(vol + shift)
        let down = fixture.engine(vol - shift)
        for strike in [0.01, 0.02, 0.03, 0.04, 0.05, 0.06, 0.07, 0.08, 0.09] {
          for
            kind in [@capfloor.CapFloorType::Cap, @capfloor.CapFloorType::Floor] {
            let instrument = priced_capfloor(kind, leg, strike, central)
            let upper = priced_capfloor(kind, leg, strike, up)
            let lower = priced_capfloor(kind, leg, strike, down)
            let numerical = (
                @valuation.Instrument::npv(upper) -
                @valuation.Instrument::npv(lower)
              ) /
              (2.0 * shift)
            if numerical > 1.0e-4 {
              guard @valuation.Instrument::result(instrument, "vega")
                is @valuation.Real(analytical) else {
                fail("missing analytical vega")
              }
              @testkit.assert_golden(
                analytical,
                numerical,
                atol=0.0,
                rtol=0.005,
              )
            }
          }
        }
      }
    }
  })
}

///|
test "capfloor.cpp::testStrikeDependency" {
  @observe.with_saved_settings(() => {
    let fixture = CapFloorFixture::new(capfloor_test_date())
    for length in capfloor_lengths {
      let leg = fixture.leg_builder(fixture.schedule(length)).build()
      for vol in capfloor_vols {
        let engine = fixture.engine(vol)
        let cap_values = []
        let floor_values = []
        for strike in capfloor_strikes {
          let cap = priced_cap(leg, strike, engine)
          let floor = priced_floor(leg, strike, engine)
          cap_values.push(@valuation.Instrument::npv(cap))
          floor_values.push(@valuation.Instrument::npv(floor))
        }
        for i in 1..<cap_values.length() {
          assert_true(cap_values[i - 1] >= cap_values[i])
          assert_true(floor_values[i - 1] <= floor_values[i])
        }
      }
    }
  })
}

///|
test "capfloor.cpp::testConsistency" {
  @observe.with_saved_settings(() => {
    let fixture = CapFloorFixture::new(capfloor_test_date())
    for length in capfloor_lengths {
      let leg = fixture.leg_builder(fixture.schedule(length)).build()
      for cap_rate in capfloor_strikes {
        for floor_rate in capfloor_strikes {
          for vol in capfloor_vols {
            let engine = fixture.engine(vol)
            let cap = priced_cap(leg, cap_rate, engine)
            let floor = priced_floor(leg, floor_rate, engine)
            let collar = @capfloor.Collar::new(leg, [cap_rate], [floor_rate])
            collar.set_pricing_engine(engine)
            @testkit.assert_golden(
              @valuation.Instrument::npv(cap) -
              @valuation.Instrument::npv(floor),
              @valuation.Instrument::npv(collar),
              atol=1.0e-10,
              rtol=0.0,
            )
            // Exercise the three optionlet sums on the passing path too.
            for
              instrument in [
                cap.instrument(),
                floor.instrument(),
                collar.instrument(),
              ] {
              let mut optionlet_sum = 0.0
              for i in 0..<(length * 2) {
                let optionlet = instrument.optionlet(i)
                optionlet.set_pricing_engine(engine)
                optionlet_sum += @valuation.Instrument::npv(optionlet)
              }
              @testkit.assert_golden(
                optionlet_sum,
                @valuation.Instrument::npv(instrument),
                atol=1.0e-10,
                rtol=0.0,
              )
            }
          }
        }
      }
    }
  })
}

///|
fn CapFloorFixture::swap_npv(
  self : Self,
  schedule : @schedules.Schedule,
  strike : Double,
) -> Double raise {
  let swap = @coupons.VanillaSwap::new(
    @swapbase.Payer,
    100.0,
    schedule,
    strike,
    self.day_counter,
    schedule,
    self.index,
    0.0,
    self.day_counter,
  )
  @swapbase.set_swap_pricing_engine(
    swap,
    @swapbase.DiscountingSwapEngine::new(discount_curve=self.curve),
  )
  @valuation.Instrument::npv(swap)
}

///|
test "capfloor.cpp::testParity" {
  @observe.with_saved_settings(() => {
    let fixture = CapFloorFixture::new(capfloor_test_date())
    for length in capfloor_lengths {
      let schedule = fixture.schedule(length)
      let leg = fixture.leg_builder(schedule).build()
      for strike in [0.0, 0.03, 0.04, 0.05, 0.06, 0.07] {
        for vol in capfloor_vols {
          let engine = fixture.engine(vol)
          let cap = priced_cap(leg, strike, engine)
          let floor = priced_floor(leg, strike, engine)
          @testkit.assert_golden(
            @valuation.Instrument::npv(cap) - @valuation.Instrument::npv(floor),
            fixture.swap_npv(schedule, strike),
            atol=1.0e-10,
            rtol=0.0,
          )
        }
      }
    }
  })
}

///|
test "capfloor.cpp::testATMRate" {
  @observe.with_saved_settings(() => {
    let fixture = CapFloorFixture::new(capfloor_test_date())
    for length in capfloor_lengths {
      let schedule = fixture.schedule(length)
      let leg = fixture.leg_builder(schedule).build()
      for strike in [0.0, 0.03, 0.04, 0.05, 0.06, 0.07] {
        for vol in capfloor_vols {
          let engine = fixture.engine(vol)
          let cap = priced_cap(leg, strike, engine)
          let floor = priced_floor(leg, strike, engine)
          let cap_atm = cap.atmRate(fixture.curve.get())
          let floor_atm = floor.atmRate(fixture.curve.get())
          assert_true((floor_atm - cap_atm).abs() < 1.0e-10)
          assert_true(fixture.swap_npv(schedule, floor_atm).abs() < 1.0e-10)
        }
      }
    }
  })
}

///|
test "capfloor.cpp::testImpliedVolatility" {
  @observe.with_saved_settings(() => {
    let fixture = CapFloorFixture::new(capfloor_test_date())
    let tolerance = 1.0e-8
    let dc = @daycounters.Actual360::new().to_day_counter()
    for length in [1, 5, 10] {
      let leg = fixture.leg_builder(fixture.schedule(length)).build()
      for kind in [@capfloor.CapFloorType::Cap, @capfloor.CapFloorType::Floor] {
        for strike in [0.02, 0.03, 0.04] {
          let instrument = priced_capfloor(
            kind,
            leg,
            strike,
            fixture.engine(0.0),
          )
          for rate in [0.02, 0.03, 0.04, 0.05, 0.06, 0.07] {
            fixture.curve.link_to(
              Some(@yield.FlatForward::with_rate(fixture.settlement, rate, dc)),
            )
            for vol in [0.01, 0.05, 0.10, 0.20, 0.30, 0.70, 0.90] {
              instrument.set_pricing_engine(fixture.engine(vol))
              let target = @valuation.Instrument::npv(instrument)
              let implied = instrument.impliedVolatility(
                target,
                fixture.curve,
                0.10,
                accuracy=tolerance,
                max_evaluations=100,
                min_vol=10.0e-7,
                max_vol=4.0,
                type_=@volatility.ShiftedLognormal,
                displacement=0.0,
              ) catch {
                error => {
                  instrument.set_pricing_engine(fixture.engine(0.0))
                  let zero_vol_npv = @valuation.Instrument::npv(instrument)
                  assert_true(
                    (target - zero_vol_npv).abs() < tolerance,
                    msg=error.message(),
                  )
                  continue
                }
              }
              if (implied - vol).abs() > tolerance {
                instrument.set_pricing_engine(fixture.engine(implied))
                @testkit.assert_golden(
                  @valuation.Instrument::npv(instrument),
                  target,
                  atol=tolerance,
                  rtol=0.0,
                )
              }
            }
          }
        }
      }
    }
  })
}

///|
fn check_cached_capfloor(optionlet_prices : Bool) -> Unit raise {
  let fixture = CapFloorFixture::new(@time.Date::new(2002, 3, 14), cached=true)
  let schedule = fixture.schedule(20)
  for at_par in [true, false] {
    let leg = fixture.leg_builder(schedule).with_at_par_coupons(at_par~).build()
    let engine = fixture.engine(0.20)
    let cap = priced_cap(leg, 0.07, engine)
    let floor = priced_floor(leg, 0.03, engine)
    let (cap_expected, floor_expected) = if at_par {
      (6.87570026732, 2.65812927959)
    } else {
      (6.87630307745, 2.65796764715)
    }
    if optionlet_prices {
      let caps = capfloor_vector(cap, "optionletsPrice")
      let floors = capfloor_vector(floor, "optionletsPrice")
      assert_eq(caps.length(), 40)
      @testkit.assert_golden(
        caps.fold(init=0.0, (sum, price) => sum + price),
        cap_expected,
        atol=1.0e-11,
        rtol=0.0,
      )
      @testkit.assert_golden(
        floors.fold(init=0.0, (sum, price) => sum + price),
        floor_expected,
        atol=1.0e-11,
        rtol=0.0,
      )
    } else {
      @testkit.assert_golden(
        @valuation.Instrument::npv(cap),
        cap_expected,
        atol=1.0e-11,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(floor),
        floor_expected,
        atol=1.0e-11,
        rtol=0.0,
      )
    }
  }
}

///|
test "capfloor.cpp::testCachedValue" {
  @observe.with_saved_settings(() => check_cached_capfloor(false))
}

///|
test "capfloor.cpp::testCachedValueFromOptionLets" {
  @observe.with_saved_settings(() => check_cached_capfloor(true))
}

///|
fn undiscounted_optionlets(
  instrument : &@valuation.Instrument,
) -> (Array[Double], Array[Double]) raise {
  let prices = capfloor_vector(instrument, "optionletsPrice")
  let discounts = capfloor_vector(instrument, "optionletsDiscountFactor")
  let forwards = capfloor_vector(instrument, "optionletsAtmForward")
  (Array::makei(prices.length(), i => prices[i] / discounts[i]), forwards)
}

///|
fn optionlet_accrual_factor(cashflow : &@core.CashFlow) -> Double raise {
  guard @coupons.as_floating_rate_coupon(cashflow) is Some(coupon) else {
    fail("expected floating coupon")
  }
  @core.Coupon::nominal(coupon) *
  @core.Coupon::accrual_period(coupon) *
  @coupons.FloatingRateCoupon::gearing(coupon)
}

///|
fn check_optionlet_deltas(normal : Bool) -> Unit raise {
  let fixture = CapFloorFixture::new(@time.Date::new(2002, 3, 14), cached=true)
  let base_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  base_curve.link_to(Some(fixture.curve.get()))
  let spread = @quotes.SimpleQuote::new(Some(0.0))
  fixture.curve.link_to(
    Some(
      @yield.ZeroSpreadedTermStructure::new(
        base_curve,
        @quotes.quote_handle(spread),
        compounding=@curvebase.Continuous,
      ),
    ),
  )
  let leg = fixture.leg_builder(fixture.schedule(20)).build()
  let engine = fixture.engine(if normal { 0.01 } else { 0.20 }, normal~)
  let cap = priced_cap(leg, 0.05, engine)
  let floor = priced_floor(leg, 0.05, engine)
  let cap_delta = capfloor_vector(cap, "optionletsDelta")
  let floor_delta = capfloor_vector(floor, "optionletsDelta")
  let eps = 1.0e-6
  spread.set_value(eps)
  let (cap_price_up, cap_forward_up) = undiscounted_optionlets(cap)
  let (floor_price_up, floor_forward_up) = undiscounted_optionlets(floor)
  spread.set_value(-eps)
  let (cap_price_down, cap_forward_down) = undiscounted_optionlets(cap)
  let (floor_price_down, floor_forward_down) = undiscounted_optionlets(floor)
  assert_eq(cap_delta.length(), cap.capRates().length())
  assert_eq(floor_delta.length(), floor.floorRates().length())
  let cap_leg = cap.floatingLeg()
  let floor_leg = floor.floatingLeg()
  assert_eq(cap_leg.length(), cap_delta.length())
  assert_eq(floor_leg.length(), floor_delta.length())
  for i in 0..<cap_delta.length() {
    let cap_fd = if i == 0 {
      0.0
    } else {
      (cap_price_up[i] - cap_price_down[i]) /
      (cap_forward_up[i] - cap_forward_down[i]) /
      optionlet_accrual_factor(cap_leg[i])
    }
    @testkit.assert_golden(cap_delta[i], cap_fd, atol=1.0e-6, rtol=0.0)
  }
  for i in 0..<floor_delta.length() {
    let floor_fd = (floor_price_up[i] - floor_price_down[i]) /
      (floor_forward_up[i] - floor_forward_down[i]) /
      optionlet_accrual_factor(floor_leg[i])
    @testkit.assert_golden(floor_delta[i], floor_fd, atol=1.0e-6, rtol=0.0)
  }
}

///|
test "capfloor.cpp::testOptionLetsDelta" {
  @observe.with_saved_settings(() => check_optionlet_deltas(false))
}

///|
test "capfloor.cpp::testBachelierOptionLetsDelta" {
  @observe.with_saved_settings(() => check_optionlet_deltas(true))
}

///|
test "moving the evaluation date past maturity invalidates cached cap/floor prices" {
  @observe.with_saved_settings(() => {
    let today = capfloor_test_date()
    let fixture = CapFloorFixture::new(today)
    let leg = fixture.leg_builder(fixture.schedule(1)).build()
    let engine = fixture.engine(0.20)
    let cap = priced_cap(leg, 0.03, engine)
    let floor = priced_floor(leg, 0.07, engine)
    let collar = @capfloor.Collar::new(leg, [0.03], [0.02])
    collar.set_pricing_engine(engine)
    let direct = @capfloor.CapFloor::with_strikes(
      @capfloor.CapFloorType::Cap,
      leg,
      [0.03],
    )
    direct.set_pricing_engine(engine)
    let optionlet = cap.optionlet(leg.length() - 1)
    optionlet.set_pricing_engine(engine)
    let instruments : Array[&@valuation.Instrument] = [
      direct, cap, floor, collar, optionlet,
    ]
    let prices : Array[Double] = []
    for instrument in instruments {
      let price = instrument.npv()
      assert_true(price > 0.0)
      assert_true(instrument.is_calculated())
      prices.push(price)
    }
    // An empty leg is expired and prices without an engine. Its only
    // observable dependency is the evaluation date registered at construction.
    let empty = @capfloor.Cap::new([], [0.03])
    assert_eq(@valuation.Instrument::npv(empty), 0.0)
    assert_true(@valuation.Instrument::is_calculated(empty))

    @observe.Settings::set(evaluation_date=Some(cap.maturityDate().add_days(1)))
    assert_false(@valuation.Instrument::is_calculated(empty))
    for instrument in instruments {
      assert_false(instrument.is_calculated())
      assert_eq(instrument.npv(), 0.0)
      assert_true(instrument.is_calculated())
    }
    @observe.Settings::set(evaluation_date=Some(today))
    for i, instrument in instruments {
      assert_false(instrument.is_calculated())
      assert_eq(instrument.npv(), prices[i])
    }
  })
}

///|
test "CapFloor concrete instruments expose inherited methods" {
  @observe.with_saved_settings(() => {
    let fixture = CapFloorFixture::new(capfloor_test_date())
    let schedule = fixture.schedule(1)
    let leg = fixture.leg_builder(schedule).build()
    let engine = fixture.engine(0.20)
    let cap = priced_cap(leg, 0.07, engine)
    let floor = priced_floor(leg, 0.03, engine)
    let collar = @capfloor.Collar::new(leg, [0.07], [0.03])
    collar.set_pricing_engine(engine)

    assert_true(cap.type_() == @capfloor.CapFloorType::Cap)
    assert_true(floor.type_() == @capfloor.CapFloorType::Floor)
    assert_true(collar.type_() == @capfloor.CapFloorType::Collar)
    let start = schedule.start_date()
    let maturity = schedule.end_date()
    assert_eq(cap.startDate(), start)
    assert_eq(floor.startDate(), start)
    assert_eq(collar.startDate(), start)
    assert_eq(cap.maturityDate(), maturity)
    assert_eq(floor.maturityDate(), maturity)
    assert_eq(collar.maturityDate(), maturity)
    let last_node = @observe.Observable::node(leg[leg.length() - 1])
    for
      last in [
        cap.lastFloatingRateCoupon(),
        floor.lastFloatingRateCoupon(),
        collar.lastFloatingRateCoupon(),
      ] {
      guard last is Some(coupon) else {
        fail("expected the last floating rate coupon")
      }
      assert_true(physical_equal(@observe.Observable::node(coupon), last_node))
    }

    let cap_args = @capfloor.CapFloorArguments::new()
    let floor_args = @capfloor.CapFloorArguments::new()
    let collar_args = @capfloor.CapFloorArguments::new()
    cap.setupArguments(cap_args)
    floor.setupArguments(floor_args)
    collar.setupArguments(collar_args)
    let unset : Double = @base.null()
    for
      (args, kind, cap_rate, floor_rate) in [
        (cap_args, @capfloor.CapFloorType::Cap, 0.07, unset),
        (floor_args, @capfloor.CapFloorType::Floor, unset, 0.03),
        (collar_args, @capfloor.CapFloorType::Collar, 0.07, 0.03),
      ] {
      args.validate()
      assert_true(args.type_ == Some(kind))
      assert_eq(args.start_dates[0], start)
      assert_eq(args.end_dates[leg.length() - 1], maturity)
      assert_eq(args.cap_rates, Array::make(leg.length(), cap_rate))
      assert_eq(args.floor_rates, Array::make(leg.length(), floor_rate))
    }

    assert_false(cap.isExpired())
    assert_false(floor.isExpired())
    assert_false(collar.isExpired())

    ignore(@valuation.Instrument::npv(cap))
    assert_true(@valuation.Instrument::is_calculated(cap))
    cap.deepUpdate()
    assert_false(@valuation.Instrument::is_calculated(cap))
    ignore(@valuation.Instrument::npv(floor))
    assert_true(@valuation.Instrument::is_calculated(floor))
    floor.deepUpdate()
    assert_false(@valuation.Instrument::is_calculated(floor))
    ignore(@valuation.Instrument::npv(collar))
    assert_true(@valuation.Instrument::is_calculated(collar))
    collar.deepUpdate()
    assert_false(@valuation.Instrument::is_calculated(collar))

    @observe.Settings::set(evaluation_date=Some(maturity.add_days(1)))
    assert_true(cap.isExpired())
    assert_true(floor.isExpired())
    assert_true(collar.isExpired())
  })
}
