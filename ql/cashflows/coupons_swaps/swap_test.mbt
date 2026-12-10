// Ported from QuantLib v1.44 test-suite/swap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004, 2007 StatPro Italia srl

///|
test "swap.cpp::testInArrears" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2015, 9, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let year = @time.Period::new(1, @time.Years)
    let schedule = @schedules.Schedule::new(
      today,
      today.add_period(@time.Period::new(5, @time.Years)),
      year,
      calendar,
      @time.Following,
      @time.Following,
      @time.Forward,
      false,
    )
    let day_counter = @daycounters.SimpleDayCounter::new().to_day_counter()
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    curve.link_to(
      Some(@yield.FlatForward::with_rate(today, @math.ln(1.05), day_counter)),
    )
    let index = @indexes.IborIndex::new(
      "dummy",
      year,
      0,
      @currencies.eur_currency(),
      calendar,
      @time.Following,
      false,
      day_counter,
      forwarding=curve,
    )
    let nominal = 100000000.0
    let fixed = @core.FixedRateLeg::new(schedule)
      .with_notional(nominal)
      .with_coupon_rate(0.05, day_counter)
      .build()
    let volatility : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    volatility.link_to(
      Some(
        @optionlet.ConstantOptionletVolatility::with_reference_date(
          today,
          calendar,
          @time.Following,
          0.22,
          day_counter,
        ),
      ),
    )
    let floating = IborLeg::new(schedule, index)
      .with_notional(nominal)
      .with_payment_day_counter(day_counter)
      .with_fixing_days(0)
      .in_arrears()
      .build()
    setCouponPricer(floating, BlackIborCouponPricer::new(volatility~))
    let swap = @swapbase.SwapBase::new(floating, fixed)
    @swapbase.set_swap_pricing_engine(
      swap,
      @swapbase.DiscountingSwapEngine::new(discount_curve=curve),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(swap),
      -144813.0,
      atol=1.0,
      rtol=0.0,
    )
  })
}

///|
test "swap.cpp::testNotifications" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2015, 9, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let forecast : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    forecast.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.02, day_counter)),
    )
    discount.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.02, day_counter)),
    )
    let index = @ibor.Euribor6M::new(forwarding=forecast).as_ibor_index()
    let calendar = @curvebase.Index::fixing_calendar(index)
    let spot = calendar.advance(today, 2, @time.Days)
    let end = calendar.advance(spot, 2, @time.Years)
    let schedule = @schedules.MakeSchedule::new()
      .from(spot)
      .to(end)
      .with_calendar(calendar)
      .with_frequency(@time.Semiannual)
      .build()
    let swap = VanillaSwap::new(
      @swapbase.Payer,
      100000.0,
      schedule,
      0.03,
      day_counter,
      schedule,
      index,
      0.0,
      day_counter,
    )
    @swapbase.set_swap_pricing_engine(
      swap,
      @swapbase.DiscountingSwapEngine::new(discount_curve=discount),
    )
    ignore(@valuation.Instrument::npv(swap))
    let flag = @observe.Node::new()
    flag.register_with(@observe.Observable::node(swap))
    let before = flag.verify()
    forecast.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.03, day_counter)),
    )
    assert_true(flag.verify() > before)
  })
}

///|
priv struct SwapTestFixture {
  settlement : @time.Date
  calendar : @time.Calendar
  index : @indexes.IborIndex
  curve : @observe.Handle[&@yield.YieldTermStructure]
}

///|
fn SwapTestFixture::new(today : @time.Date) -> Self raise @base.QlError {
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
  let calendar = @curvebase.Index::fixing_calendar(index)
  let today = calendar.adjust(today)
  @observe.Settings::set(evaluation_date=Some(today))
  let settlement = calendar.advance(today, 2, @time.Days)
  let flat : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    settlement,
    0.05,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  curve.link_to(Some(flat))
  { settlement, calendar, index, curve, }
}

///|
fn SwapTestFixture::make_swap(
  self : Self,
  length : Int32,
  rate : Double,
  spread : Double,
  nominal~ : Double = 100.0,
  rule~ : @time.DateGeneration = @time.Forward,
  indexed? : Bool,
) -> VanillaSwap raise @base.QlError {
  let maturity = self.calendar.advance(
    self.settlement,
    length,
    @time.Years,
    convention=@time.ModifiedFollowing,
  )
  let fixed = @schedules.Schedule::new(
    self.settlement,
    maturity,
    @time.Period::new(1, @time.Years),
    self.calendar,
    @time.Unadjusted,
    @time.Unadjusted,
    rule,
    false,
  )
  let floating = @schedules.Schedule::new(
    self.settlement,
    maturity,
    @time.Period::new(6, @time.Months),
    self.calendar,
    @time.ModifiedFollowing,
    @time.ModifiedFollowing,
    rule,
    false,
  )
  let swap = VanillaSwap::new(
    @swapbase.Payer,
    nominal,
    fixed,
    rate,
    @daycounters.Thirty360::new(@daycounters.Thirty360Convention::BondBasis).to_day_counter(),
    floating,
    self.index,
    spread,
    @indexes.InterestRateIndex::day_counter(self.index),
    use_indexed_coupons?=indexed,
  )
  @swapbase.set_swap_pricing_engine(
    swap,
    @swapbase.DiscountingSwapEngine::new(discount_curve=self.curve),
  )
  swap
}

///|
test "swap.cpp::testFairRate" {
  @observe.with_saved_settings(() => {
    let fixture = SwapTestFixture::new(@time.Date::new(2015, 9, 16))
    for length in [1, 2, 5, 10, 20] {
      for spread in [-0.001, -0.01, 0.0, 0.01, 0.001] {
        let swap = fixture.make_swap(length, 0.0, spread)
        let fair_rate = @swapbase.FixedVsFloatingSwap::fair_rate(swap)
        let at_par = fixture.make_swap(length, fair_rate, spread)
        @testkit.assert_golden(
          @valuation.Instrument::npv(at_par),
          0.0,
          atol=1.0e-10,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "swap.cpp::testFairSpread" {
  @observe.with_saved_settings(() => {
    let fixture = SwapTestFixture::new(@time.Date::new(2015, 9, 16))
    for length in [1, 2, 5, 10, 20] {
      for rate in [0.04, 0.05, 0.06, 0.07] {
        let swap = fixture.make_swap(length, rate, 0.0)
        let fair_spread = @swapbase.FixedVsFloatingSwap::fair_spread(swap)
        let at_par = fixture.make_swap(length, rate, fair_spread)
        @testkit.assert_golden(
          @valuation.Instrument::npv(at_par),
          0.0,
          atol=1.0e-10,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "swap.cpp::testRateDependency" {
  @observe.with_saved_settings(() => {
    let fixture = SwapTestFixture::new(@time.Date::new(2015, 9, 16))
    for length in [1, 2, 5, 10, 20] {
      for spread in [-0.001, -0.01, 0.0, 0.01, 0.001] {
        let mut last_value = @base.QL_MAX_REAL
        for rate in [0.03, 0.04, 0.05, 0.06, 0.07] {
          let value = @valuation.Instrument::npv(
            fixture.make_swap(length, rate, spread),
          )
          assert_true(last_value >= value)
          last_value = value
        }
      }
    }
  })
}

///|
test "swap.cpp::testSpreadDependency" {
  @observe.with_saved_settings(() => {
    let fixture = SwapTestFixture::new(@time.Date::new(2015, 9, 16))
    for length in [1, 2, 5, 10, 20] {
      for rate in [0.04, 0.05, 0.06, 0.07] {
        let mut last_value = @base.QL_MIN_REAL
        for spread in [-0.01, -0.002, -0.001, 0.0, 0.001, 0.002, 0.01] {
          let value = @valuation.Instrument::npv(
            fixture.make_swap(length, rate, spread),
          )
          assert_true(last_value <= value)
          last_value = value
        }
      }
    }
  })
}

///|
test "swap.cpp::testCachedValue" {
  @observe.with_saved_settings(() => {
    let fixture = SwapTestFixture::new(@time.Date::new(2002, 6, 17))
    for
      (indexed, expected) in [(false, -5.872863313209), (true, -5.872342992212)] {
      let swap = fixture.make_swap(10, 0.06, 0.001, indexed~)
      assert_eq(@swapbase.Swap::number_of_legs(swap), 2)
      @testkit.assert_golden(
        @valuation.Instrument::npv(swap),
        expected,
        atol=1.0e-11,
        rtol=0.0,
      )
    }
  })
}

///|
test "swap.cpp::testThirdWednesdayAdjustment" {
  @observe.with_saved_settings(() => {
    let fixture = SwapTestFixture::new(@time.Date::new(2015, 9, 16))
    let swap = fixture.make_swap(
      1,
      0.0,
      -0.001,
      rule=@time.ThirdWednesdayInclusive,
    )
    let schedule = @swapbase.FixedVsFloatingSwap::floating_schedule(swap)
    assert_eq(schedule.start_date(), @time.Date::new(2015, 9, 16))
    assert_eq(schedule.end_date(), @time.Date::new(2016, 9, 21))
  })
}

///|
fn check_unavailable_fair_results(swap : VanillaSwap) -> Unit raise {
  let rate = Ok(@swapbase.FixedVsFloatingSwap::fair_rate(swap)) catch {
    @base.QlError::_ as error => Err(error.message())
    error => raise error
  }
  let spread = Ok(@swapbase.FixedVsFloatingSwap::fair_spread(swap)) catch {
    @base.QlError::_ as error => Err(error.message())
    error => raise error
  }
  assert_eq(rate, Err("result not available"))
  assert_eq(spread, Err("result not available"))
}

///|
test "swap.cpp::testZeroBpsFairRateAndSpread" {
  @observe.with_saved_settings(() => {
    let fixture = SwapTestFixture::new(@time.Date::new(2015, 9, 16))
    let swap = fixture.make_swap(10, 0.0, 0.0, nominal=0.0)
    assert_false(@valuation.Instrument::is_expired(swap))
    assert_eq(@swapbase.Swap::leg_bps(swap, 0), 0.0)
    assert_eq(@swapbase.Swap::leg_bps(swap, 1), 0.0)
    check_unavailable_fair_results(swap)
  })
}

///|
test "swap.cpp::testExpiredSwapFairRateAndSpread" {
  @observe.with_saved_settings(() => {
    let fixture = SwapTestFixture::new(@time.Date::new(2015, 9, 16))
    let swap = fixture.make_swap(10, 0.0, 0.0)
    @observe.Settings::set(
      evaluation_date=Some(
        fixture.settlement.add_period(@time.Period::new(20, @time.Years)),
      ),
    )
    assert_true(@valuation.Instrument::is_expired(swap))
    check_unavailable_fair_results(swap)
  })
}

///|
test "swap.cpp::testSettlementDaysEffectiveDateConflict" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 1, 15)))
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    curve.link_to(
      Some(
        @yield.FlatForward::with_rate(
          @time.Date::new(2026, 1, 15),
          0.03,
          day_counter,
        ),
      ),
    )
    let effective = @time.Date::new(2026, 1, 19)
    let with_both = MakeVanillaSwap::new(
        @time.Period::new(5, @time.Years),
        index,
        fixed_rate=0.03,
      )
      .with_settlement_days(2)
      .with_effective_date(effective)
    let error = Ok(with_both.build()) catch {
      @base.QlError::Requirement(message) => Err(message)
      _ =>
        @base.ql_fail("unexpected error while rejecting both start-date inputs")
    }
    assert_true(error is Err(message) && message.contains("cannot set both"))
    let also_both = MakeVanillaSwap::new(
        @time.Period::new(5, @time.Years),
        index,
        fixed_rate=0.03,
      )
      .with_effective_date(effective)
      .with_settlement_days(2)
    let error2 = Ok(also_both.build()) catch {
      @base.QlError::Requirement(message) => Err(message)
      _ =>
        @base.ql_fail("unexpected error while rejecting both start-date inputs")
    }
    assert_true(error2 is Err(message) && message.contains("cannot set both"))
    let settlement_only = MakeVanillaSwap::new(
        @time.Period::new(5, @time.Years),
        index,
        fixed_rate=0.03,
      )
      .with_settlement_days(2)
      .build()
    assert_true(!@base.is_null(@swapbase.Swap::start_date(settlement_only)))
    let effective_only = MakeVanillaSwap::new(
        @time.Period::new(5, @time.Years),
        index,
        fixed_rate=0.03,
      )
      .with_effective_date(effective)
      .build()
    assert_eq(@swapbase.Swap::start_date(effective_only), effective)
    let defaults = MakeVanillaSwap::new(
      @time.Period::new(5, @time.Years),
      index,
      fixed_rate=0.03,
    ).build()
    assert_true(!@base.is_null(@swapbase.Swap::start_date(defaults)))
  })
}

///|
test "swap.cpp::testFixedTenorInferenceWithTerminationDate" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.03, day_counter)))
    let gbp = @ibor.GBPLibor::new(
      @time.Period::new(6, @time.Months),
      forwarding=curve,
    ).as_ibor_index()
    let aud = @ibor.Bbsw::new(
      @time.Period::new(6, @time.Months),
      forwarding=curve,
    ).as_ibor_index()
    let start = @time.Date::new(2026, 1, 19)
    let cases = [
      (gbp, @time.Period::new(10, @time.Years), 20),
      (gbp, @time.Period::new(6, @time.Months), 1),
      (aud, @time.Period::new(5, @time.Years), 10),
      (aud, @time.Period::new(2, @time.Years), 8),
      (aud, @time.Period::new(4, @time.Years), 8),
      (aud, @time.Period::new(3, @time.Years), 12),
    ]
    for (index, tenor, expected) in cases {
      let swap = MakeVanillaSwap::new(tenor, index, fixed_rate=0.03)
        .with_effective_date(start)
        .with_termination_date(start.add_period(tenor))
        .build()
      assert_eq(
        @swapbase.FixedVsFloatingSwap::fixed_schedule(swap).size() - 1,
        expected,
      )
    }
    let ten_years = @time.Period::new(10, @time.Years)
    let settlement_start = MakeVanillaSwap::new(ten_years, gbp, fixed_rate=0.03)
      .with_termination_date(today.add_period(ten_years))
      .build()
    assert_eq(
      @swapbase.FixedVsFloatingSwap::fixed_schedule(settlement_start).size() - 1,
      20,
    )
    let long_end = start.add_period(@time.Period::new(10, @time.Years))
    let mismatch = MakeVanillaSwap::new(
        @time.Period::new(6, @time.Months),
        gbp,
        fixed_rate=0.03,
      )
      .with_effective_date(start)
      .with_termination_date(long_end)
      .build()
    assert_eq(
      @swapbase.FixedVsFloatingSwap::fixed_schedule(mismatch).size() - 1,
      20,
    )
    let override = MakeVanillaSwap::new(
        @time.Period::new(10, @time.Years),
        gbp,
        fixed_rate=0.03,
      )
      .with_effective_date(start)
      .with_termination_date(long_end)
      .with_fixed_leg_tenor(@time.Period::new(3, @time.Months))
      .build()
    assert_eq(
      @swapbase.FixedVsFloatingSwap::fixed_schedule(override).size() - 1,
      40,
    )
  })
}

///|
test "swap.cpp::testSpotDateFromNonBusinessEvaluationDate" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 6, 20)
    @observe.Settings::set(evaluation_date=Some(today))
    let index = @ibor.Euribor6M::new().as_ibor_index()
    let expected = @curvebase.Index::fixing_calendar(index).advance(
      today,
      2,
      @time.Days,
    )
    let swap = MakeVanillaSwap::new(
        @time.Period::new(5, @time.Years),
        index,
        fixed_rate=0.03,
      )
      .with_settlement_days(2)
      .build()
    assert_eq(@swapbase.Swap::start_date(swap), expected)
  })
}

///|
test "swap.cpp::testSettlementCalendar" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 7, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let index = @ibor.Euribor6M::new().as_ibor_index()
    let target = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let us = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(
          market=@calendars.UnitedStatesMarket::Settlement,
        ),
      ),
    )
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.JointCalendar::from_two(target, us)),
    )
    let expected = calendar.advance(today, 2, @time.Days)
    let swap = MakeVanillaSwap::new(
        @time.Period::new(5, @time.Years),
        index,
        fixed_rate=0.03,
      )
      .with_settlement_days(2)
      .with_settlement_calendar(calendar)
      .build()
    assert_eq(@swapbase.Swap::start_date(swap), expected)
    assert_true(
      expected !=
      @curvebase.Index::fixing_calendar(index).advance(today, 2, @time.Days),
    )
  })
}

///|
test "swap.cpp::testSpotDateUsesFixingCalendar" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 19)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.03, dc)))
    let fixing = @time.Calendar::new(
      implementation=Some(@calendars.Taiwan::new()),
    )
    let us = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(
          market=@calendars.UnitedStatesMarket::FederalReserve,
        ),
      ),
    )
    let payment = @time.Calendar::new(
      implementation=Some(@calendars.JointCalendar::from_two(fixing, us)),
    )
    let index = @indexes.IborIndex::new(
      "Taibor3M",
      @time.Period::new(3, @time.Months),
      2,
      @currencies.twd_currency(),
      fixing,
      @time.ModifiedFollowing,
      true,
      dc,
      forwarding=curve,
    )
    let expected = @indexes.InterestRateIndex::value_date(
      index,
      fixing.adjust(today),
    )
    let swap = MakeVanillaSwap::new(
        @time.Period::new(1, @time.Years),
        index,
        fixed_rate=0.03,
      )
      .with_fixed_leg_tenor(@time.Period::new(1, @time.Years))
      .with_fixed_leg_day_count(dc)
      .with_floating_leg_calendar(payment)
      .with_fixed_leg_calendar(payment)
      .build()
    assert_eq(@swapbase.Swap::start_date(swap), expected)
    let buggy = @indexes.InterestRateIndex::value_date(
      index,
      payment.adjust(today),
    )
    assert_true(buggy != expected)
  })
}
