// Ported from QuantLib v1.44 test-suite/basisswapratehelpers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 StatPro Italia srl
// Copyright (C) 2026 Kyrylo Protsenko

///|
fn basis_today() -> @time.Date raise @base.QlError {
  @time.Date::new(2024, 1, 9)
}

///|
fn basis_calendar() -> @time.Calendar {
  @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(
        market=@calendars.UnitedStatesMarket::GovernmentBond,
      ),
    ),
  )
}

///|
fn basis_counter() -> @time.DayCounter {
  @daycounters.Actual365Fixed::new().to_day_counter()
}

///|
fn basis_handle() -> @observe.Handle[&@yield.YieldTermStructure] {
  @observe.Handle::new(@observe.Observable::node)
}

///|
fn basis_flat(
  today : @time.Date,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let curve = @yield.FlatForward::with_rate(today, rate, basis_counter())
  let handle = basis_handle()
  handle.link_to(Some(curve))
  handle
}

///|
fn basis_usd_libor(
  tenor : @time.Period,
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  @ibor.USDLibor::new(tenor, forwarding=curve).as_ibor_index()
}

///|
fn basis_years(n : Int32) -> @time.Period {
  @time.Period::new(n, @time.Years)
}

///|
fn basis_months(n : Int32) -> @time.Period {
  @time.Period::new(n, @time.Months)
}

///|
fn basis_quotes() -> Array[(Int32, Double)] {
  [
    (1, 0.0010),
    (2, 0.0012),
    (3, 0.0015),
    (5, 0.0015),
    (8, 0.0018),
    (10, 0.0020),
    (15, 0.0021),
    (20, 0.0021),
  ]
}

///|
fn basis_zero_curve(
  calendar : @time.Calendar,
  helpers : Array[&@bootstrap.BootstrapHelper],
) -> @piecewise.PiecewiseYieldCurve raise @base.QlError {
  @piecewise.PiecewiseYieldCurve::new_with_settlement_days(
    0,
    calendar,
    helpers,
    basis_counter(),
    traits=@piecewise.ZeroYield,
    interpolator=@piecewise.StandardBootstrapInterpolator::Linear,
  )
}

///|
fn basis_schedule(
  start : @time.Date,
  end : @time.Date,
  tenor : @time.Period,
  calendar : @time.Calendar,
  rule~ : @time.DateGeneration = @time.Backward,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.MakeSchedule::new()
  .from(start)
  .to(end)
  .with_tenor(tenor)
  .with_calendar(calendar)
  .with_convention(@time.Following)
  .with_rule(rule)
  .build()
}

///|
fn basis_fair_swap(
  base_leg : @core.Leg,
  other_leg : @core.Leg,
  discount : @observe.Handle[&@yield.YieldTermStructure],
) -> Unit raise {
  let swap = @swapbase.SwapBase::new(base_leg, other_leg)
  let engine = @swapbase.DiscountingSwapEngine::new(discount_curve=discount)
  @swapbase.set_swap_pricing_engine(swap, engine)
  @testkit.assert_golden(
    @valuation.Instrument::npv(swap),
    0.0,
    atol=1.0e-8,
    rtol=0.0,
  )
}

///|
fn check_ibor_ibor_bootstrap(
  bootstrap_base_curve : Bool,
  payment_lag~ : Int32 = 0,
) -> Unit raise {
  @observe.with_saved_settings(fn() raise {
    let today = basis_today()
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = basis_calendar()
    let known = basis_flat(today, 0.01)
    let discount = basis_flat(today, 0.005)
    let projected = basis_handle()
    let base_index = basis_usd_libor(
      basis_months(3),
      if bootstrap_base_curve {
        projected
      } else {
        known
      },
    )
    let other_index = basis_usd_libor(
      basis_months(6),
      if bootstrap_base_curve {
        known
      } else {
        projected
      },
    )
    let quotes = basis_quotes()
    let helpers : Array[&@bootstrap.BootstrapHelper] = []
    for quote in quotes {
      let (years, spread) = quote
      helpers.push(
        @termstructures.IborIborBasisSwapRateHelper::new(
          @quotes.Value(spread),
          basis_years(years),
          2,
          calendar,
          @time.Following,
          false,
          Some(base_index),
          Some(other_index),
          discount,
          bootstrap_base_curve,
          payment_lag~,
        ),
      )
    }
    projected.link_to(Some(basis_zero_curve(calendar, helpers)))
    let spot = calendar.advance(today, 2, @time.Days)
    for quote in quotes {
      let (years, spread) = quote
      let maturity = spot.add_period(basis_years(years))
      let base_schedule = basis_schedule(
        spot,
        maturity,
        basis_months(3),
        calendar,
      )
      let other_schedule = basis_schedule(
        spot,
        maturity,
        basis_months(6),
        calendar,
      )
      let base_leg = @coupons_swaps.IborLeg::new(base_schedule, base_index)
        .with_spread(spread)
        .with_notional(100.0)
        .with_payment_lag(payment_lag)
        .build()
      let other_leg = @coupons_swaps.IborLeg::new(other_schedule, other_index)
        .with_notional(100.0)
        .with_payment_lag(payment_lag)
        .build()
      basis_fair_swap(base_leg, other_leg, discount)
    }
  }) catch {
    @base.QlError::_ as error => fail(error.message())
    error => raise error
  }
}

///|
test "basisswapratehelpers.cpp::testIborIborBaseCurveBootstrap" {
  check_ibor_ibor_bootstrap(true)
}

///|
test "basisswapratehelpers.cpp::testIborIborOtherCurveBootstrap" {
  check_ibor_ibor_bootstrap(false)
}

///|
test "basisswapratehelpers.cpp::testIborIborBootstrapWithPaymentLag" {
  check_ibor_ibor_bootstrap(true, payment_lag=2)
  check_ibor_ibor_bootstrap(false, payment_lag=2)
}

///|
fn check_overnight_ibor_bootstrap(
  external_discount : Bool,
  bootstrap_base_curve~ : Bool = false,
  payment_lag~ : Int32 = 0,
  late_discount~ : Bool = false,
  averaging_method~ : @core.RateAveraging = @core.Compound,
  telescopic_value_dates~ : Bool = false,
  basis_on_ibor_leg~ : Bool = false,
) -> Unit raise {
  @observe.with_saved_settings(fn() raise {
    let today = basis_today()
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = basis_calendar()
    let known = basis_flat(today, 0.01)
    let discount = basis_handle()
    if external_discount && !late_discount {
      discount.link_to(Some(basis_flat(today, 0.005).get()))
    }
    let projected = basis_handle()
    let overnight = @ibor.Sofr::new(
      forwarding=if bootstrap_base_curve { projected } else { known },
    ).as_overnight_index()
    let ibor = basis_usd_libor(
      basis_months(6),
      if bootstrap_base_curve {
        known
      } else {
        projected
      },
    )
    let quotes = if basis_on_ibor_leg {
      [(1, -0.0010), (2, -0.0012), (5, -0.0015), (10, -0.0020)]
    } else {
      basis_quotes()
    }
    let helpers : Array[&@bootstrap.BootstrapHelper] = []
    for quote in quotes {
      let (years, spread) = quote
      helpers.push(
        @termstructures.OvernightIborBasisSwapRateHelper::new(
          @quotes.Value(spread),
          basis_years(years),
          2,
          calendar,
          @time.Following,
          false,
          Some(overnight),
          Some(ibor),
          discount_handle=discount,
          bootstrap_base_curve~,
          payment_lag~,
          averaging_method~,
          telescopic_value_dates~,
          basis_on_ibor_leg~,
        ),
      )
    }
    let curve = basis_zero_curve(calendar, helpers)
    projected.link_to(Some(curve))
    if late_discount {
      let last = helpers[helpers.length() - 1]
      let _ = @yield.YieldTermStructure::discount(
        curve,
        @bootstrap.BootstrapHelper::pillar_date(last),
      )
      discount.link_to(Some(basis_flat(today, 0.005).get()))
    }
    let pricing_curve = if external_discount { discount } else { projected }
    let spot = calendar.advance(today, 2, @time.Days)
    for quote in quotes {
      let (years, spread) = quote
      let maturity = spot.add_period(basis_years(years))
      let schedule = basis_schedule(spot, maturity, basis_months(6), calendar)
      let base_leg = @coupons_swaps.OvernightLeg::new(schedule, overnight)
        .withSpread(if basis_on_ibor_leg { 0.0 } else { spread })
        .withNotional(100.0)
        .withPaymentLag(payment_lag)
        .withTelescopicValueDates(
          value=telescopic_value_dates && averaging_method == @core.Compound,
        )
        .withAveragingMethod(averaging_method)
        .build()
      let other_leg = @coupons_swaps.IborLeg::new(schedule, ibor)
        .with_spread(if basis_on_ibor_leg { spread } else { 0.0 })
        .with_notional(100.0)
        .with_payment_lag(payment_lag)
        .build()
      basis_fair_swap(base_leg, other_leg, pricing_curve)
    }
  }) catch {
    @base.QlError::_ as error => fail(error.message())
    error => raise error
  }
}

///|
test "basisswapratehelpers.cpp::testOvernightIborBootstrapWithoutDiscountCurve" {
  check_overnight_ibor_bootstrap(false)
}

///|
test "basisswapratehelpers.cpp::testOvernightIborBootstrapWithDiscountCurve" {
  check_overnight_ibor_bootstrap(true)
}

///|
test "basisswapratehelpers.cpp::testOvernightIborBootstrapWithLateLinkedDiscountCurve" {
  check_overnight_ibor_bootstrap(true, late_discount=true)
}

///|
test "basisswapratehelpers.cpp::testOvernightIborBaseCurveBootstrapWithoutDiscountCurve" {
  check_overnight_ibor_bootstrap(false, bootstrap_base_curve=true)
}

///|
test "basisswapratehelpers.cpp::testOvernightIborBaseCurveBootstrapWithDiscountCurve" {
  check_overnight_ibor_bootstrap(true, bootstrap_base_curve=true)
}

///|
test "basisswapratehelpers.cpp::testOvernightIborBootstrapWithPaymentLag" {
  check_overnight_ibor_bootstrap(false, payment_lag=2)
  check_overnight_ibor_bootstrap(true, payment_lag=2)
  check_overnight_ibor_bootstrap(
    false,
    bootstrap_base_curve=true,
    payment_lag=2,
  )
  check_overnight_ibor_bootstrap(true, bootstrap_base_curve=true, payment_lag=2)
}

///|
test "basisswapratehelpers.cpp::testOvernightIborMarginOnIborLeg" {
  check_overnight_ibor_bootstrap(true, basis_on_ibor_leg=true)
}

///|
fn basis_overnight_coupon(
  flow : &@core.CashFlow,
) -> @coupons_swaps.OvernightIndexedCoupon raise {
  guard @coupons_swaps.as_overnight_indexed_coupon(flow) is Some(coupon) else {
    fail("expected an overnight coupon")
  }
  coupon
}

///|
fn check_overnight_overnight_bootstrap(
  external_discount : Bool,
  bootstrap_base_curve : Bool,
  late_discount~ : Bool = false,
) -> Unit raise {
  @observe.with_saved_settings(fn() raise {
    let today = basis_today()
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = basis_calendar()
    let known = basis_flat(today, 0.01)
    let discount = basis_handle()
    if external_discount && !late_discount {
      discount.link_to(Some(basis_flat(today, 0.005).get()))
    }
    let projected = basis_handle()
    let base_index = @ibor.FedFunds::new(
      forwarding=if bootstrap_base_curve { projected } else { known },
    ).as_overnight_index()
    let other_index = @ibor.Sofr::new(
      forwarding=if bootstrap_base_curve { known } else { projected },
    ).as_overnight_index()
    let quotes = [
      (1, 0.0008),
      (2, 0.0010),
      (3, 0.0011),
      (5, 0.0013),
      (10, 0.0015),
    ]
    let helpers : Array[&@bootstrap.BootstrapHelper] = []
    let basis_helpers = []
    for quote in quotes {
      let (years, spread) = quote
      let helper = @termstructures.OvernightOvernightBasisSwapRateHelper::new(
        @quotes.Value(spread),
        basis_years(years),
        2,
        calendar,
        @time.Following,
        false,
        Some(base_index),
        Some(other_index),
        discount_handle=discount,
        bootstrap_base_curve~,
        payment_lag=2,
        payment_frequency=@time.Quarterly,
        base_averaging_method=@core.Simple,
      )
      helpers.push(helper)
      basis_helpers.push(helper)
    }
    let legs = @swapbase.Swap::legs(basis_helpers[0].swap())
    let first_base_coupon = basis_overnight_coupon(legs[0][0])
    let first_other_coupon = basis_overnight_coupon(legs[1][0])
    assert_true(first_base_coupon.averagingMethod() == @core.Simple)
    assert_true(first_other_coupon.averagingMethod() == @core.Compound)
    assert_eq(legs[0].length(), 4)
    assert_eq(legs[1].length(), 4)
    let curve = basis_zero_curve(calendar, helpers)
    projected.link_to(Some(curve))
    if late_discount {
      let last = helpers[helpers.length() - 1]
      let _ = @yield.YieldTermStructure::discount(
        curve,
        @bootstrap.BootstrapHelper::pillar_date(last),
      )
      discount.link_to(Some(basis_flat(today, 0.005).get()))
    }
    let pricing_curve = if external_discount { discount } else { projected }
    let spot = calendar.advance(today, 2, @time.Days)
    for i, quote in quotes {
      let (years, spread) = quote
      let maturity = calendar.advance(
        spot,
        years,
        @time.Years,
        convention=@time.Following,
      )
      let schedule = basis_schedule(
        spot,
        maturity,
        basis_months(3),
        calendar,
        rule=@time.Forward,
      )
      let base_leg = @coupons_swaps.OvernightLeg::new(schedule, base_index)
        .withNotional(100.0)
        .withSpread(spread)
        .withPaymentLag(2)
        .withAveragingMethod(@core.Simple)
        .build()
      let other_leg = @coupons_swaps.OvernightLeg::new(schedule, other_index)
        .withNotional(100.0)
        .withPaymentLag(2)
        .withAveragingMethod(@core.Compound)
        .build()
      basis_fair_swap(base_leg, other_leg, pricing_curve)
      @testkit.assert_golden(
        basis_helpers[i].impliedQuote() - spread,
        0.0,
        atol=1.0e-8,
        rtol=0.0,
      )
    }
  }) catch {
    @base.QlError::_ as error => fail(error.message())
    error => raise error
  }
}

///|
test "basisswapratehelpers.cpp::testOvernightOvernightOtherCurveBootstrap" {
  check_overnight_overnight_bootstrap(false, false)
  check_overnight_overnight_bootstrap(true, false)
}

///|
test "basisswapratehelpers.cpp::testOvernightOvernightBaseCurveBootstrap" {
  check_overnight_overnight_bootstrap(false, true)
  check_overnight_overnight_bootstrap(true, true)
}

///|
test "basisswapratehelpers.cpp::testOvernightOvernightBootstrapWithLateLinkedDiscountCurve" {
  check_overnight_overnight_bootstrap(true, false, late_discount=true)
}

///|
test "basisswapratehelpers.cpp::testBasisSwapRateHelpersRejectNullIndexes" {
  @observe.with_saved_settings(fn() raise {
    let today = basis_today()
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = basis_calendar()
    let curve = basis_flat(today, 0.01)
    let ibor = basis_usd_libor(basis_months(3), curve)
    let overnight = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let make_ibor = (base, other) => {
      @termstructures.IborIborBasisSwapRateHelper::new(
        @quotes.Value(0.001),
        basis_years(2),
        2,
        calendar,
        @time.Following,
        false,
        base,
        other,
        curve,
        false,
      )
    }
    let make_overnight = (base, other) => {
      @termstructures.OvernightIborBasisSwapRateHelper::new(
        @quotes.Value(0.001),
        basis_years(2),
        2,
        calendar,
        @time.Following,
        false,
        base,
        other,
        discount_handle=curve,
      )
    }
    let missing_base_ibor = Ok(make_ibor(None, Some(ibor))) catch {
      error => Err(error)
    }
    let missing_other_ibor = Ok(make_ibor(Some(ibor), None)) catch {
      error => Err(error)
    }
    let missing_base_overnight = Ok(make_overnight(None, Some(ibor))) catch {
      error => Err(error)
    }
    let missing_other_overnight = Ok(make_overnight(Some(overnight), None)) catch {
      error => Err(error)
    }
    assert_true(
      missing_base_ibor
      is Err(@base.QlError::Requirement("null base ibor index")),
    )
    assert_true(
      missing_other_ibor
      is Err(@base.QlError::Requirement("null other ibor index")),
    )
    assert_true(
      missing_base_overnight
      is Err(@base.QlError::Requirement("null base overnight index")),
    )
    assert_true(
      missing_other_overnight
      is Err(@base.QlError::Requirement("null other ibor index")),
    )
  })
}

///|
fn basis_restore_coupon_settings(action : () -> Unit raise) -> Unit raise {
  let at_par = @coupons_swaps.usingAtParCoupons()
  defer (if at_par {
    @coupons_swaps.createAtParCoupons()
  } else {
    @coupons_swaps.createIndexedCoupons()
  })
  @observe.with_saved_settings(action)
}

///|
fn check_coupon_override(
  indexed : &@swapbase.Swap,
  at_par : &@swapbase.Swap,
  leg : Int32,
) -> Unit raise {
  let indexed_flows = @swapbase.Swap::leg(indexed, leg)
  let at_par_flows = @swapbase.Swap::leg(at_par, leg)
  guard @coupons_swaps.as_ibor_coupon(indexed_flows[0]) is Some(indexed_coupon) else {
    fail("expected an indexed ibor coupon")
  }
  guard @coupons_swaps.as_ibor_coupon(at_par_flows[0]) is Some(at_par_coupon) else {
    fail("expected an at-par ibor coupon")
  }
  assert_eq(
    @coupons_swaps.IborCoupon::fixingEndDate(indexed_coupon),
    @coupons_swaps.IborCoupon::fixingMaturityDate(indexed_coupon),
  )
  assert_true(
    @coupons_swaps.IborCoupon::fixingEndDate(at_par_coupon) !=
    @coupons_swaps.IborCoupon::fixingMaturityDate(at_par_coupon),
  )
}

///|
test "basisswapratehelpers.cpp::testIborIborIndexedCouponOverride" {
  basis_restore_coupon_settings(fn() raise {
    let today = @time.Date::new(2010, 1, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = basis_flat(today, 0.01)
    let calendar = basis_calendar()
    let base = basis_usd_libor(basis_months(3), curve)
    let other = basis_usd_libor(basis_months(6), curve)
    let make_helper = indexed => {
      @termstructures.IborIborBasisSwapRateHelper::new(
        @quotes.Value(0.001),
        basis_years(2),
        2,
        calendar,
        @time.Following,
        false,
        Some(base),
        Some(other),
        curve,
        false,
        use_indexed_coupons=indexed,
      )
    }
    @coupons_swaps.createAtParCoupons()
    let indexed = make_helper(true)
    @coupons_swaps.createIndexedCoupons()
    let at_par = make_helper(false)
    for leg in 0..<2 {
      check_coupon_override(indexed.swap(), at_par.swap(), leg)
    }
  })
}

///|
test "basisswapratehelpers.cpp::testOvernightIborDifferentPaymentFrequencies" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2010, 1, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = basis_flat(today, 0.01)
    let calendar = basis_calendar()
    let overnight = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let ibor = basis_usd_libor(basis_months(3), curve)
    for pair in [(@time.Annual, 2), (@time.NoFrequency, 1)] {
      let (frequency, count) = pair
      let helper = @termstructures.OvernightIborBasisSwapRateHelper::new(
        @quotes.Value(0.001),
        basis_years(2),
        2,
        calendar,
        @time.Following,
        false,
        Some(overnight),
        Some(ibor),
        discount_handle=curve,
        overnight_payment_frequency=frequency,
      )
      let legs = @swapbase.Swap::legs(helper.swap())
      assert_eq(legs[0].length(), count)
      assert_eq(legs[1].length(), 8)
    }
  })
}

///|
test "basisswapratehelpers.cpp::testOvernightIborIndexedCouponOverride" {
  basis_restore_coupon_settings(fn() raise {
    let today = @time.Date::new(2010, 1, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = basis_flat(today, 0.01)
    let calendar = basis_calendar()
    let overnight = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let ibor = basis_usd_libor(basis_months(3), curve)
    let make_helper = indexed => {
      @termstructures.OvernightIborBasisSwapRateHelper::new(
        @quotes.Value(0.001),
        basis_years(2),
        2,
        calendar,
        @time.Following,
        false,
        Some(overnight),
        Some(ibor),
        discount_handle=curve,
        overnight_payment_frequency=@time.Annual,
        use_indexed_coupons=indexed,
      )
    }
    @coupons_swaps.createAtParCoupons()
    let indexed = make_helper(true)
    @coupons_swaps.createIndexedCoupons()
    let at_par = make_helper(false)
    check_coupon_override(indexed.swap(), at_par.swap(), 1)
  })
}

///|
fn basis_coupon(flow : &@core.CashFlow) -> &@core.Coupon raise {
  guard @core.CashFlow::as_coupon(flow) is Some(coupon) else {
    fail("expected a coupon")
  }
  coupon
}

///|
test "basisswapratehelpers.cpp::testOvernightIborDateGenerationRule" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2010, 1, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = basis_flat(today, 0.01)
    let calendar = basis_calendar()
    let overnight = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let ibor = basis_usd_libor(basis_years(1), curve)
    let spot = calendar.advance(today, 2, @time.Days)
    for pair in [(@time.Backward, 6), (@time.Forward, 12)] {
      let (rule, months) = pair
      let helper = @termstructures.OvernightIborBasisSwapRateHelper::new(
        @quotes.Value(0.001),
        basis_months(18),
        2,
        calendar,
        @time.Following,
        false,
        Some(overnight),
        Some(ibor),
        discount_handle=curve,
        overnight_payment_frequency=@time.Annual,
        rule~,
      )
      for flows in @swapbase.Swap::legs(helper.swap()) {
        assert_eq(flows.length(), 2)
        assert_eq(
          @core.Coupon::accrual_end_date(basis_coupon(flows[0])),
          calendar.adjust(
            spot.add_period(basis_months(months)),
            convention=@time.Following,
          ),
        )
      }
      assert_eq(
        @bootstrap.BootstrapHelper::maturity_date(helper),
        calendar.adjust(
          spot.add_period(basis_months(18)),
          convention=@time.Following,
        ),
      )
    }
  })
}

///|
test "basisswapratehelpers.cpp::testOvernightOvernightDateGenerationRule" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2010, 1, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = basis_flat(today, 0.01)
    let calendar = basis_calendar()
    let base = @ibor.FedFunds::new(forwarding=curve).as_overnight_index()
    let other = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let spot = calendar.advance(today, 2, @time.Days)
    let backward = @termstructures.OvernightOvernightBasisSwapRateHelper::new(
      @quotes.Value(0.001),
      basis_months(18),
      2,
      calendar,
      @time.Following,
      false,
      Some(base),
      Some(other),
      discount_handle=curve,
      rule=@time.Backward,
    )
    let defaults = @termstructures.OvernightOvernightBasisSwapRateHelper::new(
      @quotes.Value(0.001),
      basis_months(18),
      2,
      calendar,
      @time.Following,
      false,
      Some(base),
      Some(other),
      discount_handle=curve,
    )
    let forward = @termstructures.OvernightOvernightBasisSwapRateHelper::new(
      @quotes.Value(0.001),
      basis_months(18),
      2,
      calendar,
      @time.Following,
      false,
      Some(base),
      Some(other),
      discount_handle=curve,
      rule=@time.Forward,
    )
    for leg in 0..<2 {
      let backward_flows = @swapbase.Swap::leg(backward.swap(), leg)
      let default_flows = @swapbase.Swap::leg(defaults.swap(), leg)
      let forward_flows = @swapbase.Swap::leg(forward.swap(), leg)
      assert_eq(backward_flows.length(), 2)
      assert_eq(default_flows.length(), 2)
      assert_eq(forward_flows.length(), 2)
      let backward_end = @core.Coupon::accrual_end_date(
        basis_coupon(backward_flows[0]),
      )
      assert_eq(
        backward_end,
        calendar.adjust(
          spot.add_period(basis_months(6)),
          convention=@time.Following,
        ),
      )
      assert_eq(
        @core.Coupon::accrual_end_date(basis_coupon(default_flows[0])),
        backward_end,
      )
      assert_eq(
        @core.Coupon::accrual_end_date(basis_coupon(forward_flows[0])),
        calendar.adjust(
          spot.add_period(basis_years(1)),
          convention=@time.Following,
        ),
      )
    }
    let maturity = calendar.adjust(
      spot.add_period(basis_months(18)),
      convention=@time.Following,
    )
    assert_eq(@bootstrap.BootstrapHelper::maturity_date(backward), maturity)
    assert_eq(@bootstrap.BootstrapHelper::maturity_date(defaults), maturity)
    assert_eq(@bootstrap.BootstrapHelper::maturity_date(forward), maturity)
  })
}

///|
test "basisswapratehelpers.cpp::testOvernightOvernightNoFrequency" {
  @observe.with_saved_settings(fn() raise {
    let today = basis_today()
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = basis_flat(today, 0.01)
    let base = @ibor.FedFunds::new(forwarding=curve).as_overnight_index()
    let other = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let helper = @termstructures.OvernightOvernightBasisSwapRateHelper::new(
      @quotes.Value(0.001),
      basis_years(5),
      2,
      basis_calendar(),
      @time.Following,
      false,
      Some(base),
      Some(other),
      discount_handle=curve,
      payment_frequency=@time.NoFrequency,
    )
    for flows in @swapbase.Swap::legs(helper.swap()) {
      assert_eq(flows.length(), 1)
      let coupon = basis_coupon(flows[0])
      assert_eq(
        @core.Coupon::accrual_start_date(coupon),
        @bootstrap.BootstrapHelper::earliest_date(helper),
      )
      assert_eq(
        @core.Coupon::accrual_end_date(coupon),
        @bootstrap.BootstrapHelper::maturity_date(helper),
      )
    }
  })
}

///|
test "basisswapratehelpers.cpp::testOvernightIborAveragingAndTelescopicValueDates" {
  @observe.with_saved_settings(fn() raise {
    let today = basis_today()
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = basis_flat(today, 0.01)
    let calendar = basis_calendar()
    let overnight = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let ibor = basis_usd_libor(basis_months(3), curve)
    let make_helper = (averaging_method, telescopic_value_dates) => {
      @termstructures.OvernightIborBasisSwapRateHelper::new(
        @quotes.Value(0.001),
        basis_years(2),
        2,
        calendar,
        @time.Following,
        false,
        Some(overnight),
        Some(ibor),
        discount_handle=curve,
        overnight_payment_frequency=@time.Annual,
        averaging_method~,
        telescopic_value_dates~,
      )
    }
    let full_simple = make_helper(@core.Simple, false)
    let telescopic_simple = make_helper(@core.Simple, true)
    let full_compounded = make_helper(@core.Compound, false)
    let telescopic_compounded = make_helper(@core.Compound, true)
    let full_simple_coupon = basis_overnight_coupon(
      @swapbase.Swap::leg(full_simple.swap(), 0)[0],
    )
    let telescopic_simple_coupon = basis_overnight_coupon(
      @swapbase.Swap::leg(telescopic_simple.swap(), 0)[0],
    )
    let full_compounded_coupon = basis_overnight_coupon(
      @swapbase.Swap::leg(full_compounded.swap(), 0)[0],
    )
    let telescopic_compounded_coupon = basis_overnight_coupon(
      @swapbase.Swap::leg(telescopic_compounded.swap(), 0)[0],
    )
    assert_true(full_simple_coupon.averagingMethod() == @core.Simple)
    assert_true(full_compounded_coupon.averagingMethod() == @core.Compound)
    assert_eq(
      telescopic_simple_coupon.valueDates().length(),
      full_simple_coupon.valueDates().length(),
    )
    assert_true(
      telescopic_compounded_coupon.valueDates().length() <
      full_compounded_coupon.valueDates().length(),
    )
    let legs = @swapbase.Swap::legs(telescopic_compounded.swap())
    let last_base = legs[0][legs[0].length() - 1]
    let last_other = legs[1][legs[1].length() - 1]
    let overnight_coupon = basis_overnight_coupon(last_base)
    guard @coupons_swaps.as_ibor_coupon(last_other) is Some(ibor_coupon) else {
      fail("expected an ibor coupon")
    }
    let fixing = @coupons_swaps.FloatingRateCoupon::fixingDate(overnight_coupon)
    let overnight_ibor = overnight.as_ibor_index()
    let overnight_end = overnight_ibor.maturity_date(
      overnight_ibor.value_date(fixing),
    )
    let latest = @cmp.maximum(
      @cmp.maximum(
        @observe.Event::date(last_base),
        @observe.Event::date(last_other),
      ),
      @cmp.maximum(
        @bootstrap.BootstrapHelper::maturity_date(telescopic_compounded),
        @cmp.maximum(
          overnight_end,
          @coupons_swaps.IborCoupon::fixingEndDate(ibor_coupon),
        ),
      ),
    )
    assert_eq(
      @bootstrap.BootstrapHelper::latest_relevant_date(telescopic_compounded),
      latest,
    )
  })
  check_overnight_ibor_bootstrap(
    true,
    averaging_method=@core.Simple,
    telescopic_value_dates=true,
  )
}

///|
test "basisswapratehelpers.cpp::testOvernightOvernightTelescopicValueDatesWithSimpleAveraging" {
  @observe.with_saved_settings(fn() raise {
    let today = basis_today()
    @observe.Settings::set(evaluation_date=Some(today))
    let base = @ibor.FedFunds::new(forwarding=basis_flat(today, 0.01)).as_overnight_index()
    let other = @ibor.Sofr::new().as_overnight_index()
    let calendar = basis_calendar()
    let make_helper = telescopic_value_dates => {
      @termstructures.OvernightOvernightBasisSwapRateHelper::new(
        @quotes.Value(0.001),
        basis_years(1),
        2,
        calendar,
        @time.Following,
        false,
        Some(base),
        Some(other),
        base_averaging_method=@core.Simple,
        telescopic_value_dates~,
      )
    }
    let full = @swapbase.Swap::legs(make_helper(false).swap())
    let telescopic = @swapbase.Swap::legs(make_helper(true).swap())
    let full_simple = basis_overnight_coupon(full[0][0])
    let telescopic_simple = basis_overnight_coupon(telescopic[0][0])
    let full_compounded = basis_overnight_coupon(full[1][0])
    let telescopic_compounded = basis_overnight_coupon(telescopic[1][0])
    assert_eq(
      telescopic_simple.valueDates().length(),
      full_simple.valueDates().length(),
    )
    assert_true(
      telescopic_compounded.valueDates().length() <
      full_compounded.valueDates().length(),
    )
    @testkit.assert_golden(
      @core.Coupon::rate(telescopic_simple) - @core.Coupon::rate(full_simple),
      0.0,
      atol=1.0e-14,
      rtol=0.0,
    )
  })
}

///|
fn check_basis_stub(
  flow : &@core.CashFlow,
  short_index : @indexes.IborIndex,
  long_index : @indexes.IborIndex,
) -> Unit raise {
  guard @coupons_swaps.as_stub_ibor_coupon(flow) is Some(coupon) else {
    fail("expected a stub ibor coupon")
  }
  let fixing = @coupons_swaps.IborCoupon::fixingDate(coupon)
  let value = @core.Coupon::accrual_start_date(coupon)
  let target = @core.Coupon::accrual_end_date(coupon)
  let short_maturity = short_index.maturity_date(value)
  let long_maturity = long_index.maturity_date(value)
  assert_true(short_maturity < target && target < long_maturity)
  let weight = target.days_since(short_maturity).to_double() /
    long_maturity.days_since(short_maturity).to_double()
  let short_fixing = @indexes.InterestRateIndex::fixing(short_index, fixing)
  let long_fixing = @indexes.InterestRateIndex::fixing(long_index, fixing)
  let expected = short_fixing + (long_fixing - short_fixing) * weight
  @testkit.assert_golden(
    @coupons_swaps.IborCoupon::indexFixing(coupon) - expected,
    0.0,
    atol=1.0e-14,
    rtol=0.0,
  )
}

///|
fn check_basis_stub_quotes(
  curve : @piecewise.PiecewiseYieldCurve,
  helpers : Array[&@bootstrap.BootstrapHelper],
) -> Unit raise {
  let _ = @yield.YieldTermStructure::discount_time(curve, 1.0)
  for helper in helpers {
    let error = @bootstrap.BootstrapHelper::implied_quote(helper) -
      @bootstrap.BootstrapHelper::quote(helper).get().value()
    @testkit.assert_golden(error, 0.0, atol=1.0e-10, rtol=0.0)
  }
}

///|
test "basisswapratehelpers.cpp::testOvernightIborStubIndexBootstrap" {
  @observe.with_saved_settings(fn() raise {
    let today = basis_today()
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.NewZealand::new()),
    )
    let short_curve = basis_flat(today, 0.02)
    let short_index = @ibor.Bkbm1M::new(forwarding=short_curve).as_ibor_index()
    let long_index = @ibor.Bkbm3M::new(forwarding=basis_flat(today, 0.04)).as_ibor_index()
    let overnight = @indexes.OvernightIndex::new(
      "Nzionia",
      0,
      @currencies.nzd_currency(),
      calendar,
      basis_counter(),
    )
    let selection = @coupons_swaps.StubIndexSelection::new(
      @coupons_swaps.Interpolated,
      [Some(short_index), Some(long_index)],
    )
    let make_helper = (basis, tenor) => {
      @termstructures.OvernightIborBasisSwapRateHelper::new(
        @quotes.Value(basis),
        tenor,
        0,
        calendar,
        @time.ModifiedFollowing,
        false,
        Some(overnight),
        Some(long_index),
        bootstrap_base_curve=true,
        use_indexed_coupons=true,
        ibor_stub_index_selection=selection,
      )
    }
    let stub = make_helper(12.0e-4, basis_months(8))
    let helpers : Array[&@bootstrap.BootstrapHelper] = [
      make_helper(10.0e-4, basis_months(6)),
      stub,
      make_helper(15.0e-4, basis_years(1)),
    ]
    check_basis_stub(
      @swapbase.Swap::leg(stub.swap(), 1)[0],
      short_index,
      long_index,
    )
    let curve = @piecewise.PiecewiseYieldCurve::new_with_settlement_days(
      0,
      calendar,
      helpers,
      basis_counter(),
      traits=@piecewise.Discount,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    check_basis_stub_quotes(curve, helpers)
    let overnight_with_curve = overnight.clone(short_curve)
    let rejected = Ok(
      @termstructures.OvernightIborBasisSwapRateHelper::new(
        @quotes.Value(10.0e-4),
        basis_months(8),
        0,
        calendar,
        @time.ModifiedFollowing,
        false,
        Some(overnight_with_curve),
        Some(long_index),
        use_indexed_coupons=true,
        ibor_stub_index_selection=selection,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(rejected is Err(@base.QlError::Requirement(_)))
  })
}

///|
test "basisswapratehelpers.cpp::testIborIborStubIndexBootstrap" {
  @observe.with_saved_settings(fn() raise {
    let today = basis_today()
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.NewZealand::new()),
    )
    let short_index = @ibor.Bkbm1M::new(forwarding=basis_flat(today, 0.02)).as_ibor_index()
    let base_index = @ibor.Bkbm3M::new().as_ibor_index()
    let other_index = @ibor.Bkbm6M::new(forwarding=basis_flat(today, 0.04)).as_ibor_index()
    let discount = basis_flat(today, 0.03)
    let selection = @coupons_swaps.StubIndexSelection::new(
      @coupons_swaps.Interpolated,
      [Some(short_index), Some(other_index)],
    )
    let make_helper = (basis, tenor) => {
      @termstructures.IborIborBasisSwapRateHelper::new(
        @quotes.Value(basis),
        tenor,
        0,
        calendar,
        @time.ModifiedFollowing,
        false,
        Some(base_index),
        Some(other_index),
        discount,
        true,
        use_indexed_coupons=true,
        other_stub_index_selection=selection,
      )
    }
    let stub = make_helper(12.0e-4, basis_months(8))
    let helpers : Array[&@bootstrap.BootstrapHelper] = [
      make_helper(10.0e-4, basis_months(6)),
      stub,
      make_helper(15.0e-4, basis_years(1)),
    ]
    check_basis_stub(
      @swapbase.Swap::leg(stub.swap(), 1)[0],
      short_index,
      other_index,
    )
    check_basis_stub_quotes(basis_zero_curve(calendar, helpers), helpers)
    let rejected = Ok(
      @termstructures.IborIborBasisSwapRateHelper::new(
        @quotes.Value(10.0e-4),
        basis_months(8),
        0,
        calendar,
        @time.ModifiedFollowing,
        false,
        Some(base_index),
        Some(other_index),
        discount,
        true,
        use_indexed_coupons=true,
        base_stub_index_selection=selection,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(rejected is Err(@base.QlError::Requirement(_)))
  })
}
