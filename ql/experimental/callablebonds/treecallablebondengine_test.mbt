// Ported from QuantLib v1.44 test-suite/callablebonds.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 StatPro Italia srl
// Copyright (C) 2021, 2022 Ralf Konrad Eckel

///|
struct CallableBondFixture {
  calendar : @time.Calendar
  day_counter : @time.DayCounter
  settlement : @time.Date
  issue : @time.Date
  maturity : @time.Date
}

///|
// QuantLib's default test-suite evaluation date (quantlibglobalfixture.cpp).
fn callable_bond_default_test_date() -> @time.Date raise @base.QlError {
  @time.Date::new(2015, 9, 16)
}

///|
fn CallableBondFixture::new(
  today : @time.Date,
  settlement_days : Int32,
) -> Self raise {
  @observe.Settings::set(evaluation_date=Some(today))
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let settlement = calendar.advance(today, settlement_days, Days)
  let issue = calendar.adjust(today.sub_days(100))
  let maturity = calendar.advance(issue, 10, Years)
  {
    calendar,
    day_counter: @daycounters.Actual365Fixed::new().to_day_counter(),
    settlement,
    issue,
    maturity,
  }
}

///|
fn tree_bond_basis() -> @time.DayCounter {
  @daycounters.Thirty360::new(BondBasis).to_day_counter()
}

///|
fn tree_curve_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  handle
}

///|
fn CallableBondFixture::flat_curve(
  self : Self,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  tree_curve_handle(
    @yield.FlatForward::with_rate(self.settlement, rate, self.day_counter),
  )
}

///|
fn CallableBondFixture::schedule(self : Self) -> @schedules.Schedule raise {
  @schedules.MakeSchedule::new()
  .from(self.issue)
  .to(self.maturity)
  .with_calendar(self.calendar)
  .with_frequency(Semiannual)
  .with_convention(ModifiedFollowing)
  .backwards()
  .build()
}

///|
fn tree_callability(
  amount : Double,
  kind : @rates_options.CallabilityType,
  date : @time.Date,
  price_type~ : @bonds.BondPriceType = Clean,
) -> &@rates_options.CallabilityEvent {
  @rates_options.Callability::new(
    @bonds.BondPrice::new(amount, price_type),
    kind,
    date,
  )
}

///|
fn CallableBondFixture::exercise_date(
  self : Self,
  year : Int32,
) -> @time.Date raise {
  self.calendar.advance(self.issue, year, Years)
}

///|
fn CallableBondFixture::exercises(
  self : Self,
  kind : @rates_options.CallabilityType,
  amount : Double,
) -> @rates_options.CallabilitySchedule raise {
  let start = if kind == @rates_options.Call { 2 } else { 1 }
  let events = []
  for year = start; year < 10; year = year + 2 {
    events.push(tree_callability(amount, kind, self.exercise_date(year)))
  }
  events
}

///|
fn CallableBondFixture::fixed_bond(
  self : Self,
  schedule : @schedules.Schedule,
  notional : Double,
  rate : Double,
  events : @rates_options.CallabilitySchedule,
  engine : &@callablebonds.CallableBondEngine,
) -> &@callablebonds.CallableBond raise {
  let bond : &@callablebonds.CallableBond = @callablebonds.CallableFixedRateBond::new(
    3,
    notional,
    schedule,
    [rate],
    tree_bond_basis(),
    payment_convention=ModifiedFollowing,
    issue_date=self.issue,
    put_call_schedule=events,
  )
  @callablebonds.set_callable_bond_pricing_engine(bond, engine)
  bond
}

///|
fn CallableBondFixture::zero_bond(
  self : Self,
  notional : Double,
  events : @rates_options.CallabilitySchedule,
  engine : &@callablebonds.CallableBondEngine,
) -> &@callablebonds.CallableBond raise {
  let bond : &@callablebonds.CallableBond = @callablebonds.CallableZeroCouponBond::new(
    3,
    notional,
    self.calendar,
    self.maturity,
    tree_bond_basis(),
    payment_convention=ModifiedFollowing,
    issue_date=self.issue,
    put_call_schedule=events,
  )
  @callablebonds.set_callable_bond_pricing_engine(bond, engine)
  bond
}

///|
test "callablebonds.cpp::testInterplay" {
  @observe.with_saved_settings(fn() raise {
    let vars = CallableBondFixture::new(callable_bond_default_test_date(), 2)
    let curve = vars.flat_curve(0.03)
    let model = @onefactormodels.HullWhite::new(curve)
    let engine = @callablebonds.TreeCallableZeroCouponBondEngine::new(
      model,
      240,
      term_structure=curve,
    )
    let first_date = vars.exercise_date(4)
    let second_date = vars.exercise_date(6)
    let third_date = vars.exercise_date(8)
    let first_call = tree_callability(100.0, Call, first_date)
    let later_put = tree_callability(1000.0, Put, second_date)
    let first_put = tree_callability(100.0, Put, first_date)
    let later_call = tree_callability(10.0, Call, second_date)
    for
      events in [
        [first_call, later_put],
        [first_call, later_put, tree_callability(100.0, Call, third_date)],
        [first_put, later_call],
        [first_put, later_call, tree_callability(100.0, Put, third_date)],
      ] {
      let bond = vars.zero_bond(100.0, events, engine)
      let expected = 100.0 *
        curve.get().discount(first_date) /
        curve.get().discount(as_plain_bond(bond).settlement_date())
      @testkit.assert_golden(
        as_plain_bond(bond).settlement_value(),
        expected,
        atol=1.0e-2,
        rtol=0.0,
      )
    }
  })
}

///|
test "callablebonds.cpp::testConsistency" {
  @observe.with_saved_settings(fn() raise {
    let vars = CallableBondFixture::new(callable_bond_default_test_date(), 2)
    let curve = vars.flat_curve(0.032)
    let model = @onefactormodels.HullWhite::new(curve)
    let schedule = vars.schedule()
    let plain : &@bonds.Bond = @bonds.FixedRateBond::new(
      3,
      100.0,
      schedule,
      [0.05],
      tree_bond_basis(),
    )
    @bonds.set_bond_pricing_engine(
      plain,
      @bonds.DiscountingBondEngine::new(discount_curve=curve),
    )

    let engine = @callablebonds.TreeCallableFixedRateBondEngine::new(
      model,
      240,
      term_structure=curve,
    )
    let callable = vars.fixed_bond(
      schedule,
      100.0,
      0.05,
      vars.exercises(Call, 110.0),
      engine,
    )
    let puttable = vars.fixed_bond(
      schedule,
      100.0,
      0.05,
      vars.exercises(Put, 90.0),
      engine,
    )
    assert_true(plain.clean_price() > as_plain_bond(callable).clean_price())
    assert_true(plain.clean_price() < as_plain_bond(puttable).clean_price())
  })
}

///|
test "callablebonds.cpp::testObservability" {
  @observe.with_saved_settings(fn() raise {
    let vars = CallableBondFixture::new(callable_bond_default_test_date(), 2)
    let quote = @quotes.SimpleQuote::new(Some(0.03))
    let curve = tree_curve_handle(
      @yield.FlatForward::new(
        vars.settlement,
        @quotes.quote_handle(quote),
        day_counter=vars.day_counter,
      ),
    )
    let model = @onefactormodels.HullWhite::new(curve)
    let engine = @callablebonds.TreeCallableFixedRateBondEngine::new(
      model,
      240,
      term_structure=curve,
    )
    let events = [..vars.exercises(Call, 110.0), ..vars.exercises(Put, 90.0)]
    let bond = vars.zero_bond(100.0, events, engine)
    let original = @valuation.Instrument::npv(bond)
    quote.set_value(0.04)
    assert_true(@valuation.Instrument::npv(bond) != original)
  })
}

///|
test "callablebonds.cpp::testDegenerate" {
  @observe.with_saved_settings(fn() raise {
    let vars = CallableBondFixture::new(callable_bond_default_test_date(), 2)
    let curve = vars.flat_curve(0.034)
    let model = @onefactormodels.HullWhite::new(curve)
    let schedule = vars.schedule()
    let zero : &@bonds.Bond = @bonds.ZeroCouponBond::new(
      3,
      vars.calendar,
      100.0,
      vars.maturity,
      payment_convention=ModifiedFollowing,
    )
    let fixed : &@bonds.Bond = @bonds.FixedRateBond::new(
      3,
      100.0,
      schedule,
      [0.05],
      tree_bond_basis(),
    )
    let discounting = @bonds.DiscountingBondEngine::new(discount_curve=curve)
    @bonds.set_bond_pricing_engine(zero, discounting)
    @bonds.set_bond_pricing_engine(fixed, discounting)
    let engine = @callablebonds.TreeCallableFixedRateBondEngine::new(
      model,
      240,
      term_structure=curve,
    )
    for
      events in [
        [],
        [..vars.exercises(Call, 10000.0), ..vars.exercises(Put, 0.0)],
      ] {
      let callable_zero = vars.zero_bond(100.0, events, engine)
      let callable_fixed = vars.fixed_bond(
        schedule, 100.0, 0.05, events, engine,
      )
      @testkit.assert_golden(
        as_plain_bond(callable_zero).clean_price(),
        zero.clean_price(),
        atol=1.0e-4,
        rtol=0.0,
      )
      @testkit.assert_golden(
        as_plain_bond(callable_fixed).clean_price(),
        fixed.clean_price(),
        atol=1.0e-4,
        rtol=0.0,
      )
    }
  })
}

///|
test "callablebonds.cpp::testCached" {
  @observe.with_saved_settings(fn() raise {
    let vars = CallableBondFixture::new(@time.Date::new(2004, 6, 3), 3)
    let curve = vars.flat_curve(0.032)
    let model = @onefactormodels.HullWhite::new(curve)
    let schedule = vars.schedule()
    let calls = vars.exercises(Call, 110.0)
    let puts = vars.exercises(Put, 100.0)
    let engine = @callablebonds.TreeCallableFixedRateBondEngine::new(
      model,
      240,
      term_structure=curve,
    )
    for
      (events, expected) in [
        (calls, 110.60975477),
        (puts, 115.16559362),
        ([..calls, ..puts], 110.97509625),
      ] {
      let bond = vars.fixed_bond(schedule, 10000.0, 0.05, events, engine)
      @testkit.assert_golden(
        as_plain_bond(bond).clean_price(),
        expected,
        atol=1.0e-8,
        rtol=0.0,
      )
    }
  })
}

///|
test "callablebonds.cpp::testUnexercisableCallability" {
  @observe.with_saved_settings(fn() raise {
    let vars = CallableBondFixture::new(@time.Date::new(2004, 6, 3), 3)
    let curve = vars.flat_curve(0.032)
    let model = @onefactormodels.HullWhite::new(curve)
    let schedule = vars.schedule()
    let engine = @callablebonds.TreeCallableFixedRateBondEngine::new(
      model,
      240,
      term_structure=curve,
    )
    let coupon_date = schedule.date(8)
    for
      (kind, strike, unexercisable_price) in [
        (@rates_options.Call, 100.0, 200.0),
        (@rates_options.Put, 110.0, 0.0),
      ] {
      let on_coupon_date = tree_callability(strike, kind, coupon_date)
      let baseline = vars.fixed_bond(
        schedule,
        10000.0,
        0.05,
        [on_coupon_date],
        engine,
      )
      let expected = as_plain_bond(baseline).clean_price()
      for days in 1..<=7 {
        let events = [
          tree_callability(
            unexercisable_price,
            kind,
            coupon_date.sub_days(days),
            price_type=Dirty,
          ),
          on_coupon_date,
        ]
        let bond = vars.fixed_bond(schedule, 10000.0, 0.05, events, engine)
        @testkit.assert_golden(
          as_plain_bond(bond).clean_price(),
          expected,
          atol=1.0e-10,
          rtol=0.0,
        )
      }
    }
  })
}

///|
fn as_plain_bond(bond : &@callablebonds.CallableBond) -> &@bonds.Bond {
  bond
}

///|
test "callablebonds.cpp::testBlackEngine" {
  @observe.with_saved_settings(fn() raise {
    let vars = CallableBondFixture::new(@time.Date::new(2022, 9, 20), 3)
    let curve = vars.flat_curve(0.03)
    let events = [tree_callability(100.0, Call, vars.exercise_date(4))]
    let engine = @callablebonds.BlackCallableZeroCouponBondEngine::new(
      @quotes.make_quote_handle(0.3),
      curve,
    )
    let bond = vars.zero_bond(10000.0, events, engine)
    @testkit.assert_golden(
      as_plain_bond(bond).clean_price(),
      74.54521578,
      atol=1.0e-4,
      rtol=0.0,
    )
  })
}

///|
test "callablebonds.cpp::testImpliedVol" {
  @observe.with_saved_settings(fn() raise {
    let vars = CallableBondFixture::new(callable_bond_default_test_date(), 2)
    let curve = vars.flat_curve(0.03)
    let schedule = vars.schedule()
    let events = [tree_callability(100.0, Call, schedule.at(8))]
    let bond : &@callablebonds.CallableBond = @callablebonds.CallableFixedRateBond::new(
      3,
      10000.0,
      schedule,
      [0.01],
      tree_bond_basis(),
      payment_convention=ModifiedFollowing,
      issue_date=vars.issue,
      put_call_schedule=events,
    )
    for price_type in [@bonds.Dirty, @bonds.Clean] {
      let target = @bonds.BondPrice::new(78.50, price_type)
      let vol = bond.impliedVolatility(target, curve, 1.0e-8, 200, 1.0e-4, 1.0)
      let engine = @callablebonds.BlackCallableFixedRateBondEngine::new(
        @quotes.make_quote_handle(vol),
        curve,
      )
      @callablebonds.set_callable_bond_pricing_engine(bond, engine)
      let actual = match price_type {
        Dirty => as_plain_bond(bond).dirty_price()
        Clean => as_plain_bond(bond).clean_price()
      }
      @testkit.assert_golden(actual, target.amount(), atol=1.0e-4, rtol=0.0)
    }
  })
}

///|
test "callablebonds.cpp::testBlackEngineDeepInTheMoney" {
  @observe.with_saved_settings(fn() raise {
    let vars = CallableBondFixture::new(@time.Date::new(2022, 9, 20), 3)
    let curve = vars.flat_curve(0.05)
    let schedule = vars.schedule()
    let exercise_date = schedule.at(6)
    let strike = 50.0
    let events = [tree_callability(strike, Call, exercise_date)]
    let engine = @callablebonds.BlackCallableFixedRateBondEngine::new(
      @quotes.make_quote_handle(1.0e-10),
      curve,
    )
    let bond = vars.fixed_bond(schedule, 10000.0, 0.0, events, engine)
    let expected = strike *
      curve.get().discount(exercise_date) /
      curve.get().discount(as_plain_bond(bond).settlement_date())
    @testkit.assert_golden(
      as_plain_bond(bond).clean_price(),
      expected,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "callablebonds.cpp::testSnappingExerciseDate2ClosestCouponDate" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2021, 5, 18)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.UnitedStates::new(market=FederalReserve)),
    )
    let accrual_dc = @daycounters.Thirty360::new(USA).to_day_counter()
    let curve = tree_curve_handle(
      @yield.FlatForward::with_rate(
        today,
        0.02,
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    )
    let settlement_date = @time.Date::new(2021, 5, 20)
    let issue = settlement_date.sub_days(2 * 366)
    let maturity = @time.Date::new(2026, 2, 14)
    let schedule = @schedules.MakeSchedule::new()
      .from(issue)
      .to(maturity)
      .with_frequency(Semiannual)
      .with_calendar(calendar)
      .with_convention(Unadjusted)
      .with_termination_date_convention(Unadjusted)
      .backwards()
      .end_of_month(flag=false)
      .build()
    let initial_call = @time.Date::new(2022, 2, 14)
    let mut previous_oas = 0.0266
    for offset in -10..<=10 {
      let call_date = initial_call.add_days(offset)
      if !calendar.is_business_day(call_date) {
        continue
      }
      let callable_bond : &@callablebonds.CallableBond = @callablebonds.CallableFixedRateBond::new(
        2,
        100.0,
        schedule,
        Array::make(schedule.size() - 1, 0.05),
        accrual_dc,
        payment_convention=Following,
        issue_date=issue,
        put_call_schedule=[tree_callability(100.0, Call, call_date)],
      )
      let model = @onefactormodels.HullWhite::new(curve, a=1.0e-12, sigma=0.003)
      let engine = @callablebonds.TreeCallableFixedRateBondEngine::new(
        model, 40,
      )
      @callablebonds.set_callable_bond_pricing_engine(callable_bond, engine)
      let fixed_bond : &@bonds.Bond = @bonds.FixedRateBond::new(
        2,
        100.0,
        schedule.until(call_date),
        Array::make(schedule.size() - 1, 0.05),
        accrual_dc,
        payment_convention=Following,
        issue_date=issue,
      )
      @bonds.set_bond_pricing_engine(
        fixed_bond,
        @bonds.DiscountingBondEngine::new(discount_curve=curve),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(callable_bond),
        @valuation.Instrument::npv(fixed_bond),
        atol=1.0e-10,
        rtol=0.0,
      )
      let clean_price = as_plain_bond(callable_bond).clean_price() - 2.0
      let oas = callable_bond.oas(
        clean_price,
        curve,
        accrual_dc,
        Continuous,
        Semiannual,
      )
      assert_true(
        previous_oas - oas >= 0.00005,
        msg="OAS change on \{call_date} from \{previous_oas} to \{oas}",
      )
      previous_oas = oas
    }
  })
}

///|
test "callablebonds.cpp::testCallableFixedRateBondWithArbitrarySchedule" {
  @observe.with_saved_settings(fn() raise {
    let vars = CallableBondFixture::new(@time.Date::new(2020, 1, 10), 2)
    let curve = vars.flat_curve(0.03)
    let model = @onefactormodels.HullWhite::new(curve)
    let engine = @callablebonds.TreeCallableFixedRateBondEngine::new(
      model,
      240,
      term_structure=curve,
    )
    let dates = [
      @time.Date::new(2020, 2, 20),
      @time.Date::new(2020, 8, 15),
      @time.Date::new(2021, 9, 25),
      @time.Date::new(2022, 1, 27),
    ]
    let schedule = @schedules.Schedule::from_dates(
      dates[:],
      calendar=vars.calendar,
      convention=Unadjusted,
    )
    let bond : &@callablebonds.CallableBond = @callablebonds.CallableFixedRateBond::new(
      2,
      100.0,
      schedule,
      [0.06],
      vars.day_counter,
      payment_convention=ModifiedFollowing,
      issue_date=vars.issue,
      put_call_schedule=[tree_callability(100.0, Call, dates[2])],
    )
    @callablebonds.set_callable_bond_pricing_engine(bond, engine)
    let _ = as_plain_bond(bond).clean_price()
  })
}

///|
test "callablebonds.cpp::testCallableBondOasWithDifferentNotinals" {
  @observe.with_saved_settings(fn() raise {
    let vars = CallableBondFixture::new(@time.Date::new(2020, 1, 10), 2)
    let curve = vars.flat_curve(0.03)
    let model = @onefactormodels.HullWhite::new(curve)
    let engine = @callablebonds.TreeCallableFixedRateBondEngine::new(
      model,
      240,
      term_structure=curve,
    )
    let schedule = vars.schedule()
    let first_call = schedule.at(schedule.size() - 5)
    let last_call = schedule.at(schedule.size() - 2)
    let call_schedule = schedule.after(first_call).until(last_call)
    let events = []
    for date in call_schedule.dates() {
      events.push(tree_callability(100.0, Call, date))
    }
    let make_bond = fn(notional) raise {
      let bond : &@callablebonds.CallableBond = @callablebonds.CallableFixedRateBond::new(
        2,
        notional,
        schedule,
        [0.055],
        vars.day_counter,
        payment_convention=ModifiedFollowing,
        issue_date=vars.issue,
        put_call_schedule=events,
      )
      @callablebonds.set_callable_bond_pricing_engine(bond, engine)
      bond
    }
    let bond100 = make_bond(100.0)
    let bond25 = make_bond(25.0)
    assert_eq(
      bond100.oas(96.0, curve, vars.day_counter, Compounded, Semiannual),
      bond25.oas(96.0, curve, vars.day_counter, Compounded, Semiannual),
    )
    assert_eq(
      bond100.cleanPriceOAS(
        0.0300,
        curve,
        vars.day_counter,
        Compounded,
        Semiannual,
      ),
      bond25.cleanPriceOAS(
        0.0300,
        curve,
        vars.day_counter,
        Compounded,
        Semiannual,
      ),
    )
  })
}

///|
test "callablebonds.cpp::testOasContinuityThroughExCouponWindow" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 31)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.UnitedStates::new(market=NYSE)),
    )
    let dc = tree_bond_basis()
    let ex_coupon_period = @time.Period::new(14, Days)
    let maturity = @time.Date::new(2029, 1, 31)
    let curve = tree_curve_handle(
      @yield.FlatForward::with_rate(today, 0.04, dc),
    )
    let model = @onefactormodels.HullWhite::new(curve)
    let schedule = @schedules.MakeSchedule::new()
      .from(today)
      .to(maturity)
      .with_frequency(Quarterly)
      .with_calendar(calendar)
      .with_convention(Unadjusted)
      .with_termination_date_convention(Unadjusted)
      .backwards()
      .end_of_month()
      .build()
    let first_payment = schedule[1]
    let ex_coupon_date = first_payment.sub_period(ex_coupon_period)
    let sweep_start = ex_coupon_date.sub_days(7)
    let sweep_end = first_payment.add_days(7)
    let mut max_oas = -@base.QL_MAX_REAL
    let mut min_oas = @base.QL_MAX_REAL
    for offset in 0..<=sweep_end.days_since(sweep_start) {
      let call_date = sweep_start.add_days(offset)
      let bond : &@callablebonds.CallableBond = @callablebonds.CallableFixedRateBond::new(
        0,
        100.0,
        schedule,
        [0.06],
        dc,
        payment_convention=Unadjusted,
        issue_date=today,
        put_call_schedule=[tree_callability(100.0, Call, call_date)],
        ex_coupon_period~,
        ex_coupon_calendar=@time.Calendar::new(
          implementation=Some(@time.NullCalendar::new()),
        ),
      )
      let engine = @callablebonds.TreeCallableFixedRateBondEngine::new(
        model,
        100,
        term_structure=curve,
      )
      @callablebonds.set_callable_bond_pricing_engine(bond, engine)
      let oas = bond.oas(100.0, curve, dc, Compounded, Quarterly) * 10000.0
      max_oas = @cmp.maximum(max_oas, oas)
      min_oas = @cmp.minimum(min_oas, oas)
    }
    assert_true(
      max_oas - min_oas <= 50.0,
      msg="OAS ranged from \{min_oas} to \{max_oas} bps",
    )
  })
}

///|
test "callablebonds.cpp::testEffectiveDurationAndConvexity" {
  @observe.with_saved_settings(fn() raise {
    let settlement = @time.Date::new(2023, 11, 30)
    @observe.Settings::set(evaluation_date=Some(settlement))
    let effective = @time.Date::new(2021, 5, 20)
    let maturity = @time.Date::new(2029, 6, 1)
    let first_coupon = @time.Date::new(2021, 12, 1)
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.UnitedStates::new(market=GovernmentBond)),
    )
    let dc = @daycounters.Thirty360::new(ISDA).to_day_counter()
    let schedule = @schedules.Schedule::new(
      effective,
      maturity,
      @time.Period::new(6, Months),
      calendar,
      Unadjusted,
      Unadjusted,
      Backward,
      true,
      first_date=first_coupon,
    )
    let events = [
      tree_callability(102.438, Call, @time.Date::new(2024, 6, 1)),
      tree_callability(101.219, Call, @time.Date::new(2025, 6, 1)),
      tree_callability(100.0, Call, @time.Date::new(2026, 6, 1)),
      tree_callability(100.0, Call, maturity),
    ]
    let bond : &@callablebonds.CallableBond = @callablebonds.CallableFixedRateBond::new(
      2,
      100.0,
      schedule,
      [0.04875],
      dc,
      payment_convention=Unadjusted,
      issue_date=effective,
      put_call_schedule=events,
    )
    let curve = tree_curve_handle(
      @yield.FlatForward::with_settlement_days_rate(2, calendar, 0.05, dc),
    )
    let model = @onefactormodels.HullWhite::new(curve, a=0.03, sigma=0.012)
    let steps = maturity.days_since(settlement) / 30
    let engine = @callablebonds.TreeCallableFixedRateBondEngine::new(
      model, steps,
    )
    @callablebonds.set_callable_bond_pricing_engine(bond, engine)
    let oas = bond.oas(
      70.926,
      curve,
      dc,
      Compounded,
      Semiannual,
      settlement_date=settlement,
    )
    let shift = 0.001
    let duration = bond.effectiveDuration(
      oas,
      curve,
      dc,
      Compounded,
      Semiannual,
      bump=shift,
    )
    let convexity = bond.effectiveConvexity(
      oas,
      curve,
      dc,
      Compounded,
      Semiannual,
      bump=shift,
    )
    let accrued = @bonds.Bond::accrued_amount(bond, date=settlement)
    let dirty_price = fn(spread) raise {
      bond.cleanPriceOAS(
        spread,
        curve,
        dc,
        Compounded,
        Semiannual,
        settlement_date=settlement,
      ) +
      accrued
    }
    let p0 = dirty_price(oas)
    let up = dirty_price(oas + shift)
    let down = dirty_price(oas - shift)
    let expected_duration = (down - up) / (2.0 * p0 * shift)
    let expected_convexity = (down + up - 2.0 * p0) / (p0 * shift * shift)
    let clean_duration = (down - up) / (2.0 * (p0 - accrued) * shift)
    @testkit.assert_close_percent(duration, expected_duration, 1.0e-4)
    @testkit.assert_close_percent(convexity, expected_convexity, 1.0e-4)
    assert_true((duration - clean_duration).abs() > 0.01)
  })
}

///|
test "tree callable bond applies spread to the cached and explicitly supplied lattices" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2023, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = tree_curve_handle(
      @yield.FlatForward::with_rate(today, 0.03, dc),
    )
    let ignored_curve = tree_curve_handle(
      @yield.FlatForward::with_rate(today, 0.09, dc),
    )
    let model = @onefactormodels.HullWhite::new(curve)
    let grid = @lattice.TimeGrid::new(1.0, 4)
    let bond : &@callablebonds.CallableBond = @callablebonds.CallableZeroCouponBond::new(
      2,
      100.0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      today.add_days(365),
      dc,
    )

    let explicit = @callablebonds.TreeCallableZeroCouponBondEngine::with_time_grid(
      model,
      grid,
      term_structure=ignored_curve,
    )
    let steps = @callablebonds.TreeCallableFixedRateBondEngine::new(model, 4)
    let supplied = @models.ShortRateModel::tree(model, grid)
    @framework.LatticeShortRateModelEngine::set_lattice(steps, Some(supplied))
    guard @shortrate.as_short_rate_tree(supplied) is Some(supplied_tree) else {
      fail("expected supplied short-rate tree")
    }
    guard @framework.LatticeShortRateModelEngine::lattice(explicit)
      is Some(cached) &&
      @shortrate.as_short_rate_tree(cached) is Some(cached_tree) else {
      fail("expected cached short-rate tree")
    }

    for
      (engine, tree) in [
        ((explicit : &@callablebonds.CallableBondEngine), cached_tree),
        ((steps : &@callablebonds.CallableBondEngine), supplied_tree),
      ] {
      let core = @callablebonds.CallableBondEngine::core(engine)
      let arguments = core.get_arguments()
      @callablebonds.setup_arguments(bond, arguments)
      let baseline_discount = tree.discount(0, 0)
      arguments.spread = 0.01
      @valuation.AbstractPricingEngine::calculate(engine)
      @testkit.assert_golden(
        tree.discount(0, 0) / baseline_discount,
        @math.exp(-0.01 * 0.25),
        atol=1.0e-12,
        rtol=0.0,
      )
      let results = core.get_results()
      let result = @valuation.InstrumentEngineResults::instrument_results(
        results,
      )
      let expected = 100.0 * @math.exp(-0.04)
      @testkit.assert_golden(
        result.value.unwrap(),
        expected,
        atol=1.0e-10,
        rtol=0.0,
      )
      arguments.spread = 0.0
      @valuation.AbstractPricingEngine::calculate(engine)
      @testkit.assert_golden(
        result.value.unwrap(),
        expected,
        atol=1.0e-10,
        rtol=0.0,
      )
    }

    let unrelated = CallableBondTestLattice::{
      base: @lattice.LatticeBase::new(grid),
      identity: @lattice.LatticeIdentity::new(),
    }
    @framework.LatticeShortRateModelEngine::set_lattice(steps, Some(unrelated))
    let arguments = @callablebonds.CallableBondEngine::core(steps).get_arguments()
    arguments.spread = 0.01
    let outcome = Ok(steps.calculate()) catch { error => Err(error) }
    guard outcome is Err(@base.QlError::Requirement(message)) else {
      fail("expected unsupported lattice spread error")
    }
    assert_eq(
      message, "Spread is not supported for trees other than OneFactorModel",
    )
  })
}

///|
test "tree callable bond uses the supplied curve for a model without a term structure" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2023, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let quote = @quotes.SimpleQuote::new(Some(0.04))
    let curve = tree_curve_handle(
      @yield.FlatForward::new(
        today,
        @quotes.quote_handle(quote),
        day_counter=dc,
      ),
    )
    let model = @onefactormodels.Vasicek::new(
      r0=0.03,
      a=0.05,
      b=0.03,
      sigma=0.01,
    )
    let grid = @lattice.TimeGrid::new(1.0, 4)
    let engine = @callablebonds.TreeCallableFixedRateBondEngine::with_time_grid(
      model,
      grid,
      term_structure=curve,
    )
    let bond : &@callablebonds.CallableBond = @callablebonds.CallableZeroCouponBond::new(
      2,
      100.0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      today.add_days(365),
      dc,
    )
    @callablebonds.set_callable_bond_pricing_engine(bond, engine)
    let plain_bond = as_plain_bond(bond)
    let settlement = plain_bond.settlement_date()
    let npv = @valuation.Instrument::npv(bond)
    @testkit.assert_golden(
      plain_bond.settlement_value(),
      npv / curve.get().discount(settlement),
      atol=1.0e-12,
      rtol=0.0,
    )
    guard @framework.LatticeShortRateModelEngine::lattice(engine)
      is Some(lattice) else {
      fail("expected the original explicit-grid lattice")
    }
    quote.set_value(0.05)
    @testkit.assert_golden(
      plain_bond.settlement_value(),
      npv / curve.get().discount(settlement),
      atol=1.0e-12,
      rtol=0.0,
    )
    guard @framework.LatticeShortRateModelEngine::lattice(engine)
      is Some(updated) else {
      fail("expected a rebuilt explicit-grid lattice")
    }
    assert_false(
      physical_equal(
        @lattice.Lattice::identity(lattice),
        @lattice.Lattice::identity(updated),
      ),
    )
  })
}
