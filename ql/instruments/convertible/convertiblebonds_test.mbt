///|
priv struct TestConvertibleEngine {
  core : @valuation.GenericEngine[
    @convertible.ConvertibleBondArguments,
    @bonds.BondResults,
  ]
}

///|
impl @observe.Observable for TestConvertibleEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for TestConvertibleEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for TestConvertibleEngine with fn calculate(
  self,
) {
  let results = self.core.get_results()
  results.instrument_results.set_values(value=102.0)
  results.settlement_value = Some(103.0)
}

///|
impl @convertible.ConvertibleBondEngine for TestConvertibleEngine with fn core(
  self,
) {
  self.core
}

///|
test "convertible engine receives the mixed callability schedule" {
  @observe.with_saved_settings(() => {
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dates = [ for year in 2025..<=2030 => @time.Date::new(year, 1, 15) ]
    let today = dates[0].sub_days(3)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_reference_date_events=true,
    )
    let schedule = @schedules.Schedule::from_dates(
      dates,
      calendar~,
      convention=ModifiedFollowing,
      tenor=@time.Period::new(1, Years),
      end_of_month=false,
    )
    let maturity = dates[5]
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      maturity,
    )
    let first_call = @convertible.SoftCallability::new(
      @bonds.BondPrice::new(101.5, Clean),
      dates[2],
      1.20,
    )
    let second_call = @convertible.SoftCallability::new(
      @bonds.BondPrice::new(100.85, Clean),
      dates[4],
      1.20,
    )
    let put = @rates_options.Callability::new(
      @bonds.BondPrice::new(105.0, Clean),
      Put,
      dates[3],
    )
    // The sample appends the two calls before the put, in non-date order.
    let callability : @rates_options.CallabilitySchedule = [
      first_call, second_call, put,
    ]
    let bond : &@convertible.ConvertibleBond = @convertible.ConvertibleFixedCouponBond::new(
      Some(exercise),
      2.5,
      callability,
      dates[0],
      3,
      [0.05],
      @daycounters.Thirty360::new(BondBasis).to_day_counter(),
      schedule,
    )
    callability.clear()
    let snapshot = bond.callability()
    guard @convertible.as_soft_callability(snapshot[0]) is Some(soft) else {
      fail("soft callability was lost")
    }
    assert_eq(soft.trigger(), 1.20)
    assert_true(
      physical_equal(
        @observe.Observable::node(soft),
        @observe.Observable::node(first_call),
      ),
    )
    assert_true(@convertible.as_soft_callability(snapshot[2]) is None)
    assert_true(@convertible.as_soft_callability(snapshot[1]) is Some(_))
    snapshot.clear()
    assert_eq(bond.conversionRatio(), 2.5)
    assert_eq(bond.callability().length(), 3)

    let args = @convertible.ConvertibleBondArguments::new()
    let engine = {
      core: @valuation.GenericEngine::new(args, @bonds.BondResults::new()),
    }
    @convertible.set_convertible_bond_pricing_engine(bond, engine)
    assert_eq(@valuation.Instrument::npv(bond), 102.0)
    let underlying : &@bonds.Bond = bond
    assert_eq(underlying.settlement_value(), 103.0)
    assert_true(args.exercise is Some(_))
    assert_eq(args.conversion_ratio, 2.5)
    assert_eq(args.settlement_date, dates[0])
    assert_eq(args.issue_date, dates[0])
    assert_eq(args.settlement_days, 3)
    assert_eq(args.redemption, 100.0)
    assert_eq(args.cashflows.length(), 6)
    assert_eq(@core.CashFlow::amount(args.cashflows[5]), 100.0)
    assert_true(args.callability_dates == [dates[2], dates[4], dates[3]])
    assert_true(args.callability_types == [Call, Call, Put])
    assert_true(args.callability_prices == [101.5, 100.85, 105.0])
    assert_true(args.callability_triggers == [1.20, 1.20, @base.null()])

    // At settlement on the first call date, that call is already past.
    @observe.Settings::set(evaluation_date=Some(dates[2].sub_days(3)))
    assert_eq(@valuation.Instrument::npv(bond), 102.0)
    assert_eq(args.settlement_date, dates[2])
    assert_true(args.callability_dates == [dates[4], dates[3]])
    assert_true(args.callability_types == [Call, Put])
    assert_true(args.callability_prices == [100.85, 105.0])
    assert_true(args.callability_triggers == [1.20, @base.null()])
  })
}

///|
test "convertible redemptions use par and clean call prices include accrual" {
  @observe.with_saved_settings(() => {
    let issue_date = @time.Date::new(2025, 1, 15)
    let maturity = @time.Date::new(2026, 1, 15)
    let call_date = @time.Date::new(2025, 7, 15)
    @observe.Settings::set(evaluation_date=Some(issue_date))
    let schedule = @schedules.Schedule::from_dates([issue_date, maturity])
    let counter = @daycounters.Thirty360::new(BondBasis).to_day_counter()
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      maturity,
    )
    let calls : @rates_options.CallabilitySchedule = [
      @rates_options.Callability::new(
        @bonds.BondPrice::new(100.0, Clean),
        Call,
        call_date,
      ),
      @rates_options.Callability::new(
        @bonds.BondPrice::new(100.0, Dirty),
        Put,
        call_date,
      ),
    ]
    let fixed : &@convertible.ConvertibleBond = @convertible.ConvertibleFixedCouponBond::new(
      Some(exercise),
      2.0,
      calls,
      issue_date,
      0,
      [0.05],
      counter,
      schedule,
    )
    let args = @convertible.ConvertibleBondArguments::new()
    fixed.setup_convertible_arguments(args)
    assert_true((args.callability_prices[0] - 102.5).abs() < 1.0e-12)
    assert_eq(args.callability_prices[1], 100.0)

    let zero : &@bonds.Bond = @convertible.ConvertibleZeroCouponBond::new(
      Some(exercise),
      2.0,
      [],
      issue_date,
      0,
      counter,
      schedule,
      redemption=90.0,
    )
    assert_eq(zero.notional(date=issue_date), 100.0)
    assert_eq(zero.cashflows().length(), 1)
    assert_eq(@observe.Event::date(zero.redemption()), maturity)
    assert_eq(@core.CashFlow::amount(zero.redemption()), 90.0)

    let index = @indexes.IborIndex::new(
      "Convertible test index",
      @time.Period::new(1, Years),
      2,
      Default::default(),
      schedule.calendar(),
      Following,
      false,
      counter,
    )
    let floating : &@bonds.Bond = @convertible.ConvertibleFloatingRateBond::new(
      Some(exercise),
      2.0,
      [],
      issue_date,
      0,
      index,
      2,
      [0.01],
      counter,
      schedule,
      redemption=90.0,
    )
    assert_eq(floating.notional(date=issue_date), 100.0)
    assert_eq(floating.cashflows().length(), 2)
    assert_eq(@observe.Event::date(floating.redemption()), maturity)
    assert_eq(@core.CashFlow::amount(floating.redemption()), 90.0)
    guard @coupons_swaps.as_floating_rate_coupon(floating.cashflows()[0])
      is Some(coupon) else {
      fail("expected a floating coupon")
    }
    assert_eq(coupon.spread(), 0.01)
    assert_eq(coupon.fixingDays(), 2)
  })
}
