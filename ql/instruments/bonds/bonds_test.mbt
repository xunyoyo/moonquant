// Ported from QuantLib v1.44 test-suite/bonds.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005 StatPro Italia srl
// Copyright (C) 2007, 2012 Ferdinando Ametrano
// Copyright (C) 2007, 2009 Piter Dias

///|
fn bonds_test_calendar() -> @time.Calendar {
  let implementation : &@time.CalendarImpl = @calendars.TARGET::new()
  @time.Calendar::new(implementation=Some(implementation))
}

///|
fn bonds_test_curve(
  date : @time.Date,
  rate : Double,
  day_counter : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    date, rate, day_counter,
  )
  let handle = @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
    @observe.Observable::node(curve)
  })
  handle.link_to(Some(curve))
  handle
}

///|
fn task_bonds_schedule(
  start : @time.Date,
  end : @time.Date,
  tenor : @time.Period,
  calendar : @time.Calendar,
  rule : @time.DateGeneration,
  end_of_month : Bool,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.Schedule::new(
    start,
    end,
    tenor,
    calendar,
    @time.Unadjusted,
    @time.Unadjusted,
    rule,
    end_of_month,
  )
}

///|
fn task_assert_abs_close(
  actual : Double,
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
}

///|
test "bonds.cpp::testAtmRate" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = bonds_test_calendar()
    let settlement_days = 3
    let coupons = [0.02, 0.05, 0.08]
    let frequencies = [@time.Semiannual, @time.Annual]
    let day_counter = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
    let curve = bonds_test_curve(
      today,
      0.03,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let engine = @bonds.DiscountingBondEngine::new(discount_curve=curve)
    for issue_month in [-24, -18, -12, -6, 0, 6, 12, 18, 24] {
      for length in [3, 5, 10, 15, 20] {
        for coupon in coupons {
          for frequency in frequencies {
            let issue = calendar.advance(today, issue_month, @time.Months)
            let maturity = calendar.advance(issue, length, @time.Years)
            let schedule = task_bonds_schedule(
              issue,
              maturity,
              @time.Period::from_frequency(frequency),
              calendar,
              @time.Backward,
              false,
            )
            let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
              settlement_days,
              1000000.0,
              schedule,
              [coupon],
              day_counter,
              payment_convention=@time.ModifiedFollowing,
              issue_date=issue,
            )
            @bonds.set_bond_pricing_engine(bond, engine)
            let settlement = bond.settlement_date()
            let clean = @bonds.BondFunctions::cleanPrice(bond, curve.get())
            let clean_atm = @bonds.BondFunctions::atmRate(
              bond,
              curve.get(),
              settlement_date=settlement,
              price=@bonds.BondPrice::new(clean, @bonds.Clean),
            )
            task_assert_abs_close(clean_atm, coupon, 1.0e-7)
            let dirty = @bonds.BondFunctions::dirtyPrice(bond, curve.get())
            let dirty_atm = @bonds.BondFunctions::atmRate(
              bond,
              curve.get(),
              settlement_date=settlement,
              price=@bonds.BondPrice::new(dirty, @bonds.Dirty),
            )
            task_assert_abs_close(dirty_atm, coupon, 1.0e-7)
          }
        }
      }
    }
  })
}

///|
test "bonds.cpp::testRiskyBondWithGivenDates" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2005, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let actual360 = @daycounters.Actual360::new().to_day_counter()
    let default_curve : &@credit.DefaultProbabilityTermStructure = @credit.FlatHazardRate::with_reference_date(
      today,
      @quotes.Value(0.1),
      actual360,
    )
    let default_handle = @observe.Handle::new(fn(
      curve : &@credit.DefaultProbabilityTermStructure,
    ) {
      @observe.Observable::node(curve)
    })
    default_handle.link_to(Some(default_curve))
    let risk_free = bonds_test_curve(today, 0.02, actual360)
    let calendar_impl : &@time.CalendarImpl = @calendars.UnitedStates::new(
      market=@calendars.GovernmentBond,
    )
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let schedule = task_bonds_schedule(
      @time.Date::new(2004, 11, 30),
      @time.Date::new(2008, 11, 30),
      @time.Period::new(6, @time.Months),
      calendar,
      @time.Backward,
      false,
    )
    let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule,
      [0.02875, 0.03, 0.03125, 0.0325],
      @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter(),
      payment_convention=@time.ModifiedFollowing,
      redemption=100.0,
      issue_date=@time.Date::new(2004, 11, 20),
    )
    let engine = @bonds.RiskyBondEngine::new(default_handle, 0.4, risk_free)
    @bonds.set_bond_pricing_engine(bond, engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(bond),
      888458.819055,
      atol=1.0e-6,
      rtol=0.0,
    )
    @testkit.assert_golden(bond.clean_price(), 87.407883, atol=1.0e-6, rtol=0.0)
  })
}

///|
test "bonds.cpp::testBasisPointValue" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 29)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Thirty360::new(@daycounters.USA).to_day_counter()
    let calendar_impl : &@time.CalendarImpl = @calendars.UnitedStates::new(
      market=@calendars.GovernmentBond,
    )
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let schedule = task_bonds_schedule(
      @time.Date::new(2023, 11, 15),
      @time.Date::new(2033, 8, 15),
      @time.Period::new(6, @time.Months),
      calendar,
      @time.Forward,
      false,
    )
    let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule,
      [0.045],
      day_counter,
      payment_convention=@time.Unadjusted,
    )
    let settlement = bond.settlement_date()
    let market_price = @bonds.BondPrice::new(102.890625, @bonds.Clean)
    let yield_rate = @bonds.BondFunctions::yield_rate(
      bond,
      market_price,
      day_counter,
      @curvebase.Compounded,
      @time.Semiannual,
    )
    task_assert_abs_close(yield_rate, 0.041301, 1.0e-6)
    for
      (date, expected_bpv, expected_yvbp) in [
        (@base.null(), -795.098043, -0.0012571287),
        (settlement, -795.098043, -0.0012571287),
        (@time.Date::new(2024, 2, 12), -792.789400, -0.0012607913),
      ] {
      let bpv = @bonds.BondFunctions::basisPointValue_with_rate(
        bond,
        yield_rate,
        day_counter,
        @curvebase.Compounded,
        @time.Semiannual,
        settlement_date=date,
      )
      task_assert_abs_close(bpv, expected_bpv, 1.0e-6)
      let bpv_rate = @bonds.BondFunctions::basisPointValue(
        bond,
        @curvebase.InterestRate::from_rate(
          yield_rate,
          day_counter,
          @curvebase.Compounded,
          @time.Semiannual,
        ),
        settlement_date=date,
      )
      task_assert_abs_close(bpv_rate, expected_bpv, 1.0e-6)
      let clean1 = @bonds.BondFunctions::cleanPrice_with_rate(
        bond,
        yield_rate,
        day_counter,
        @curvebase.Compounded,
        @time.Semiannual,
        settlement_date=date,
      )
      let clean2 = @bonds.BondFunctions::cleanPrice_with_rate(
        bond,
        yield_rate + 0.0001,
        day_counter,
        @curvebase.Compounded,
        @time.Semiannual,
        settlement_date=date,
      )
      task_assert_abs_close(bpv, (clean2 - clean1) * 10000.0, 1.0e-3)
      let yvbp = @bonds.BondFunctions::yieldValueBasisPoint_with_rate(
          bond,
          yield_rate,
          day_counter,
          @curvebase.Compounded,
          @time.Semiannual,
          settlement_date=date,
        ) *
        1000000.0
      task_assert_abs_close(yvbp, expected_yvbp, 1.0e-6)
      let yvbp_rate = @bonds.BondFunctions::yieldValueBasisPoint(
          bond,
          @curvebase.InterestRate::from_rate(
            yield_rate,
            day_counter,
            @curvebase.Compounded,
            @time.Semiannual,
          ),
          settlement_date=date,
        ) *
        1000000.0
      task_assert_abs_close(yvbp_rate, expected_yvbp, 1.0e-6)
    }
  })
}

///|
test "bonds.cpp::testCachedZero" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2004, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar_impl : &@time.CalendarImpl = @calendars.UnitedStates::new(
      market=@calendars.GovernmentBond,
    )
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let curve = bonds_test_curve(
      today,
      0.03,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let engine = @bonds.DiscountingBondEngine::new(discount_curve=curve)
    for
      (maturity, expected) in [
        (@time.Date::new(2008, 11, 30), 88.551726),
        (@time.Date::new(2007, 11, 30), 91.278949),
        (@time.Date::new(2006, 11, 30), 94.098006),
      ] {
      let bond : &@bonds.Bond = @bonds.ZeroCouponBond::new(
        1,
        calendar,
        1000000.0,
        maturity,
        payment_convention=@time.ModifiedFollowing,
        issue_date=@time.Date::new(2004, 11, 30),
      )
      @bonds.set_bond_pricing_engine(bond, engine)
      task_assert_abs_close(bond.clean_price(), expected, 1.0e-6)
    }
  })
}

///|
test "bonds.cpp::testCachedFixed" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2004, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar_impl : &@time.CalendarImpl = @calendars.UnitedStates::new(
      market=@calendars.GovernmentBond,
    )
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let schedule = task_bonds_schedule(
      @time.Date::new(2004, 11, 30),
      @time.Date::new(2008, 11, 30),
      @time.Period::new(6, @time.Months),
      calendar,
      @time.Backward,
      false,
    )
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ISMA,
      schedule~,
    ).to_day_counter()
    let curve = bonds_test_curve(
      today,
      0.03,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let engine = @bonds.DiscountingBondEngine::new(discount_curve=curve)
    let bond1 : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule,
      [0.02875],
      day_counter,
      payment_convention=@time.ModifiedFollowing,
      issue_date=@time.Date::new(2004, 11, 30),
    )
    @bonds.set_bond_pricing_engine(bond1, engine)
    task_assert_abs_close(bond1.clean_price(), 99.298100, 1.0e-6)
    let bond2 : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule,
      [0.02875, 0.03, 0.03125, 0.0325],
      day_counter,
      payment_convention=@time.ModifiedFollowing,
      issue_date=@time.Date::new(2004, 11, 30),
    )
    @bonds.set_bond_pricing_engine(bond2, engine)
    task_assert_abs_close(bond2.clean_price(), 100.334149, 1.0e-6)
    let stub_schedule = @schedules.Schedule::new(
      @time.Date::new(2004, 11, 30),
      @time.Date::new(2009, 3, 30),
      @time.Period::new(6, @time.Months),
      calendar,
      @time.Unadjusted,
      @time.Unadjusted,
      @time.Backward,
      false,
      next_to_last_date=@time.Date::new(2008, 11, 30),
    )
    let bond3 : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      stub_schedule,
      [0.02875, 0.03, 0.03125, 0.0325],
      @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter(),
      payment_convention=@time.ModifiedFollowing,
      issue_date=@time.Date::new(2004, 11, 30),
    )
    @bonds.set_bond_pricing_engine(bond3, engine)
    task_assert_abs_close(bond3.clean_price(), 100.382794, 1.0e-6)
  })
}

///|
test "bonds.cpp::testThirty360BondWithSettlementOn31st" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2017, 7, 28)))
    let calendar_impl : &@time.CalendarImpl = @calendars.UnitedStates::new(
      market=@calendars.GovernmentBond,
    )
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let dated = @time.Date::new(2014, 2, 13)
    let maturity = @time.Date::new(2018, 8, 13)
    let settlement = @time.Date::new(2017, 7, 31)
    let day_counter = @daycounters.Thirty360::new(@daycounters.USA).to_day_counter()
    let schedule = task_bonds_schedule(
      dated,
      maturity,
      @time.Period::new(6, @time.Months),
      calendar,
      @time.Forward,
      false,
    )
    let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      100.0,
      schedule,
      [0.015],
      day_counter,
      payment_convention=@time.Unadjusted,
    )
    let price = @bonds.BondPrice::new(100.0, @bonds.Clean)
    let y = @bonds.BondFunctions::yield_rate(
      bond,
      price,
      day_counter,
      @curvebase.Compounded,
      @time.Semiannual,
      settlement_date=settlement,
    )
    task_assert_abs_close(y, 0.015, 1.0e-4)
    let ir = @curvebase.InterestRate::from_rate(
      y,
      day_counter,
      @curvebase.Compounded,
      @time.Semiannual,
    )
    task_assert_abs_close(
      @bonds.BondFunctions::duration(
        bond,
        ir,
        duration_type=@core.Macaulay,
        settlement_date=settlement,
      ),
      1.022,
      1.0e-3,
    )
    task_assert_abs_close(
      @bonds.BondFunctions::convexity(bond, ir, settlement_date=settlement) /
      100.0,
      0.015,
      1.0e-3,
    )
    task_assert_abs_close(
      @bonds.BondFunctions::accruedAmount(bond, settlement_date=settlement),
      0.7,
      1.0e-6,
    )
  })
}

///|
test "bonds.cpp::testFixedRateBondWithArbitrarySchedule" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let schedule = @schedules.Schedule::from_dates(
      [
        @time.Date::new(2019, 2, 1),
        @time.Date::new(2019, 2, 7),
        @time.Date::new(2019, 4, 1),
        @time.Date::new(2019, 5, 27),
      ],
      calendar~,
      convention=@time.Unadjusted,
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let bond = @bonds.FixedRateBond::new(
      3,
      100.0,
      schedule,
      [0.01],
      day_counter,
    )
    assert_true(bond.frequency() == @time.NoFrequency)
    let bond : &@bonds.Bond = bond
    let curve = bonds_test_curve(
      today,
      0.03,
      @daycounters.Actual360::new().to_day_counter(),
    )
    @bonds.set_bond_pricing_engine(
      bond,
      @bonds.DiscountingBondEngine::new(discount_curve=curve),
    )
    ignore(bond.clean_price())
  })
}

///|
test "bonds.cpp::testYieldInFinalCouponPeriod" {
  @observe.with_saved_settings(fn() raise {
    let issue = @time.Date::new(2016, 6, 1)
    let maturity = @time.Date::new(2026, 6, 1)
    let settlement = @time.Date::new(2026, 3, 5)
    let calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let schedule = task_bonds_schedule(
      issue,
      maturity,
      @time.Period::new(6, @time.Months),
      calendar,
      @time.Backward,
      false,
    )
    let day_counter = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
    let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
      0,
      100.0,
      schedule,
      [0.02125],
      day_counter,
      payment_convention=@time.Unadjusted,
      issue_date=issue,
    )
    let price = @bonds.BondPrice::new(100.185, @bonds.Clean)
    let yield_stc = @bonds.BondFunctions::yield_rate(
      bond,
      price,
      day_counter,
      @curvebase.SimpleThenCompounded,
      @time.Semiannual,
      settlement_date=settlement,
    )
    task_assert_abs_close(yield_stc, 0.013498678862, 1.0e-9)
    let yield_cts = @bonds.BondFunctions::yield_rate(
      bond,
      price,
      day_counter,
      @curvebase.CompoundedThenSimple,
      @time.Semiannual,
      settlement_date=settlement,
    )
    task_assert_abs_close(yield_cts, 0.013498678862, 1.0e-9)
  })
}

///|
test "bonds.cpp::testFixingConvention" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar_impl : &@time.CalendarImpl = @calendars.Australia::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let schedule = task_bonds_schedule(
      @time.Date::new(2024, 3, 22),
      @time.Date::new(2024, 12, 22),
      @time.Period::new(3, @time.Months),
      calendar,
      @time.Forward,
      false,
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = bonds_test_curve(today, 0.05, day_counter)
    let index = @ibor.AUDLibor::new(
      @time.Period::new(3, @time.Months),
      forwarding=curve,
    ).as_ibor_index()
    let bond_preceding : &@bonds.Bond = @bonds.FloatingRateBond::new(
      0,
      100.0,
      schedule,
      index,
      day_counter,
      payment_convention=@time.Following,
      fixing_days=0,
    )
    let bond_following : &@bonds.Bond = @bonds.FloatingRateBond::new(
      0,
      100.0,
      schedule,
      index,
      day_counter,
      payment_convention=@time.Following,
      fixing_days=0,
      gearings=[1.0],
      spreads=[0.0],
      fixing_convention=@time.Following,
    )
    let accrual_start = @time.Date::new(2024, 6, 22)
    let expected_preceding = @time.Date::new(2024, 6, 21)
    let expected_following = @time.Date::new(2024, 6, 24)
    let mut preceding : &@coupons_swaps.FloatingRateCoupon? = None
    for cashflow in bond_preceding.cashflows() {
      match @coupons_swaps.as_floating_rate_coupon(cashflow) {
        Some(coupon) if @core.Coupon::accrual_start_date(coupon) ==
          accrual_start => preceding = Some(coupon)
        _ => ()
      }
    }
    let mut following : &@coupons_swaps.FloatingRateCoupon? = None
    for cashflow in bond_following.cashflows() {
      match @coupons_swaps.as_floating_rate_coupon(cashflow) {
        Some(coupon) if @core.Coupon::accrual_start_date(coupon) ==
          accrual_start => following = Some(coupon)
        _ => ()
      }
    }
    match preceding {
      Some(cashflow) => {
        let coupon = @coupons_swaps.as_floating_rate_coupon(cashflow).unwrap()
        assert_eq(
          @coupons_swaps.FloatingRateCoupon::fixingDate(coupon),
          expected_preceding,
        )
      }
      None => fail("missing preceding floating coupon")
    }
    match following {
      Some(cashflow) => {
        let coupon = @coupons_swaps.as_floating_rate_coupon(cashflow).unwrap()
        assert_eq(
          @coupons_swaps.FloatingRateCoupon::fixingDate(coupon),
          expected_following,
        )
      }
      None => fail("missing following floating coupon")
    }
  })
}

///|
test "bonds.cpp::testBondFromScheduleWithDateVector" {
  @observe.with_saved_settings(fn() raise {
    let calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let today = @time.Date::new(2015, 9, 7)
    @observe.Settings::set(evaluation_date=Some(today))
    let issue = @time.Date::new(2012, 6, 29)
    let maturity = @time.Date::new(2048, 2, 29)
    let initial_schedule = task_bonds_schedule(
      issue,
      maturity,
      @time.Period::new(6, @time.Months),
      calendar,
      @time.Backward,
      true,
    )
    let dates = initial_schedule
      .dates()
      .map(fn(date) {
        if date.month() == 2 && date.day() == 29 {
          @time.Date::new(date.year(), 2, 28)
        } else {
          date
        }
      })
    let schedule = @schedules.Schedule::from_dates(
      dates,
      calendar~,
      convention=@time.Unadjusted,
      termination_date_convention=@time.Unadjusted,
      tenor=@time.Period::new(6, @time.Months),
      rule=@time.Backward,
      end_of_month=true,
      is_regular=initial_schedule.regularity(),
    )
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.Bond,
      schedule~,
    ).to_day_counter()
    let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
      0,
      100.0,
      schedule,
      [0.0875],
      day_counter,
      payment_convention=@time.Following,
      issue_date=issue,
      payment_calendar=calendar,
      ex_coupon_period=@time.Period::new(10, @time.Days),
      ex_coupon_calendar=calendar,
      ex_coupon_convention=@time.Unadjusted,
    )
    let settlement = calendar.advance(today, 3, @time.Days)
    let interest_rate = @curvebase.InterestRate::from_rate(
      0.09185,
      day_counter,
      @curvebase.Compounded,
      @time.Semiannual,
    )
    task_assert_abs_close(
      @bonds.BondFunctions::dirtyPrice_at_yield(
        bond,
        interest_rate,
        settlement_date=settlement,
      ),
      95.75706,
      1.0e-5,
    )
  })
}

///|
test "bonds.cpp::testTheoretical" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = bonds_test_calendar()
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    for length in [3, 5, 10, 15, 20] {
      for coupon in [0.02, 0.05, 0.08] {
        for frequency in [@time.Semiannual, @time.Annual] {
          let maturity = calendar.advance(today, length, @time.Years)
          let schedule = task_bonds_schedule(
            today,
            maturity,
            @time.Period::from_frequency(frequency),
            calendar,
            @time.Backward,
            false,
          )
          let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
            3,
            1000000.0,
            schedule,
            [coupon],
            day_counter,
            payment_convention=@time.ModifiedFollowing,
            issue_date=today,
          )
          let quote = @quotes.SimpleQuote::new(Some(0.0))
          let quote_view : &@quotes.Quote = quote
          let quote_handle = @quotes.quote_handle(quote_view)
          let yield_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
            today,
            quote_handle,
            day_counter~,
          )
          let discount_curve = @observe.Handle::new(fn(
            curve : &@yield.YieldTermStructure,
          ) {
            @observe.Observable::node(curve)
          })
          discount_curve.link_to(Some(yield_curve))
          let engine = @bonds.DiscountingBondEngine::new(discount_curve~)
          @bonds.set_bond_pricing_engine(bond, engine)
          for rate in [0.03, 0.04, 0.05, 0.06, 0.07] {
            quote.set_value(rate)
            let expected = @bonds.BondFunctions::cleanPrice_with_rate(
              bond,
              rate,
              day_counter,
              @curvebase.Continuous,
              frequency,
            )
            task_assert_abs_close(bond.clean_price(), expected, 1.0e-7)
            let settlement = bond.settlement_date()
            let clean_yield = @bonds.BondFunctions::yield_rate(
              bond,
              @bonds.BondPrice::new(bond.clean_price(), @bonds.Clean),
              day_counter,
              @curvebase.Continuous,
              frequency,
              settlement_date=settlement,
              accuracy=1.0e-7,
              max_iterations=100,
            )
            task_assert_abs_close(clean_yield, rate, 1.0e-7)
            let expected_dirty = @bonds.BondFunctions::dirtyPrice_with_rate(
              bond,
              rate,
              day_counter,
              @curvebase.Continuous,
              frequency,
            )
            task_assert_abs_close(bond.dirty_price(), expected_dirty, 1.0e-7)
            let dirty_yield = @bonds.BondFunctions::yield_rate(
              bond,
              @bonds.BondPrice::new(bond.dirty_price(), @bonds.Dirty),
              day_counter,
              @curvebase.Continuous,
              frequency,
              settlement_date=settlement,
              accuracy=1.0e-7,
              max_iterations=100,
              guess=0.05,
            )
            task_assert_abs_close(dirty_yield, rate, 1.0e-7)
          }
        }
      }
    }
  })
}

///|
test "bonds.cpp::testYield" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = bonds_test_calendar()
    let day_counter = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
    for issue_month in [-24, -18, -12, -6, 0, 6, 12, 18, 24] {
      for length in [3, 5, 10, 15, 20] {
        for coupon in [0.02, 0.05, 0.08] {
          for frequency in [@time.Semiannual, @time.Annual] {
            let issue = calendar.advance(today, issue_month, @time.Months)
            let maturity = calendar.advance(issue, length, @time.Years)
            let schedule = task_bonds_schedule(
              issue,
              maturity,
              @time.Period::from_frequency(frequency),
              calendar,
              @time.Backward,
              false,
            )
            let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
              3,
              1000000.0,
              schedule,
              [coupon],
              day_counter,
              payment_convention=@time.ModifiedFollowing,
              issue_date=issue,
            )
            for rate in [0.03, 0.04, 0.05, 0.06, 0.07] {
              for compounding in [@curvebase.Compounded, @curvebase.Continuous] {
                let clean = @bonds.BondFunctions::cleanPrice_with_rate(
                  bond, rate, day_counter, compounding, frequency,
                )
                let clean_yield = @bonds.BondFunctions::yield_rate(
                  bond,
                  @bonds.BondPrice::new(clean, @bonds.Clean),
                  day_counter,
                  compounding,
                  frequency,
                  accuracy=1.0e-7,
                  max_iterations=100,
                  guess=0.05,
                )
                if (rate - clean_yield).abs() > 1.0e-7 {
                  let repriced = @bonds.BondFunctions::cleanPrice_with_rate(
                    bond, clean_yield, day_counter, compounding, frequency,
                  )
                  @testkit.assert_close_fraction(clean, repriced, 1.0e-7)
                }
                let dirty = @bonds.BondFunctions::dirtyPrice_with_rate(
                  bond, rate, day_counter, compounding, frequency,
                )
                let dirty_yield = @bonds.BondFunctions::yield_rate(
                  bond,
                  @bonds.BondPrice::new(dirty, @bonds.Dirty),
                  day_counter,
                  compounding,
                  frequency,
                  accuracy=1.0e-7,
                  max_iterations=100,
                  guess=0.05,
                )
                if (rate - dirty_yield).abs() > 1.0e-7 {
                  let repriced = @bonds.BondFunctions::dirtyPrice_with_rate(
                    bond, dirty_yield, day_counter, compounding, frequency,
                  )
                  @testkit.assert_close_fraction(dirty, repriced, 1.0e-7)
                }
              }
            }
          }
        }
      }
    }
  })
}

///|
test "bonds.cpp::testCachedFloating" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2004, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar_impl : &@time.CalendarImpl = @calendars.UnitedStates::new(
      market=@calendars.GovernmentBond,
    )
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let actual360 = @daycounters.Actual360::new().to_day_counter()
    let curve_risk_free = bonds_test_curve(today, 0.025, actual360)
    let curve_discount = bonds_test_curve(today, 0.03, actual360)
    let index = @ibor.USDLibor::new(
      @time.Period::new(6, @time.Months),
      forwarding=curve_risk_free,
    ).as_ibor_index()
    let pricer = @coupons_swaps.BlackIborCouponPricer::new()
    let schedule = @schedules.Schedule::new(
      @time.Date::new(2004, 11, 30),
      @time.Date::new(2008, 11, 30),
      @time.Period::new(6, @time.Months),
      calendar,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      @time.Backward,
      false,
    )
    let day_counter = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
    let bond1 : &@bonds.Bond = @bonds.FloatingRateBond::new(
      1,
      1000000.0,
      schedule,
      index,
      day_counter,
      payment_convention=@time.ModifiedFollowing,
      fixing_days=1,
      issue_date=@time.Date::new(2004, 11, 30),
    )
    let engine_rf = @bonds.DiscountingBondEngine::new(
      discount_curve=curve_risk_free,
    )
    @bonds.set_bond_pricing_engine(bond1, engine_rf)
    @coupons_swaps.setCouponPricer(bond1.cashflows(), pricer)
    let at_par = @coupons_swaps.usingAtParCoupons()
    let expected1 = if at_par { 99.874646 } else { 99.874645 }
    task_assert_abs_close(bond1.clean_price(), expected1, 1.0e-6)
    let bond2 : &@bonds.Bond = @bonds.FloatingRateBond::new(
      1,
      1000000.0,
      schedule,
      index,
      day_counter,
      payment_convention=@time.ModifiedFollowing,
      fixing_days=1,
      issue_date=@time.Date::new(2004, 11, 30),
    )
    let engine_discount = @bonds.DiscountingBondEngine::new(
      discount_curve=curve_discount,
    )
    @bonds.set_bond_pricing_engine(bond2, engine_discount)
    @coupons_swaps.setCouponPricer(bond2.cashflows(), pricer)
    task_assert_abs_close(bond2.clean_price(), 97.955904, 1.0e-6)
    let spreads = [0.001, 0.0012, 0.0014, 0.0016]
    let bond3 : &@bonds.Bond = @bonds.FloatingRateBond::new(
      1,
      1000000.0,
      schedule,
      index,
      day_counter,
      payment_convention=@time.ModifiedFollowing,
      fixing_days=1,
      spreads~,
      issue_date=@time.Date::new(2004, 11, 30),
    )
    @bonds.set_bond_pricing_engine(bond3, engine_discount)
    @coupons_swaps.setCouponPricer(bond3.cashflows(), pricer)
    let expected3 = if at_par { 98.495459 } else { 98.495458 }
    task_assert_abs_close(bond3.clean_price(), expected3, 1.0e-6)
    let schedule4 = @schedules.Schedule::new(
      @time.Date::new(2003, 11, 26),
      @time.Date::new(2007, 11, 26),
      @time.Period::new(6, @time.Months),
      calendar,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      @time.Backward,
      false,
    )
    let bond4 : &@bonds.Bond = @bonds.FloatingRateBond::new(
      1,
      1000000.0,
      schedule4,
      index,
      day_counter,
      payment_convention=@time.ModifiedFollowing,
      fixing_days=1,
      spreads~,
      issue_date=@time.Date::new(2004, 10, 29),
      ex_coupon_period=@time.Period::new(6, @time.Days),
    )
    @curvebase.Index::add_fixing(index, @time.Date::new(2004, 5, 25), 0.0402)
    @bonds.set_bond_pricing_engine(bond4, engine_discount)
    @coupons_swaps.setCouponPricer(bond4.cashflows(), pricer)
    let expected4 = if at_par { 98.892055 } else { 98.892346 }
    task_assert_abs_close(bond4.clean_price(), expected4, 1.0e-6)
  })
}

///|
test "bonds.cpp::testExCouponGilt" {
  @observe.with_saved_settings(fn() raise {
    let calendar_impl : &@time.CalendarImpl = @calendars.UnitedKingdom::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let issue = @time.Date::new(1996, 2, 29)
    let first_coupon = @time.Date::new(1996, 6, 7)
    let maturity = @time.Date::new(2021, 6, 7)
    let schedule_calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let schedule_calendar = @time.Calendar::new(
      implementation=Some(schedule_calendar_impl),
    )
    let schedule = @schedules.Schedule::new(
      issue,
      maturity,
      @time.Period::new(6, @time.Months),
      schedule_calendar,
      @time.Unadjusted,
      @time.Unadjusted,
      @time.Forward,
      true,
      first_date=first_coupon,
    )
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ISMA,
      schedule~,
    ).to_day_counter()
    let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
      3,
      100.0,
      schedule,
      [0.08],
      day_counter,
      payment_convention=@time.Unadjusted,
      issue_date=issue,
      payment_calendar=calendar,
      ex_coupon_period=@time.Period::new(6, @time.Days),
      ex_coupon_calendar=calendar,
    )
    let periods = [
      (
        @time.Date::new(2013, 5, 29),
        3.8021978,
        106.8021978,
        0.0749518,
        5.6760445,
        42.1531486,
      ),
      (
        @time.Date::new(2013, 5, 30),
        -0.1758242,
        102.8241758,
        0.0749618,
        5.8928163,
        43.7562186,
      ),
      (
        @time.Date::new(2013, 5, 31),
        -0.1538462,
        102.8461538,
        0.0749599,
        5.8901860,
        43.7239438,
      ),
    ]
    let dc = day_counter
    for
      (
        settlement,
        expected_accrued,
        expected_npv,
        expected_yield,
        expected_duration,
        expected_convexity,
      ) in periods {
      let accrued = @bonds.BondFunctions::accruedAmount(
        bond,
        settlement_date=settlement,
      )
      task_assert_abs_close(accrued, expected_accrued, 1.0e-6)
      let npv = 103.0 + accrued
      task_assert_abs_close(npv, expected_npv, 1.0e-6)
      let yield_rate = @bonds.BondFunctions::yield_rate(
        bond,
        @bonds.BondPrice::new(npv, @bonds.Dirty),
        dc,
        @curvebase.Compounded,
        @time.Semiannual,
        settlement_date=settlement,
      )
      task_assert_abs_close(yield_rate, expected_yield, 1.0e-6)
      let ir = @curvebase.InterestRate::from_rate(
        yield_rate,
        dc,
        @curvebase.Compounded,
        @time.Semiannual,
      )
      task_assert_abs_close(
        @bonds.BondFunctions::duration(
          bond,
          ir,
          duration_type=@core.Modified,
          settlement_date=settlement,
        ),
        expected_duration,
        1.0e-6,
      )
      task_assert_abs_close(
        @bonds.BondFunctions::convexity(bond, ir, settlement_date=settlement),
        expected_convexity,
        1.0e-6,
      )
      let calculated_npv = @bonds.BondFunctions::dirtyPrice_at_yield(
        bond,
        ir,
        settlement_date=settlement,
      )
      task_assert_abs_close(calculated_npv, expected_npv, 1.0e-6)
      task_assert_abs_close(calculated_npv - accrued, 103.0, 1.0e-6)
    }
  })
}

///|
test "bonds.cpp::testExCouponAustralianBond" {
  @observe.with_saved_settings(fn() raise {
    let calendar_impl : &@time.CalendarImpl = @calendars.Australia::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let schedule_calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let schedule_calendar = @time.Calendar::new(
      implementation=Some(schedule_calendar_impl),
    )
    let issue = @time.Date::new(2004, 6, 10)
    let start = @time.Date::new(2004, 2, 15)
    let first_coupon = @time.Date::new(2004, 8, 15)
    let maturity = @time.Date::new(2017, 2, 15)
    let schedule = @schedules.Schedule::new(
      start,
      maturity,
      @time.Period::new(6, @time.Months),
      schedule_calendar,
      @time.Unadjusted,
      @time.Unadjusted,
      @time.Forward,
      true,
      first_date=first_coupon,
    )
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ISMA,
      schedule~,
    ).to_day_counter()
    let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
      3,
      100.0,
      schedule,
      [0.06],
      day_counter,
      payment_convention=@time.Unadjusted,
      issue_date=issue,
      payment_calendar=calendar,
      ex_coupon_period=@time.Period::new(7, @time.Days),
      ex_coupon_calendar=schedule_calendar,
    )
    let periods = [
      (@time.Date::new(2014, 8, 7), 2.8670, 105.867, 0.04723, 2.26276, 6.54870),
      (
        @time.Date::new(2014, 8, 8),
        -0.1160,
        102.884,
        0.047235,
        2.32536,
        6.72531,
      ),
      (
        @time.Date::new(2014, 8, 11),
        -0.0660,
        102.934,
        0.04719,
        2.31732,
        6.68407,
      ),
    ]
    for
      (
        settlement,
        expected_accrued,
        expected_npv,
        expected_yield,
        expected_duration,
        expected_convexity,
      ) in periods {
      let accrued = @bonds.BondFunctions::accruedAmount(
        bond,
        settlement_date=settlement,
      )
      task_assert_abs_close(accrued, expected_accrued, 1.0e-3)
      let npv = 103.0 + accrued
      task_assert_abs_close(npv, expected_npv, 1.0e-3)
      let yield_rate = @bonds.BondFunctions::yield_rate(
        bond,
        @bonds.BondPrice::new(npv, @bonds.Dirty),
        day_counter,
        @curvebase.Compounded,
        @time.Semiannual,
        settlement_date=settlement,
      )
      task_assert_abs_close(yield_rate, expected_yield, 1.0e-5)
      let ir = @curvebase.InterestRate::from_rate(
        yield_rate,
        day_counter,
        @curvebase.Compounded,
        @time.Semiannual,
      )
      task_assert_abs_close(
        @bonds.BondFunctions::duration(
          bond,
          ir,
          duration_type=@core.Modified,
          settlement_date=settlement,
        ),
        expected_duration,
        1.0e-5,
      )
      task_assert_abs_close(
        @bonds.BondFunctions::convexity(bond, ir, settlement_date=settlement),
        expected_convexity,
        1.0e-4,
      )
      let calculated_npv = @bonds.BondFunctions::dirtyPrice_at_yield(
        bond,
        ir,
        settlement_date=settlement,
      )
      task_assert_abs_close(calculated_npv, expected_npv, 1.0e-3)
      task_assert_abs_close(calculated_npv - accrued, 103.0, 1.0e-3)
    }
  })
}

///|
test "bonds.cpp::testFixedBondWithGivenDates" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2004, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar_impl : &@time.CalendarImpl = @calendars.UnitedStates::new(
      market=@calendars.GovernmentBond,
    )
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let curve = bonds_test_curve(
      today,
      0.03,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let engine = @bonds.DiscountingBondEngine::new(discount_curve=curve)
    let start = @time.Date::new(2004, 11, 30)
    let end = @time.Date::new(2008, 11, 30)
    let tenor = @time.Period::new(6, @time.Months)
    let schedule = task_bonds_schedule(
      start,
      end,
      tenor,
      calendar,
      @time.Backward,
      false,
    )
    let schedule_copy = @schedules.Schedule::from_dates(
      schedule.dates(),
      calendar~,
      convention=@time.Unadjusted,
      termination_date_convention=@time.Unadjusted,
      tenor~,
      rule=@time.Backward,
      end_of_month=false,
      is_regular=schedule.regularity(),
    )
    let day_counter = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
    let bond1 : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule,
      [0.02875],
      day_counter,
      payment_convention=@time.ModifiedFollowing,
      issue_date=start,
    )
    let bond1_copy : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule_copy,
      [0.02875],
      day_counter,
      payment_convention=@time.ModifiedFollowing,
      issue_date=start,
    )
    @bonds.set_bond_pricing_engine(bond1, engine)
    @bonds.set_bond_pricing_engine(bond1_copy, engine)
    task_assert_abs_close(bond1.clean_price(), bond1_copy.clean_price(), 1.0e-6)
    let rates = [0.02875, 0.03, 0.03125, 0.0325]
    let bond2 : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule,
      rates,
      day_counter,
      payment_convention=@time.ModifiedFollowing,
      issue_date=start,
    )
    let bond2_copy : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule_copy,
      rates,
      day_counter,
      payment_convention=@time.ModifiedFollowing,
      issue_date=start,
    )
    @bonds.set_bond_pricing_engine(bond2, engine)
    @bonds.set_bond_pricing_engine(bond2_copy, engine)
    task_assert_abs_close(bond2.clean_price(), bond2_copy.clean_price(), 1.0e-6)
    let stub_end = @time.Date::new(2009, 3, 30)
    let stub = @schedules.Schedule::new(
      start,
      stub_end,
      tenor,
      calendar,
      @time.Unadjusted,
      @time.Unadjusted,
      @time.Backward,
      false,
      next_to_last_date=@time.Date::new(2008, 11, 30),
    )
    let stub_copy = @schedules.Schedule::from_dates(
      stub.dates(),
      calendar~,
      convention=@time.Unadjusted,
      termination_date_convention=@time.Unadjusted,
      tenor~,
      rule=@time.Backward,
      end_of_month=false,
      is_regular=stub.regularity(),
    )
    let actual360 = @daycounters.Actual360::new().to_day_counter()
    let bond3 : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      stub,
      rates,
      actual360,
      payment_convention=@time.ModifiedFollowing,
      issue_date=start,
    )
    let bond3_copy : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      stub_copy,
      rates,
      actual360,
      payment_convention=@time.ModifiedFollowing,
      issue_date=start,
    )
    @bonds.set_bond_pricing_engine(bond3, engine)
    @bonds.set_bond_pricing_engine(bond3_copy, engine)
    task_assert_abs_close(bond3.clean_price(), bond3_copy.clean_price(), 1.0e-6)
  })
}

///|
test "bonds.cpp::testBrazilianCached" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2007, 6, 6)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar_impl : &@time.CalendarImpl = @calendars.Brazil::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let issue = @time.Date::new(2007, 1, 1)
    let maturity_dates = [
      @time.Date::new(2008, 1, 1),
      @time.Date::new(2010, 1, 1),
      @time.Date::new(2010, 7, 1),
      @time.Date::new(2012, 1, 1),
      @time.Date::new(2014, 1, 1),
      @time.Date::new(2017, 1, 1),
    ]
    let yields = [0.114614, 0.105726, 0.105328, 0.104283, 0.103218, 0.102948]
    let expected_prices = [
      1034.63031372, 1030.09919487, 1029.98307160, 1028.13585068, 1028.33383817,
      1026.19716497,
    ]
    let thirty360 = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
    let coupon_rate = @curvebase.InterestRate::from_rate(
      0.1,
      thirty360,
      @curvebase.Compounded,
      @time.Annual,
    )
    let business252 = @daycounters.Business252::new(calendar~).to_day_counter()
    for i in 0..<maturity_dates.length() {
      let schedule = task_bonds_schedule(
        issue,
        maturity_dates[i],
        @time.Period::new(6, @time.Months),
        calendar,
        @time.Backward,
        false,
      )
      let cashflows = @core.FixedRateLeg::new(schedule)
        .with_notional(1000.0)
        .with_interest_rate(coupon_rate)
        .with_payment_adjustment(@time.Following)
        .build()
      let bond : &@bonds.Bond = @bonds.BondBase::new(
        1,
        calendar,
        issue_date=issue,
        coupons=cashflows,
      )
      let calculated = 1000.0 *
        (
          @bonds.BondFunctions::cleanPrice_with_rate(
            bond,
            yields[i],
            business252,
            @curvebase.Compounded,
            @time.Annual,
            settlement_date=today,
          ) +
          @bonds.BondFunctions::accruedAmount(bond, settlement_date=today)
        ) /
        100.0
      task_assert_abs_close(calculated, expected_prices[i], 1.0e-4)
    }
  })
}

///|
fn task_assert_yield_sensitivities(
  bond : &@bonds.Bond,
  day_counter : @time.DayCounter,
  settlement : @time.Date,
  rate : Double,
  compounding : @curvebase.Compounding,
) -> Unit raise {
  let shift = 1.0e-4
  let price = @bonds.BondFunctions::dirtyPrice_at_yield(
    bond,
    @curvebase.InterestRate::from_rate(
      rate,
      day_counter,
      compounding,
      @time.Semiannual,
    ),
    settlement_date=settlement,
  )
  let price_up = @bonds.BondFunctions::dirtyPrice_at_yield(
    bond,
    @curvebase.InterestRate::from_rate(
      rate + shift,
      day_counter,
      compounding,
      @time.Semiannual,
    ),
    settlement_date=settlement,
  )
  let price_down = @bonds.BondFunctions::dirtyPrice_at_yield(
    bond,
    @curvebase.InterestRate::from_rate(
      rate - shift,
      day_counter,
      compounding,
      @time.Semiannual,
    ),
    settlement_date=settlement,
  )
  let expected_duration = -(price_up - price_down) / (2.0 * shift * price)
  let expected_convexity = (price_up - 2.0 * price + price_down) /
    (shift * shift * price)
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate,
    day_counter,
    compounding,
    @time.Semiannual,
  )
  task_assert_abs_close(
    @bonds.BondFunctions::duration(
      bond,
      interest_rate,
      duration_type=@core.Modified,
      settlement_date=settlement,
    ),
    expected_duration,
    1.0e-7,
  )
  task_assert_abs_close(
    @bonds.BondFunctions::convexity(
      bond,
      interest_rate,
      settlement_date=settlement,
    ),
    expected_convexity,
    1.0e-5,
  )
}

///|
test "bonds.cpp::testYieldInFinalCouponPeriodWithLateRedemption" {
  @observe.with_saved_settings(fn() raise {
    let issue = @time.Date::new(2016, 6, 1)
    let maturity = @time.Date::new(2026, 6, 1)
    let settlement = @time.Date::new(2026, 3, 5)
    let redemption_date = maturity.add_days(3)
    let calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let schedule = task_bonds_schedule(
      issue,
      maturity,
      @time.Period::new(6, @time.Months),
      calendar,
      @time.Backward,
      false,
    )
    let day_counter = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
    let leg = @core.FixedRateLeg::new(schedule)
      .with_notional(100.0)
      .with_coupon_rate(0.02125, day_counter)
      .with_payment_adjustment(@time.Unadjusted)
      .build()
    leg.push(@core.Redemption::new(100.0, redemption_date))
    let bond : &@bonds.Bond = @bonds.BondBase::with_cashflows(
      0,
      calendar,
      100.0,
      redemption_date,
      issue_date=issue,
      cashflows=leg,
    )
    let price = @bonds.BondPrice::new(100.185, @bonds.Clean)
    let yield_stc = @bonds.BondFunctions::yield_rate(
      bond,
      price,
      day_counter,
      @curvebase.SimpleThenCompounded,
      @time.Semiannual,
      settlement_date=settlement,
    )
    task_assert_abs_close(yield_stc, 0.013059382713, 1.0e-9)
    let yield_cts = @bonds.BondFunctions::yield_rate(
      bond,
      price,
      day_counter,
      @curvebase.CompoundedThenSimple,
      @time.Semiannual,
      settlement_date=settlement,
    )
    task_assert_abs_close(yield_cts, 0.013079316928, 1.0e-9)
    task_assert_yield_sensitivities(
      bond,
      day_counter,
      settlement,
      yield_stc,
      @curvebase.SimpleThenCompounded,
    )
    task_assert_yield_sensitivities(
      bond,
      day_counter,
      settlement,
      yield_cts,
      @curvebase.CompoundedThenSimple,
    )
    let after_final_coupon = @time.Date::new(2026, 6, 2)
    let late_price = @bonds.BondPrice::new(99.99, @bonds.Clean)
    let late_stc = @bonds.BondFunctions::yield_rate(
      bond,
      late_price,
      day_counter,
      @curvebase.SimpleThenCompounded,
      @time.Semiannual,
      settlement_date=after_final_coupon,
    )
    task_assert_abs_close(late_stc, 0.018251825183, 1.0e-9)
    let late_cts = @bonds.BondFunctions::yield_rate(
      bond,
      late_price,
      day_counter,
      @curvebase.CompoundedThenSimple,
      @time.Semiannual,
      settlement_date=after_final_coupon,
    )
    task_assert_abs_close(late_cts, late_stc, 1.0e-12)
  })
}

///|
test "bonds.cpp::testYieldWithLongFirstCoupon" {
  @observe.with_saved_settings(fn() raise {
    let issue = @time.Date::new(2026, 1, 1)
    let schedule = @schedules.Schedule::from_dates([
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2027, 1, 1),
      @time.Date::new(2027, 7, 1),
      @time.Date::new(2028, 1, 1),
      @time.Date::new(2028, 7, 1),
      @time.Date::new(2029, 1, 1),
    ])
    let day_counter = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
    let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
      0,
      100.0,
      schedule,
      [0.05],
      day_counter,
      payment_convention=@time.Unadjusted,
      issue_date=issue,
    )
    task_check_long_first_coupon(
      bond, day_counter, issue, 0.0, 100.0, 99.9405116002,
    )
    task_check_long_first_coupon(
      bond,
      day_counter,
      @time.Date::new(2026, 4, 1),
      1.2328767123,
      99.9552420996,
      99.9320683103,
    )
  })
}

///|
test "bonds.cpp::testYieldWithLongFirstCouponAndQuasiPeriods" {
  @observe.with_saved_settings(fn() raise {
    let issue = @time.Date::new(2026, 1, 1)
    let schedule = @schedules.Schedule::from_dates(
      [
        issue,
        @time.Date::new(2027, 1, 1),
        @time.Date::new(2027, 7, 1),
        @time.Date::new(2028, 1, 1),
        @time.Date::new(2028, 7, 1),
        @time.Date::new(2029, 1, 1),
      ],
      convention=@time.Unadjusted,
      termination_date_convention=@time.Unadjusted,
      tenor=@time.Period::new(6, @time.Months),
      rule=@time.Backward,
      end_of_month=false,
      is_regular=[false, true, true, true, true],
    )
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ISMA,
      schedule~,
    ).to_day_counter()
    let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
      0,
      100.0,
      schedule,
      [0.05],
      day_counter,
      payment_convention=@time.Unadjusted,
      issue_date=issue,
    )
    task_check_long_first_coupon(
      bond,
      day_counter,
      @time.Date::new(2026, 4, 1),
      1.2430939227,
      99.9549891444,
      99.9320607612,
    )
  })
}

///|
test "bonds.cpp::testCached" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2004, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let null_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let null_calendar = @time.Calendar::new(implementation=Some(null_impl))
    let flat_curve = bonds_test_curve(
      today,
      0.03,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let engine = @bonds.DiscountingBondEngine::new(discount_curve=flat_curve)
    let frequency = @time.Semiannual
    let schedule1 = task_bonds_schedule(
      @time.Date::new(2004, 10, 31),
      @time.Date::new(2006, 10, 31),
      @time.Period::from_frequency(frequency),
      null_calendar,
      @time.Backward,
      true,
    )
    let dc1 = @daycounters.ActualActual::new(
      @daycounters.ISMA,
      schedule=schedule1,
    ).to_day_counter()
    let dc1_no_schedule = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
    let bond1 : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule1,
      [0.025],
      dc1,
      payment_convention=@time.ModifiedFollowing,
      issue_date=@time.Date::new(2004, 11, 1),
    )
    let bond1_no_schedule : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule1,
      [0.025],
      dc1_no_schedule,
      payment_convention=@time.ModifiedFollowing,
      issue_date=@time.Date::new(2004, 11, 1),
    )
    @bonds.set_bond_pricing_engine(bond1, engine)
    @bonds.set_bond_pricing_engine(bond1_no_schedule, engine)
    for (bond, dc) in [(bond1, dc1), (bond1_no_schedule, dc1_no_schedule)] {
      @testkit.assert_golden(
        @bonds.BondFunctions::cleanPrice_with_rate(
          bond,
          0.02925,
          dc,
          @curvebase.Compounded,
          frequency,
        ),
        99.204505,
        atol=1.0e-6,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @bonds.BondFunctions::yield_rate(
          bond,
          @bonds.BondPrice::new(99.203125, @bonds.Clean),
          dc,
          @curvebase.Compounded,
          frequency,
        ),
        0.029257,
        atol=1.0e-6,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @bonds.BondFunctions::yield_rate(
          bond,
          @bonds.BondPrice::new(99.203125, @bonds.Clean),
          dc,
          @curvebase.Continuous,
          frequency,
        ),
        0.029045,
        atol=1.0e-6,
        rtol=0.0,
      )
      @bonds.set_bond_pricing_engine(bond, engine)
      @testkit.assert_golden(
        bond.clean_price(),
        98.943393,
        atol=1.0e-6,
        rtol=0.0,
      )
      task_assert_abs_close(
        @bonds.BondFunctions::yield_rate(
          bond,
          @bonds.BondPrice::new(bond.clean_price(), @bonds.Clean),
          dc,
          @curvebase.Continuous,
          frequency,
          settlement_date=bond.settlement_date(),
        ),
        0.030423,
        1.0e-6,
      )
    }
    let schedule2 = task_bonds_schedule(
      @time.Date::new(2004, 11, 15),
      @time.Date::new(2009, 11, 15),
      @time.Period::from_frequency(frequency),
      null_calendar,
      @time.Backward,
      false,
    )
    let dc2 = @daycounters.ActualActual::new(
      @daycounters.ISMA,
      schedule=schedule2,
    ).to_day_counter()
    let dc2_no_schedule = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
    let bond2 : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule2,
      [0.035],
      dc2,
      payment_convention=@time.ModifiedFollowing,
      issue_date=@time.Date::new(2004, 11, 15),
    )
    let bond2_no_schedule : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule2,
      [0.035],
      dc2_no_schedule,
      payment_convention=@time.ModifiedFollowing,
      issue_date=@time.Date::new(2004, 11, 15),
    )
    for (bond, dc) in [(bond2, dc2), (bond2_no_schedule, dc2_no_schedule)] {
      @testkit.assert_golden(
        @bonds.BondFunctions::cleanPrice_with_rate(
          bond,
          0.03569,
          dc,
          @curvebase.Compounded,
          frequency,
        ),
        99.687192,
        atol=1.0e-6,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @bonds.BondFunctions::yield_rate(
          bond,
          @bonds.BondPrice::new(99.6875, @bonds.Clean),
          dc,
          @curvebase.Compounded,
          frequency,
        ),
        0.035689,
        atol=1.0e-6,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @bonds.BondFunctions::yield_rate(
          bond,
          @bonds.BondPrice::new(99.6875, @bonds.Clean),
          dc,
          @curvebase.Continuous,
          frequency,
        ),
        0.035375,
        atol=1.0e-6,
        rtol=0.0,
      )
      @bonds.set_bond_pricing_engine(bond, engine)
      @testkit.assert_golden(
        bond.clean_price(),
        101.986794,
        atol=1.0e-6,
        rtol=0.0,
      )
      task_assert_abs_close(
        @bonds.BondFunctions::yield_rate(
          bond,
          @bonds.BondPrice::new(bond.clean_price(), @bonds.Clean),
          dc,
          @curvebase.Continuous,
          frequency,
          settlement_date=bond.settlement_date(),
        ),
        0.030432,
        1.0e-6,
      )
    }
    let government_impl : &@time.CalendarImpl = @calendars.UnitedStates::new(
      market=@calendars.GovernmentBond,
    )
    let government_calendar = @time.Calendar::new(
      implementation=Some(government_impl),
    )
    let schedule3 = task_bonds_schedule(
      @time.Date::new(2004, 11, 30),
      @time.Date::new(2006, 11, 30),
      @time.Period::from_frequency(frequency),
      government_calendar,
      @time.Backward,
      false,
    )
    let dc3 = @daycounters.ActualActual::new(
      @daycounters.ISMA,
      schedule=schedule3,
    ).to_day_counter()
    let dc3_no_schedule = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
    let bond3 : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule3,
      [0.02875],
      dc3,
      payment_convention=@time.ModifiedFollowing,
      issue_date=@time.Date::new(2004, 11, 30),
    )
    let bond3_no_schedule : &@bonds.Bond = @bonds.FixedRateBond::new(
      1,
      1000000.0,
      schedule3,
      [0.02875],
      dc3_no_schedule,
      payment_convention=@time.ModifiedFollowing,
      issue_date=@time.Date::new(2004, 11, 30),
    )
    let explicit_settlement = @time.Date::new(2004, 11, 30)
    for (bond, dc) in [(bond3, dc3), (bond3_no_schedule, dc3_no_schedule)] {
      task_assert_abs_close(
        @bonds.BondFunctions::cleanPrice_with_rate(
          bond,
          0.02997,
          dc,
          @curvebase.Compounded,
          frequency,
          settlement_date=explicit_settlement,
        ),
        99.764759,
        1.0e-6,
      )
    }
    @observe.Settings::set(evaluation_date=Some(today))
    for (bond, dc) in [(bond3, dc3), (bond3_no_schedule, dc3_no_schedule)] {
      task_assert_abs_close(
        @bonds.BondFunctions::cleanPrice_with_rate(
          bond,
          0.02997,
          dc,
          @curvebase.Compounded,
          frequency,
        ),
        99.764759,
        1.0e-6,
      )
    }
  })
}

///|
fn task_check_long_first_coupon(
  bond : &@bonds.Bond,
  day_counter : @time.DayCounter,
  settlement : @time.Date,
  expected_accrued : Double,
  expected_stc_price : Double,
  expected_cts_price : Double,
) -> Unit raise {
  task_assert_abs_close(
    @bonds.BondFunctions::accruedAmount(bond, settlement_date=settlement),
    expected_accrued,
    1.0e-8,
  )
  for
    (compounding, expected_price) in [
      (@curvebase.SimpleThenCompounded, expected_stc_price),
      (@curvebase.CompoundedThenSimple, expected_cts_price),
    ] {
    let interest_rate = @curvebase.InterestRate::from_rate(
      0.05,
      day_counter,
      compounding,
      @time.Semiannual,
    )
    let price = @bonds.BondFunctions::cleanPrice_at_yield(
      bond,
      interest_rate,
      settlement_date=settlement,
    )
    task_assert_abs_close(price, expected_price, 1.0e-8)
    let yield_rate = @bonds.BondFunctions::yield_rate(
      bond,
      @bonds.BondPrice::new(expected_price, @bonds.Clean),
      day_counter,
      compounding,
      @time.Semiannual,
      settlement_date=settlement,
      accuracy=1.0e-10,
      max_iterations=100,
      guess=0.02,
    )
    task_assert_abs_close(yield_rate, 0.05, 1.0e-9)
    task_assert_yield_sensitivities(
      bond, day_counter, settlement, 0.05, compounding,
    )
  }
}

///|
test "bonds.cpp::testZspread" {
  @observe.with_saved_settings(fn() raise {
    let calendar = bonds_test_calendar()
    let today = calendar.adjust(@time.Date::todays_date())
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = bonds_test_curve(
      today,
      0.03,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let day_counter = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
    let tolerance = 1.0e-7

    for issue_month in [-24, -18, -12, -6, 0, 6, 12, 18, 24] {
      for length in [3, 5, 10, 15, 20] {
        for coupon in [0.02, 0.05, 0.08] {
          for frequency in [@time.Semiannual, @time.Annual] {
            for compounding in [@curvebase.Compounded, @curvebase.Continuous] {
              let issue = calendar.advance(today, issue_month, @time.Months)
              let maturity = calendar.advance(issue, length, @time.Years)
              let schedule = task_bonds_schedule(
                issue,
                maturity,
                @time.Period::from_frequency(frequency),
                calendar,
                @time.Backward,
                false,
              )
              let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
                3,
                1000000.0,
                schedule,
                [coupon],
                day_counter,
                payment_convention=@time.ModifiedFollowing,
                issue_date=issue,
              )

              for spread in [-0.01, -0.005, 0.0, 0.005, 0.01] {
                let clean = @bonds.BondFunctions::cleanPrice_z_spread(
                  bond,
                  curve.get(),
                  spread,
                  compounding,
                  frequency,
                )
                let clean_calculated = @bonds.BondFunctions::zSpread(
                  bond,
                  @bonds.BondPrice::new(clean, @bonds.Clean),
                  curve.get(),
                  compounding,
                  frequency,
                  accuracy=tolerance,
                  max_iterations=100,
                )
                if (spread - clean_calculated).abs() > tolerance {
                  let clean_repriced = @bonds.BondFunctions::cleanPrice_z_spread(
                    bond,
                    curve.get(),
                    clean_calculated,
                    compounding,
                    frequency,
                  )
                  @testkit.assert_close_fraction(
                    clean, clean_repriced, tolerance,
                  )
                }

                let dirty = @bonds.BondFunctions::dirtyPrice_z_spread(
                  bond,
                  curve.get(),
                  spread,
                  compounding,
                  frequency,
                )
                let dirty_calculated = @bonds.BondFunctions::zSpread(
                  bond,
                  @bonds.BondPrice::new(dirty, @bonds.Dirty),
                  curve.get(),
                  compounding,
                  frequency,
                  accuracy=tolerance,
                  max_iterations=100,
                )
                if (spread - dirty_calculated).abs() > tolerance {
                  let dirty_repriced = @bonds.BondFunctions::dirtyPrice_z_spread(
                    bond,
                    curve.get(),
                    dirty_calculated,
                    compounding,
                    frequency,
                  )
                  @testkit.assert_close_fraction(
                    dirty, dirty_repriced, tolerance,
                  )
                }
              }
            }
          }
        }
      }
    }
  })
}
