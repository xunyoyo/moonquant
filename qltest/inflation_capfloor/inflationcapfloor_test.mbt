// Ported from QuantLib v1.44 test-suite/inflationcapfloor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2004, 2005, 2006, 2007, 2008 StatPro Italia srl
// Copyright (C) 2009 Chris Kenyon

///|
struct YoYCapFloorFixture {
  today : @time.Date
  calendar : @time.Calendar
  dc : @time.DayCounter
  observation_lag : @time.Period
  index : @inflation.YoYInflationIndex
  nominal : @observe.Handle[&@yield.YieldTermStructure]
  helpers : Array[&@termstructures.BootstrapHelper]
}

///|
fn yoy_cap_floor_fixture() -> YoYCapFloorFixture raise @base.QlError {
  let today = set_date(13, 8, 2007)
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.UnitedKingdom::new()),
  )
  let dc = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
  let rpi = @inflation_indexes.UKRPI::new().as_zero_inflation_index()
  let schedule = @schedules.MakeSchedule::new()
    .from(date(1, 1, 2005))
    .to(date(13, 8, 2007))
    .with_tenor(months(1))
    .with_calendar(calendar)
    .with_convention(@time.ModifiedFollowing)
    .build()
  let fixings = uk_rpi_fixings()
  fixings.push(-999.0)
  fixings.push(-999.0)
  for i in 0..<schedule.size() {
    @inflation.InflationIndex::add_fixing(rpi, schedule.at(i), fixings[i])
  }
  let nominal = cpi_bond_nominal(
    today,
    @daycounters.ActualActual::new(@daycounters.ActualActualConvention::ISDA).to_day_counter(),
  )
  let index = @inflation.YoYInflationIndex::from_underlying(rpi)
  let helpers : Array[&@termstructures.BootstrapHelper] = uk_yoy_helpers(
    index, calendar, dc, nominal,
  ).map(helper => helper)
  let curve = @curves.PiecewiseYoYInflationCurve::new(
    today,
    rpi.last_fixing_date(),
    2.95 / 100.0,
    @time.Monthly,
    dc,
    helpers,
  )
  let handle : @observe.Handle[&@inflation.YoYInflationTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  handle.link_to(Some(curve))
  let index = @inflation.YoYInflationIndex::from_underlying(
    rpi,
    term_structure=handle,
  )
  // CommonVars uses a local two-month lag for the helpers. Its member used
  // for pricing retains the default-constructed Period (zero days).
  {
    today,
    calendar,
    dc,
    observation_lag: Default::default(),
    index,
    nominal,
    helpers,
  }
}

///|
fn YoYCapFloorFixture::leg_builder(
  self : Self,
  length : Int32,
) -> @inflation_cashflows.YoYInflationLeg raise @base.QlError {
  let end = self.calendar.advance(
    self.today,
    length,
    @time.Years,
    convention=@time.Unadjusted,
  )
  let schedule = @schedules.Schedule::new(
    self.today,
    end,
    years(1),
    self.calendar,
    @time.Unadjusted,
    @time.Unadjusted,
    @time.Forward,
    false,
  )
  @inflation_cashflows.yoyInflationLeg(
    schedule,
    self.calendar,
    self.index,
    self.observation_lag,
    @inflation.Flat,
  )
  .withNotionals(1000000.0)
  .withPaymentDayCounter(self.dc)
  .withPaymentAdjustment(@time.ModifiedFollowing)
}

///|
fn YoYCapFloorFixture::vol_handle(
  self : Self,
  volatility : @quotes.QuoteHandleInput,
) -> @observe.Handle[&@inflation_vol.YoYOptionletVolatilitySurface] raise @base.QlError {
  let surface = match volatility {
    Value(value) =>
      @inflation_vol.ConstantYoYOptionletVolatility::new(
        value,
        0,
        self.calendar,
        @time.ModifiedFollowing,
        self.dc,
        self.observation_lag,
        @time.Annual,
        false,
      )
    ExistingHandle(quote) =>
      @inflation_vol.ConstantYoYOptionletVolatility::with_quote(
        quote,
        0,
        self.calendar,
        @time.ModifiedFollowing,
        self.dc,
        self.observation_lag,
        @time.Annual,
        false,
      )
  }
  let handle : @observe.Handle[&@inflation_vol.YoYOptionletVolatilitySurface] = @observe.Handle::new(
    @observe.Observable::node,
  )
  handle.link_to(Some(surface))
  handle
}

///|
enum YoYCapFloorModel {
  Black
  DisplacedBlack
  Bachelier
}

///|
fn YoYCapFloorFixture::engine(
  self : Self,
  model : YoYCapFloorModel,
  volatility : @quotes.QuoteHandleInput,
) -> &@rates_options.YoYInflationCapFloorEngine raise @base.QlError {
  let vol = self.vol_handle(volatility)
  match model {
    Black =>
      @inflation_engines.YoYInflationBlackCapFloorEngine::new(
        self.index,
        vol,
        self.nominal,
      )
      as &@rates_options.YoYInflationCapFloorEngine
    DisplacedBlack =>
      @inflation_engines.YoYInflationUnitDisplacedBlackCapFloorEngine::new(
        self.index,
        vol,
        self.nominal,
      )
      as &@rates_options.YoYInflationCapFloorEngine
    Bachelier =>
      @inflation_engines.YoYInflationBachelierCapFloorEngine::new(
        self.index,
        vol,
        self.nominal,
      )
      as &@rates_options.YoYInflationCapFloorEngine
  }
}

///|
fn yoy_option(
  type_ : @rates_options.YoYInflationCapFloorType,
  leg : Array[&@core.CashFlow],
  strike : Double,
  engine : &@rates_options.YoYInflationCapFloorEngine,
) -> @rates_options.YoYInflationCapFloor raise @base.QlError {
  let option = @rates_options.YoYInflationCapFloor::with_strikes(type_, leg, [
    strike,
  ])
  option.set_pricing_engine(engine)
  option
}

///|
fn yoy_cap_floor_swap(
  fixture : YoYCapFloorFixture,
  length : Int32,
  fixed_rate : Double,
) -> @swaps.YearOnYearInflationSwap raise @base.QlError {
  let from = @curvebase.TermStructure::reference_date(fixture.nominal.get())
  let schedule = inflation_yoy_schedule(
    from,
    from.add_period(years(length)),
    fixture.calendar,
  )
  let swap = @swaps.YearOnYearInflationSwap::new(
    @swapbase.Payer,
    1000000.0,
    schedule,
    fixed_rate,
    fixture.dc,
    schedule,
    fixture.index,
    fixture.observation_lag,
    @inflation.Flat,
    0.0,
    fixture.dc,
    fixture.calendar,
  )
  @swapbase.set_swap_pricing_engine(
    swap,
    @swapbase.DiscountingSwapEngine::new(discount_curve=fixture.nominal),
  )
  swap
}

///|
fn optionlets_npv(
  option : @rates_options.YoYInflationCapFloor,
  length : Int32,
  fixture : YoYCapFloorFixture,
  model : YoYCapFloorModel,
  vol : Double,
) -> Double raise {
  let mut total = 0.0
  for i in 0..<length {
    let optionlet = option.optionlet(i)
    optionlet.set_pricing_engine(fixture.engine(model, Value(vol)))
    total += @valuation.Instrument::npv(optionlet)
  }
  total
}

///|
test "inflationcapfloor.cpp::testConsistency" {
  with_inflation_test_settings(() => {
    let fixture = yoy_cap_floor_fixture()
    let strikes = [0.01, 0.025, 0.029, 0.03, 0.031, 0.035, 0.07]
    for model in [Black, DisplacedBlack, Bachelier] {
      for length in [1, 2, 3, 5, 7, 10, 15, 20] {
        let leg = fixture.leg_builder(length).build()
        for cap_rate in strikes {
          for floor_rate in strikes {
            for vol in [0.001, 0.005, 0.010, 0.015, 0.020] {
              let cap = yoy_option(
                @rates_options.Cap,
                leg,
                cap_rate,
                fixture.engine(model, Value(vol)),
              )
              let floor = yoy_option(
                @rates_options.Floor,
                leg,
                floor_rate,
                fixture.engine(model, Value(vol)),
              )
              let collar = @rates_options.YoYInflationCollar::new(
                leg,
                [cap_rate],
                [floor_rate],
              )
              collar.set_pricing_engine(fixture.engine(model, Value(vol)))
              let cap_price = @valuation.Instrument::npv(cap)
              let floor_price = @valuation.Instrument::npv(floor)
              let collar_price = @valuation.Instrument::npv(collar)
              let difference = (cap_price - floor_price - collar_price).abs()
              if difference > 1.0e-6 {
                // In the source the optionlet checks sit inside the parity
                // failure branch. Compute them here for the same diagnostics.
                let cap_sum = optionlets_npv(cap, length, fixture, model, vol)
                let floor_sum = optionlets_npv(
                  floor, length, fixture, model, vol,
                )
                let collar_sum = optionlets_npv(
                  collar.instrument(),
                  length,
                  fixture,
                  model,
                  vol,
                )
                assert_true((cap_price - cap_sum).abs() <= 1.0e-6)
                assert_true((floor_price - floor_sum).abs() <= 1.0e-6)
                assert_true((collar_price - collar_sum).abs() <= 1.0e-6)
                fail(
                  "cap/floor/collar mismatch at length \{length}, vol \{vol}, cap \{cap_rate}, floor \{floor_rate}: \{difference}",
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
test "inflationcapfloor.cpp::testParity" {
  with_inflation_test_settings(() => {
    let fixture = yoy_cap_floor_fixture()
    for model in [Black, DisplacedBlack, Bachelier] {
      for length in [1, 2, 3, 5, 7, 10, 15, 20] {
        let leg = fixture.leg_builder(length).build()
        for strike in [0.0, 0.025, 0.029, 0.03, 0.031, 0.035, 0.07] {
          let swap_price = @valuation.Instrument::npv(
            yoy_cap_floor_swap(fixture, length, strike),
          )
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
            let price = @valuation.Instrument::npv(cap) -
              @valuation.Instrument::npv(floor)
            assert_true((price - swap_price).abs() <= 1.0e-6)
          }
        }
      }
    }
  })
}

///|
test "inflationcapfloor.cpp::testVolatilityQuoteObservability" {
  with_inflation_test_settings(() => {
    let fixture = yoy_cap_floor_fixture()
    let quote = @quotes.SimpleQuote::new(Some(0.01))
    let handle : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(
      @observe.Observable::node,
    )
    handle.link_to(Some(quote))
    let cap = yoy_option(
      @rates_options.Cap,
      fixture.leg_builder(2).build(),
      0.0295,
      fixture.engine(Black, ExistingHandle(handle)),
    )
    let quoted = @valuation.Instrument::npv(cap)
    quote.set_value(0.02)
    let moved = @valuation.Instrument::npv(cap)
    assert_true(moved != quoted)
    let fixed = yoy_option(
      @rates_options.Cap,
      fixture.leg_builder(2).build(),
      0.0295,
      fixture.engine(Black, Value(0.02)),
    )
    let expected = @valuation.Instrument::npv(fixed)
    let error = if expected != 0.0 {
      (moved - expected).abs() / expected
    } else {
      (moved - expected).abs()
    }
    assert_true(error < 1.0e-10)
  })
}

///|
test "YoY cap-floor fixture reprices helpers and uses the coupon fixing dates" {
  with_inflation_test_settings(() => {
    let fixture = yoy_cap_floor_fixture()
    let curve = fixture.index.yoy_inflation_term_structure().get()
    let strike = 0.0295
    let volatility = 0.01
    // Trigger the bootstrap before reading each helper's swap.
    let leg = fixture.leg_builder(2).build()
    let cap = yoy_option(
      @rates_options.Cap,
      leg,
      strike,
      fixture.engine(Black, Value(volatility)),
    )
    guard @valuation.Instrument::result(cap, "optionletsAtmForward")
      is @valuation.Vector(forwards) else {
      fail("expected forwards from the cap engine")
    }
    let quotes = uk_yoy_swap_quotes()
    assert_eq(fixture.helpers.length(), quotes.length())
    for i, helper in fixture.helpers {
      let (_, year, percent) = quotes[i]
      let expected = percent / 100.0
      assert_eq(helper.pillar_date(), date(1, 6, year))
      assert_eq(helper.quote().get().value(), expected)
      @testkit.assert_golden(
        helper.implied_quote(),
        expected,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
    assert_eq(forwards.length(), 2)
    let discount_dc = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let discount_weights : Array[Double] = []
    for i, cf in leg {
      guard @inflation_cashflows.as_inflation_coupon(cf) is Some(coupon) else {
        fail("expected a YoY coupon")
      }
      let fixing = coupon.fixingDate()
      assert_eq(fixing, date(13, 8, 2008 + i))
      let payment = date(13, 8, 2008 + i)
      assert_eq(@observe.Event::date(cf), payment)
      assert_eq(@core.Coupon::accrual_period(coupon), 1.0)
      assert_eq(@core.Coupon::nominal(coupon), 1000000.0)
      let discount_time = discount_dc.year_fraction(fixture.today, payment)
      discount_weights.push(1000000.0 * @core_math.exp(-0.05 * discount_time))
      assert_eq(
        forwards[i],
        @inflation.YoYInflationTermStructure::yoy_rate(curve, fixing),
      )
      @testkit.assert_golden(
        forwards[i],
        coupon.indexFixing(),
        atol=1.0e-12,
        rtol=0.0,
      )
    }
    @testkit.assert_golden(forwards[0], strike, atol=1.0e-12, rtol=0.0)
    assert_true(forwards[1] < strike)
    // Annual volatility periods start on 1 January 2007 for this fixture.
    for model in [Black, DisplacedBlack, Bachelier] {
      let mut expected_cap = 0.0
      let mut expected_floor = 0.0
      for i, weight in discount_weights {
        let std_dev = volatility * (i + 1).to_double().sqrt()
        let forward = forwards[i]
        let unit_cap = match model {
          Black =>
            @formulas.black_formula(@valuation.Call, strike, forward, std_dev)
          DisplacedBlack =>
            @formulas.black_formula(
              @valuation.Call,
              strike,
              forward,
              std_dev,
              displacement=1.0,
            )
          Bachelier =>
            @formulas.bachelier_black_formula(
              @valuation.Call,
              strike,
              forward,
              std_dev,
            )
        }
        expected_cap += weight * unit_cap
        expected_floor += weight * (unit_cap - (forward - strike))
      }
      let engine = fixture.engine(model, Value(volatility))
      let cap = yoy_option(@rates_options.Cap, leg, strike, engine)
      let floor = yoy_option(@rates_options.Floor, leg, strike, engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(cap),
        expected_cap,
        atol=1.0e-7,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(floor),
        expected_floor,
        atol=1.0e-7,
        rtol=0.0,
      )
    }
  })
}

///|
test "inflationcapfloor.cpp::testCachedValue" {
  with_inflation_test_settings(() => {
    let fixture = yoy_cap_floor_fixture()
    let leg = fixture.leg_builder(2).build()
    let errors : Array[String] = []
    for
      (model, expected_cap, expected_floor, tolerance) in [
        (Black, 219.452, 314.641, 0.02),
        (DisplacedBlack, 9114.61, 9209.8, 0.22),
        (Bachelier, 8852.4, 8947.59, 0.22),
      ] {
      let cap = yoy_option(
        @rates_options.Cap,
        leg,
        0.0295,
        fixture.engine(model, Value(0.01)),
      )
      let floor = yoy_option(
        @rates_options.Floor,
        leg,
        0.0295,
        fixture.engine(model, Value(0.01)),
      )
      let cap_price = @valuation.Instrument::npv(cap)
      let floor_price = @valuation.Instrument::npv(floor)
      if !((cap_price - expected_cap).abs() < tolerance) {
        errors.push(
          "cap \{cap_price}, expected \{expected_cap}, tolerance \{tolerance}",
        )
      }
      if !((floor_price - expected_floor).abs() < tolerance) {
        errors.push(
          "floor \{floor_price}, expected \{expected_floor}, tolerance \{tolerance}",
        )
      }
    }
    assert_true(errors.is_empty(), msg=errors.join("\n"))
  })
}
