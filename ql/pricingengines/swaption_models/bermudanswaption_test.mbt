// Ported from QuantLib v1.44 test-suite/bermudanswaption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2007 StatPro Italia srl
// Copyright (C) 2016 Klaus Spanderen
// Copyright (C) 2021, 2022 Ralf Konrad Eckel

///|
priv struct BermudanSwaptionFixture {
  curve : @observe.Handle[&@yield.YieldTermStructure]
  index : @indexes.IborIndex
  calendar : @time.Calendar
  fixed_schedule : @schedules.Schedule
  floating_schedule : @schedules.Schedule
  fixed_day_count : @time.DayCounter
}

///|
fn bermudan_flat_curve(
  reference_date : @time.Date,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  curve.link_to(
    Some(@yield.FlatForward::with_rate(reference_date, rate, day_counter)),
  )
  curve
}

///|
fn BermudanSwaptionFixture::new(
  today : @time.Date,
  settlement : @time.Date,
) -> Self raise @base.QlError {
  @observe.Settings::set(evaluation_date=Some(today))
  let curve = bermudan_flat_curve(settlement, 0.04875825)
  let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
  let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
  let start = calendar.advance(settlement, 1, @time.Years)
  let maturity = calendar.advance(start, 5, @time.Years)
  let fixed_schedule = @schedules.Schedule::new(
    start,
    maturity,
    @time.Period::from_frequency(@time.Annual),
    calendar,
    @time.Unadjusted,
    @time.Unadjusted,
    @time.Forward,
    false,
  )
  let floating_schedule = @schedules.Schedule::new(
    start,
    maturity,
    @time.Period::from_frequency(@time.Semiannual),
    calendar,
    @time.ModifiedFollowing,
    @time.ModifiedFollowing,
    @time.Forward,
    false,
  )
  let fixed_day_count = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
  {
    curve,
    index,
    calendar,
    fixed_schedule,
    floating_schedule,
    fixed_day_count,
  }
}

///|
fn BermudanSwaptionFixture::vanilla(
  self : Self,
  rate : Double,
) -> @coupons.VanillaSwap raise @base.QlError {
  let swap = @coupons.VanillaSwap::new(
    @swapbase.Payer,
    1000.0,
    self.fixed_schedule,
    rate,
    self.fixed_day_count,
    self.floating_schedule,
    self.index,
    0.0,
    @indexes.InterestRateIndex::day_counter(self.index),
  )
  @swapbase.set_swap_pricing_engine(
    swap,
    @swapbase.DiscountingSwapEngine::new(discount_curve=self.curve),
  )
  swap
}

///|
fn BermudanSwaptionFixture::overnight(
  self : Self,
  index : @indexes.OvernightIndex,
  rate : Double,
  payment_adjustment~ : @time.BusinessDayConvention = @time.Following,
  averaging_method~ : @core.RateAveraging = @core.Compound,
  lockout_days~ : Int32 = 0,
) -> @coupons.OvernightIndexedSwap raise @base.QlError {
  let swap = @coupons.OvernightIndexedSwap::new(
    @swapbase.Payer,
    1000.0,
    self.fixed_schedule,
    rate,
    self.fixed_day_count,
    index,
    overnight_schedule=self.floating_schedule,
    payment_adjustment~,
    averaging_method~,
    lockout_days~,
  )
  @swapbase.set_swap_pricing_engine(
    swap,
    @swapbase.DiscountingSwapEngine::new(discount_curve=self.curve),
  )
  swap
}

///|
fn bermudan_exercise_dates(
  swap : &@swapbase.FixedVsFloatingSwap,
) -> Array[@time.Date] raise {
  let dates = []
  for cashflow in swap.fixed_leg() {
    guard @core.CashFlow::as_coupon(cashflow) is Some(coupon) else {
      fail("expected a coupon on the fixed leg")
    }
    dates.push(@core.Coupon::accrual_start_date(coupon))
  }
  dates
}

///|
fn bermudan_npv(
  swaption : @rates_options.Swaption,
  engine : &@rates_options.SwaptionEngine,
) -> Double raise {
  swaption.set_pricing_engine(engine)
  @valuation.Instrument::npv(swaption)
}

///|
fn with_bermudan_coupon_settings(run : () -> Unit raise) -> Unit raise {
  let saved = @coupons.usingAtParCoupons()
  defer (if saved {
    @coupons.createAtParCoupons()
  } else {
    @coupons.createIndexedCoupons()
  })
  @testkit.with_saved_settings(run)
}

///|
test "bermudanswaption.cpp::testCachedValues" {
  with_bermudan_coupon_settings(() => {
    let fixture = BermudanSwaptionFixture::new(
      @time.Date::new(2002, 2, 15),
      @time.Date::new(2002, 2, 19),
    )
    let model = @onefactor.HullWhite::new(
      fixture.curve,
      a=0.048696,
      sigma=0.0058904,
    )
    let tree = @swaption_basic.TreeSwaptionEngine::new(model, 50)
    let fdm = @swaption_models.FdHullWhiteSwaptionEngine::new(model)
    let rows = [
      (
        false,
        [42.2402, 12.9032, 2.49758],
        [42.2111, 12.8879, 2.44443],
        [42.1791, 12.7699, 2.4368],
      ),
      (
        true,
        [42.2460, 12.9069, 2.4985],
        [42.2091, 12.8864, 2.4437],
        [42.1849, 12.7736, 2.4379],
      ),
    ]
    for row in rows {
      let (at_par, tree_values, fdm_values, early_tree_values) = row
      if at_par {
        @coupons.createAtParCoupons()
      } else {
        @coupons.createIndexedCoupons()
      }
      let atm = @swapbase.FixedVsFloatingSwap::fair_rate(fixture.vanilla(0.0))
      let swaps = [
        fixture.vanilla(0.8 * atm),
        fixture.vanilla(atm),
        fixture.vanilla(1.2 * atm),
      ]
      let dates = bermudan_exercise_dates(swaps[1])
      let exercise = @valuation.BermudanExercise::new(dates[:])
      for i, swap in swaps {
        let swaption = @rates_options.Swaption::new(swap, exercise)
        @testkit.assert_golden(
          bermudan_npv(swaption, tree),
          tree_values[i],
          atol=1.0e-4,
          rtol=0.0,
        )
        @testkit.assert_golden(
          bermudan_npv(swaption, fdm),
          fdm_values[i],
          atol=1.0e-4,
          rtol=0.0,
        )
      }
      let early_dates = []
      for date in dates {
        early_dates.push(fixture.calendar.adjust(date.sub_days(10)))
      }
      let early_exercise = @valuation.BermudanExercise::new(early_dates[:])
      for i, swap in swaps {
        let swaption = @rates_options.Swaption::new(swap, early_exercise)
        @testkit.assert_golden(
          bermudan_npv(swaption, tree),
          early_tree_values[i],
          atol=1.0e-4,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "bermudanswaption.cpp::testCachedG2Values" {
  with_bermudan_coupon_settings(() => {
    let fixture = BermudanSwaptionFixture::new(
      @time.Date::new(2016, 9, 15),
      @time.Date::new(2016, 9, 19),
    )
    let model = @twofactormodels.G2::new(
      fixture.curve,
      a=0.1,
      sigma=0.01,
      b=0.2,
      eta=0.013,
      rho=-0.5,
    )
    let fdm = @swaption_models.FdG2SwaptionEngine::new(
      model,
      t_grid=50,
      x_grid=75,
      y_grid=75,
      damping_steps=0,
      inv_eps=1.0e-3,
    )
    let tree = @swaption_basic.TreeSwaptionEngine::new(model, 50)
    let rows = [
      (
        false,
        [103.231, 54.6519, 20.0475, 5.26941, 1.07097],
        [103.245, 54.6685, 20.1656, 5.43999, 1.12702],
      ),
      (
        true,
        [103.227, 54.6502, 20.0469, 5.26924, 1.07093],
        [103.248, 54.6726, 20.1685, 5.44118, 1.12737],
      ),
    ]
    for row in rows {
      let (at_par, fdm_values, tree_values) = row
      if at_par {
        @coupons.createAtParCoupons()
      } else {
        @coupons.createIndexedCoupons()
      }
      let atm = @swapbase.FixedVsFloatingSwap::fair_rate(fixture.vanilla(0.0))
      for i, multiplier in [0.5, 0.75, 1.0, 1.25, 1.5] {
        let swap = fixture.vanilla(multiplier * atm)
        let dates = bermudan_exercise_dates(swap)
        let exercise = @valuation.BermudanExercise::new(dates[:])
        let swaption = @rates_options.Swaption::new(swap, exercise)
        @testkit.assert_golden(
          bermudan_npv(swaption, fdm),
          fdm_values[i],
          atol=0.005,
          rtol=0.0,
        )
        @testkit.assert_golden(
          bermudan_npv(swaption, tree),
          tree_values[i],
          atol=0.005,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "bermudanswaption.cpp::testTreeEngineTimeSnapping" {
  with_bermudan_coupon_settings(() => {
    @coupons.createAtParCoupons()
    let today = @time.Date::new(2021, 7, 8)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = bermudan_flat_curve(today, 0.02)
    let index = @ibor.Euribor3M::new(forwarding=curve).as_ibor_index()
    let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
    let effective = @time.Date::new(2025, 5, 15)
    let initial_call = @time.Date::new(2030, 5, 15)
    for offset in -10..<=10 {
      let call = initial_call.add_days(offset)
      if calendar.is_business_day(call) {
        let swap = @coupons.MakeVanillaSwap::new(
            @time.Period::new(10, @time.Years),
            index,
          )
          .with_fixed_rate(0.05)
          .with_effective_date(effective)
          .with_nominal(10000.0)
          .with_type(@swapbase.Payer)
          .build()
        let exercise = @valuation.BermudanExercise::new([effective, call][:])
        let swaption = @rates_options.Swaption::new(swap, exercise)
        let model = @onefactor.HullWhite::new(curve)
        let fdm = @swaption_models.FdHullWhiteSwaptionEngine::new(model)
        let fd_npv = bermudan_npv(swaption, fdm)
        let tree = @swaption_basic.TreeSwaptionEngine::new(model, 14 * 4 * 4)
        let tree_npv = bermudan_npv(swaption, tree)
        @testkit.assert_golden(tree_npv, fd_npv, atol=1.0, rtol=0.0)
      }
    }
  })
}

///|
test "bermudanswaption.cpp::testBermudanOISSwaptionWithHW" {
  with_bermudan_coupon_settings(() => {
    @coupons.createAtParCoupons()
    let fixture = BermudanSwaptionFixture::new(
      @time.Date::new(2002, 2, 15),
      @time.Date::new(2002, 2, 19),
    )
    let index = @ibor.Eonia::new(forwarding=fixture.curve).as_overnight_index()
    let atm = @swapbase.FixedVsFloatingSwap::fair_rate(fixture.vanilla(0.0))
    let rates = [0.8 * atm, atm, 1.2 * atm]
    let swaps = rates.map(rate => fixture.overnight(index, rate))
    let dates = bermudan_exercise_dates(swaps[1])
    let exercise = @valuation.BermudanExercise::new(dates[:])
    let model = @onefactor.HullWhite::new(
      fixture.curve,
      a=0.048696,
      sigma=0.0058904,
    )
    let fdm = @swaption_models.FdHullWhiteSwaptionEngine::new(model)
    let values = []
    for swap in swaps {
      let value = bermudan_npv(
        @rates_options.Swaption::new(swap, exercise),
        fdm,
      )
      assert_true(value > 0.0)
      values.push(value)
    }
    assert_true(values[0] > values[1])
    assert_true(values[1] > values[2])
    for i, rate in rates {
      let vanilla = @rates_options.Swaption::new(
        fixture.vanilla(rate),
        exercise,
      )
      let reference = bermudan_npv(vanilla, fdm)
      let difference = (values[i] - reference) /
        Double::max(reference.abs(), 1.0e-10)
      @testkit.assert_golden(difference, 0.0, atol=0.05, rtol=0.0)
    }
  })
}

///|
test "bermudanswaption.cpp::testBermudanOISSwaptionWithG2" {
  with_bermudan_coupon_settings(() => {
    @coupons.createAtParCoupons()
    let fixture = BermudanSwaptionFixture::new(
      @time.Date::new(2002, 2, 15),
      @time.Date::new(2002, 2, 19),
    )
    let index = @ibor.Eonia::new(forwarding=fixture.curve).as_overnight_index()
    let atm = @swapbase.FixedVsFloatingSwap::fair_rate(fixture.vanilla(0.0))
    let overnight = fixture.overnight(index, atm)
    let dates = bermudan_exercise_dates(overnight)
    let exercise = @valuation.BermudanExercise::new(dates[:])
    let model = @twofactormodels.G2::new(fixture.curve)
    let fdm = @swaption_models.FdG2SwaptionEngine::new(model)
    let value = bermudan_npv(
      @rates_options.Swaption::new(overnight, exercise),
      fdm,
    )
    assert_true(value > 0.0)
    let vanilla = @rates_options.Swaption::new(fixture.vanilla(atm), exercise)
    let reference = bermudan_npv(vanilla, fdm)
    let difference = (value - reference) / Double::max(reference.abs(), 1.0e-10)
    @testkit.assert_golden(difference, 0.0, atol=0.05, rtol=0.0)
  })
}

///|
test "bermudanswaption.cpp::testBermudanOISSwaptionPreservesFeatures" {
  with_bermudan_coupon_settings(() => {
    @coupons.createAtParCoupons()
    let fixture = BermudanSwaptionFixture::new(
      @time.Date::new(2002, 2, 15),
      @time.Date::new(2002, 2, 19),
    )
    let index = @ibor.Eonia::new(forwarding=fixture.curve).as_overnight_index()
    let atm = @swapbase.FixedVsFloatingSwap::fair_rate(fixture.vanilla(0.0))
    let make_ois = (averaging, lockout) => {
      fixture.overnight(
        index,
        atm,
        payment_adjustment=@time.ModifiedFollowing,
        averaging_method=averaging,
        lockout_days=lockout,
      )
    }
    let dates = bermudan_exercise_dates(make_ois(@core.Compound, 0))
    let exercise = @valuation.BermudanExercise::new(dates[:])
    let model = @onefactor.HullWhite::new(
      fixture.curve,
      a=0.048696,
      sigma=0.0058904,
    )
    let fdm = @swaption_models.FdHullWhiteSwaptionEngine::new(model)
    let compound = @rates_options.Swaption::new(
      make_ois(@core.Compound, 0),
      exercise,
    )
    let compound_value = bermudan_npv(compound, fdm)
    let simple = @rates_options.Swaption::new(
      make_ois(@core.Simple, 0),
      exercise,
    )
    let simple_value = bermudan_npv(simple, fdm)
    let denominator = Double::max(compound_value, 1.0e-10)
    let averaging_difference = (compound_value - simple_value).abs() /
      denominator
    assert_true(averaging_difference >= 0.001)
    let lockout = @rates_options.Swaption::new(
      make_ois(@core.Compound, 5),
      exercise,
    )
    let lockout_value = bermudan_npv(lockout, fdm)
    let lockout_difference = (lockout_value - compound_value).abs() /
      denominator
    assert_true(lockout_difference >= 1.0e-8)
  })
}
