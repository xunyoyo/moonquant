// Ported from QuantLib v1.44 test-suite/crosscurrencyratehelpers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Marcin Rybacki
// Copyright (C) 2025 Uzair Beg
// Copyright (C) 2026 Kyrylo Protsenko

///|
test "crosscurrencyratehelpers.cpp::testConstNotionalCrossCurrencySwapRateHelperRelinking" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let actual365 = @daycounters.Actual365Fixed::new().to_day_counter()
    let usd_collateral = heston_reference_curve(today, 0.02, actual365)
    let eur_forward = heston_reference_curve(today, 0.017, actual365)
    let index = @ibor.Euribor::new(
      @time.Period::new(3, @time.Months),
      forwarding=eur_forward,
    ).as_ibor_index()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let helper = @xccy_helpers.ConstNotionalCrossCurrencySwapRateHelper::new(
      @quotes.make_quote_handle(0.018),
      @time.Period::new(5, @time.Years),
      2,
      calendar,
      @time.Following,
      true,
      @time.Annual,
      @daycounters.Thirty360::new(BondBasis).to_day_counter(),
      Some(index),
      usd_collateral,
      true,
    )
    let actual360 = @daycounters.Actual360::new().to_day_counter()
    let bootstrap_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.02, actual360,
    )
    @bootstrap.BootstrapHelper::set_term_structure(
      helper,
      Some(bootstrap_curve),
    )
    let old_quote = helper.impliedQuote()
    let bumped_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.03, actual365,
    )
    usd_collateral.link_to(Some(bumped_curve))
    assert_true(old_quote != helper.impliedQuote())
  })
}

///|
test "crosscurrencyratehelpers.cpp::testConstNotionalHelperFloatingLegConvention" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2026, 7, 29)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.WeekendsOnly::new()),
    )
    let collateral = heston_reference_curve(
      today,
      0.04,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let index = @indexes.OvernightIndex::new(
      "ON",
      2,
      @currencies.usd_currency(),
      calendar,
      @daycounters.Actual360::new().to_day_counter(),
      forwarding=collateral,
    ).as_ibor_index()
    assert_true(index.business_day_convention() == @time.Following)
    let helper = @xccy_helpers.ConstNotionalCrossCurrencySwapRateHelper::new(
      @quotes.make_quote_handle(0.0),
      @time.Period::new(1, @time.Years),
      2,
      calendar,
      @time.ModifiedFollowing,
      false,
      @time.Semiannual,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      Some(index),
      collateral,
      false,
      float_payment_frequency=@time.Semiannual,
    )
    let swap = helper.swap()
    let expected_maturity = @time.Date::new(2027, 7, 30)
    assert_true(
      @bootstrap.BootstrapHelper::maturity_date(helper) == expected_maturity,
    )
    assert_true(swap.fixedSchedule().end_date() == expected_maturity)
    assert_true(swap.floatSchedule().end_date() == expected_maturity)
    assert_true(swap.fixedPaymentBdc() == @time.ModifiedFollowing)
    assert_true(swap.floatPaymentBdc() == @time.ModifiedFollowing)
  })
}

///|
test "crosscurrencyratehelpers.cpp::testConstNotionalHelperFloatingPaymentFrequency" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2026, 7, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let collateral = heston_reference_curve(
      today,
      0.04,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let overnight = @indexes.OvernightIndex::new(
      "ON",
      0,
      @currencies.eur_currency(),
      calendar,
      @daycounters.Actual360::new().to_day_counter(),
      forwarding=collateral,
    ).as_ibor_index()
    let euribor = @ibor.Euribor::new(
      @time.Period::new(3, @time.Months),
      forwarding=collateral,
    ).as_ibor_index()
    let make_helper = (index, frequency) => {
      @xccy_helpers.ConstNotionalCrossCurrencySwapRateHelper::new(
        @quotes.make_quote_handle(0.01),
        @time.Period::new(1, @time.Years),
        2,
        calendar,
        @time.Following,
        false,
        @time.Annual,
        @daycounters.Actual365Fixed::new().to_day_counter(),
        Some(index),
        collateral,
        false,
        float_payment_frequency?=frequency,
      )
    }
    let missing_frequency = Ok(make_helper(overnight, None)) catch {
      error => Err(error)
    }
    assert_true(missing_frequency is Err(_))
    let swap = make_helper(overnight, Some(@time.Semiannual)).swap()
    assert_true(swap.floatSchedule().size() == 3)
    assert_true(swap.fixedSchedule().size() == 2)
    assert_true(make_helper(euribor, None).swap().floatSchedule().size() == 5)
    assert_true(
      make_helper(euribor, Some(@time.Semiannual)).swap().floatSchedule().size() ==
      3,
    )
    assert_true(
      make_helper(euribor, Some(@time.NoFrequency))
      .swap()
      .floatSchedule()
      .size() ==
      5,
    )
  })
}

///|
priv struct XccyMarket {
  today : @time.Date
  calendar : @time.Calendar
  day_counter : @time.DayCounter
  base_curve : @observe.Handle[&@yield.YieldTermStructure]
  quote_curve : @observe.Handle[&@yield.YieldTermStructure]
  base_index : @indexes.IborIndex
  quote_index : @indexes.IborIndex
  base_overnight : @indexes.IborIndex
  quote_overnight : @indexes.IborIndex
}

///|
fn XccyMarket::new() -> Self raise {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let today = calendar.adjust(@time.Date::new(2013, 9, 6))
  @observe.Settings::set(evaluation_date=Some(today))
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let base_curve = heston_reference_curve(today, 0.007, day_counter)
  let quote_curve = heston_reference_curve(today, 0.015, day_counter)
  let tenor = @time.Period::new(3, @time.Months)
  {
    today,
    calendar,
    day_counter,
    base_curve,
    quote_curve,
    base_index: @ibor.Euribor::new(tenor, forwarding=base_curve).as_ibor_index(),
    quote_index: @ibor.USDLibor::new(tenor, forwarding=quote_curve).as_ibor_index(),
    base_overnight: @ibor.Eonia::new(forwarding=base_curve)
    .as_overnight_index()
    .as_ibor_index(),
    quote_overnight: @ibor.Sofr::new(forwarding=quote_curve)
    .as_overnight_index()
    .as_ibor_index(),
  }
}

///|
fn xccy_basis_data() -> Array[(@time.Period, Double)] {
  // Moreni and Pallavicini (2015), section 4.2.1, Table 2.
  [
    (@time.Period::new(1, @time.Years), -14.5),
    (@time.Period::new(18, @time.Months), -18.5),
    (@time.Period::new(2, @time.Years), -20.5),
    (@time.Period::new(3, @time.Years), -23.75),
    (@time.Period::new(4, @time.Years), -25.5),
    (@time.Period::new(5, @time.Years), -26.5),
    (@time.Period::new(7, @time.Years), -26.75),
    (@time.Period::new(10, @time.Years), -26.25),
    (@time.Period::new(15, @time.Years), -24.75),
    (@time.Period::new(20, @time.Years), -23.25),
    (@time.Period::new(30, @time.Years), -20.50),
  ]
}

///|
fn XccyMarket::fixed_notional_helper(
  self : Self,
  tenor : @time.Period,
  basis : Double,
  collateral : @observe.Handle[&@yield.YieldTermStructure],
  base_collateral : Bool,
  base_basis : Bool,
  payment_lag~ : Int32 = 0,
) -> @xccy_helpers.ConstNotionalCrossCurrencyBasisSwapRateHelper raise {
  @xccy_helpers.ConstNotionalCrossCurrencyBasisSwapRateHelper::new(
    @quotes.make_quote_handle(basis * 1.0e-4),
    tenor,
    2,
    self.calendar,
    @time.Following,
    false,
    self.base_index,
    self.quote_index,
    collateral,
    base_collateral,
    base_basis,
    payment_lag~,
  )
}

///|
fn XccyMarket::fixed_notional_helpers(
  self : Self,
  base_collateral : Bool,
  base_basis : Bool,
) -> Array[&@bootstrap.BootstrapHelper] raise {
  let collateral = if base_collateral {
    self.base_curve
  } else {
    self.quote_curve
  }
  let helpers : Array[&@bootstrap.BootstrapHelper] = []
  for (tenor, basis) in xccy_basis_data() {
    helpers.push(
      self.fixed_notional_helper(
        tenor, basis, collateral, base_collateral, base_basis,
      ),
    )
  }
  helpers
}

///|
fn XccyMarket::resetting_helper(
  self : Self,
  tenor : @time.Period,
  basis : Double,
  base_collateral : Bool,
  base_basis : Bool,
  base_resettable : Bool,
  payment_frequency? : @time.Frequency,
  payment_lag~ : Int32 = 0,
  overnight~ : Bool = false,
  quote_frequency? : @time.Frequency,
) -> @xccy_helpers.MtMCrossCurrencyBasisSwapRateHelper raise {
  let collateral = if base_collateral {
    self.base_curve
  } else {
    self.quote_curve
  }
  let base_index = if overnight { self.base_overnight } else { self.base_index }
  let quote_index = if overnight {
    self.quote_overnight
  } else {
    self.quote_index
  }
  @xccy_helpers.MtMCrossCurrencyBasisSwapRateHelper::new(
    @quotes.make_quote_handle(basis * 1.0e-4),
    tenor,
    2,
    self.calendar,
    @time.Following,
    false,
    base_index,
    quote_index,
    collateral,
    base_collateral,
    base_basis,
    base_resettable,
    payment_frequency?,
    payment_lag~,
    quote_currency_payment_frequency?=quote_frequency,
  )
}

///|
fn XccyMarket::resetting_helpers(
  self : Self,
  base_collateral : Bool,
  base_basis : Bool,
  base_resettable : Bool,
  payment_frequency? : @time.Frequency,
  payment_lag~ : Int32 = 0,
  overnight~ : Bool = false,
  quote_frequency? : @time.Frequency,
) -> Array[&@bootstrap.BootstrapHelper] raise {
  let helpers : Array[&@bootstrap.BootstrapHelper] = []
  for (tenor, basis) in xccy_basis_data() {
    helpers.push(
      self.resetting_helper(
        tenor,
        basis,
        base_collateral,
        base_basis,
        base_resettable,
        payment_frequency?,
        payment_lag~,
        overnight~,
        quote_frequency?,
      ),
    )
  }
  helpers
}

///|
fn xccy_bootstrap(
  today : @time.Date,
  helpers : Array[&@bootstrap.BootstrapHelper],
  day_counter : @time.DayCounter,
) -> @piecewise.PiecewiseYieldCurve raise {
  let curve = @piecewise.PiecewiseYieldCurve::new(
    today,
    helpers,
    day_counter,
    traits=@piecewise.Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
  )
  @curvebase.TermStructure::enable_extrapolation(curve)
  curve
}

///|
fn xccy_check_zeros(
  market : XccyMarket,
  lhs_helpers : Array[&@bootstrap.BootstrapHelper],
  rhs_helpers : Array[&@bootstrap.BootstrapHelper],
  tolerance : Double,
) -> Unit raise {
  let lhs : &@yield.YieldTermStructure = xccy_bootstrap(
    market.today,
    lhs_helpers,
    market.day_counter,
  )
  let rhs : &@yield.YieldTermStructure = xccy_bootstrap(
    market.today,
    rhs_helpers,
    market.day_counter,
  )
  for helper in lhs_helpers {
    let date = @bootstrap.BootstrapHelper::maturity_date(helper)
    let actual = lhs
      .zero_rate_date(date, market.day_counter, @curvebase.Continuous)
      .rate()
    let expected = rhs
      .zero_rate_date(date, market.day_counter, @curvebase.Continuous)
      .rate()
    @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
  }
}

///|
fn xccy_check_resetting_curve(
  base_collateral : Bool,
  base_basis : Bool,
  base_resettable : Bool,
  payment_frequency? : @time.Frequency,
  payment_lag~ : Int32 = 0,
  overnight~ : Bool = false,
  quote_frequency? : @time.Frequency,
) -> Unit raise {
  @testkit.with_saved_settings(() => {
    let market = XccyMarket::new()
    let resetting = market.resetting_helpers(
      base_collateral,
      base_basis,
      base_resettable,
      payment_frequency?,
      payment_lag~,
      overnight~,
      quote_frequency?,
    )
    let constant = market.fixed_notional_helpers(base_collateral, base_basis)
    xccy_check_zeros(market, resetting, constant, 1.0e-4 * 5.0)
  })
}

///|
fn xccy_basis_leg(
  market : XccyMarket,
  tenor : @time.Period,
  index : @indexes.IborIndex,
  notional : Double,
  basis : Double,
) -> Array[&@cashflows.CashFlow] raise {
  let settlement = market.calendar.advance(market.today, 2, @time.Days)
  let schedule = @schedules.MakeSchedule::new()
    .from(settlement)
    .to(settlement.add_period(tenor))
    .with_tenor(@indexes.InterestRateIndex::tenor(index))
    .with_calendar(market.calendar)
    .with_convention(@time.Following)
    .end_of_month(flag=false)
    .backwards()
    .build()
  let leg = @coupons_swaps.IborLeg::new(schedule, index)
    .with_notional(notional)
    .with_spread(basis)
    .build()
  let start = @cashflows.CashFlows::startDate(leg)
  let end = @cashflows.CashFlows::maturityDate(leg)
  leg.push(@cashflows.SimpleCashFlow::new(-notional, start))
  leg.push(@cashflows.SimpleCashFlow::new(notional, end))
  leg
}

///|
fn xccy_check_constant_notional_npv(
  base_collateral : Bool,
  base_basis : Bool,
) -> Unit raise {
  @testkit.with_saved_settings(() => {
    let market = XccyMarket::new()
    let helpers = market.fixed_notional_helpers(base_collateral, base_basis)
    let foreign = @observe.Handle::new(@observe.Observable::node)
    let curve : &@yield.YieldTermStructure = xccy_bootstrap(
      market.today,
      helpers,
      market.day_counter,
    )
    foreign.link_to(Some(curve))
    let collateral = if base_collateral {
      market.base_curve
    } else {
      market.quote_curve
    }
    let (base_discount, quote_discount) = if base_collateral {
      (collateral, foreign)
    } else {
      (foreign, collateral)
    }
    let fx_spot = 1.25
    let base_engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve=base_discount,
    )
    let quote_engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve=quote_discount,
    )
    for (tenor, quote) in xccy_basis_data() {
      let basis = quote * 1.0e-4
      let base_leg = xccy_basis_leg(
        market,
        tenor,
        market.base_index,
        1.0,
        if base_basis {
          basis
        } else {
          0.0
        },
      )
      let quote_leg = xccy_basis_leg(
        market,
        tenor,
        market.quote_index,
        fx_spot,
        if base_basis {
          0.0
        } else {
          basis
        },
      )
      let base_swap = @swapbase.SwapBase::with_legs([base_leg], [false])
      let quote_swap = @swapbase.SwapBase::with_legs([quote_leg], [true])
      @swapbase.set_swap_pricing_engine(base_swap, base_engine)
      @swapbase.set_swap_pricing_engine(quote_swap, quote_engine)
      let base_npv = @valuation.Instrument::npv(base_swap)
      let quote_npv = @valuation.Instrument::npv(quote_swap)
      @testkit.assert_golden(
        fx_spot * base_npv + quote_npv,
        0.0,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}

///|
test "crosscurrencyratehelpers.cpp::testConstNotionalBasisSwapsWithCollateralInQuoteAndBasisInBaseCcy" {
  xccy_check_constant_notional_npv(false, true)
}

///|
test "crosscurrencyratehelpers.cpp::testConstNotionalBasisSwapsWithCollateralInBaseAndBasisInQuoteCcy" {
  xccy_check_constant_notional_npv(true, false)
}

///|
test "crosscurrencyratehelpers.cpp::testConstNotionalBasisSwapsWithCollateralAndBasisInBaseCcy" {
  xccy_check_constant_notional_npv(true, true)
}

///|
test "crosscurrencyratehelpers.cpp::testConstNotionalBasisSwapsWithCollateralAndBasisInQuoteCcy" {
  xccy_check_constant_notional_npv(false, false)
}

///|
test "crosscurrencyratehelpers.cpp::testResettingBasisSwapsWithCollateralInQuoteAndBasisInBaseCcy" {
  xccy_check_resetting_curve(false, true, false)
}

///|
test "crosscurrencyratehelpers.cpp::testResettingBasisSwapsWithCollateralInBaseAndBasisInQuoteCcy" {
  xccy_check_resetting_curve(true, false, true)
}

///|
test "crosscurrencyratehelpers.cpp::testResettingBasisSwapsWithCollateralAndBasisInBaseCcy" {
  xccy_check_resetting_curve(true, true, true)
}

///|
test "crosscurrencyratehelpers.cpp::testResettingBasisSwapsWithCollateralAndBasisInQuoteCcy" {
  xccy_check_resetting_curve(false, false, false)
}

///|
test "crosscurrencyratehelpers.cpp::testResettingBasisSwapsWithArbitraryFreq" {
  xccy_check_resetting_curve(false, true, false, payment_frequency=@time.Weekly)
}

///|
test "crosscurrencyratehelpers.cpp::testResettingBasisSwapsWithAsymmetricFrequencies" {
  xccy_check_resetting_curve(
    false,
    true,
    false,
    payment_frequency=@time.Semiannual,
    quote_frequency=@time.Quarterly,
  )
}

///|
test "crosscurrencyratehelpers.cpp::testResettingBasisSwapsWithPaymentLag" {
  xccy_check_resetting_curve(false, true, false, payment_lag=2)
}

///|
test "crosscurrencyratehelpers.cpp::testResettingBasisSwapsWithOvernightIndex" {
  xccy_check_resetting_curve(
    false,
    true,
    false,
    payment_frequency=@time.Quarterly,
    overnight=true,
  )
}

///|
test "crosscurrencyratehelpers.cpp::testResettingBasisSwapsWithOvernightIndexException" {
  let result = Ok(
    xccy_check_resetting_curve(false, true, false, overnight=true),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Requirement(_)))
}

///|
test "crosscurrencyratehelpers.cpp::testExceptionWhenInstrumentTenorShorterThanIndexFrequency" {
  @testkit.with_saved_settings(() => {
    let market = XccyMarket::new()
    let empty = @observe.Handle::new(@observe.Observable::node)
    let result = Ok(
      market.fixed_notional_helper(
        @time.Period::new(1, @time.Months),
        10.0,
        empty,
        true,
        true,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.QlError::Requirement(_)))
  })
}

///|
test "crosscurrencyratehelpers.cpp::testResettingBasisSwapsTreatNoFrequencyAsUnset" {
  @testkit.with_saved_settings(() => {
    let market = XccyMarket::new()
    let defaults = market.resetting_helpers(false, true, false)
    let explicit = market.resetting_helpers(
      false,
      true,
      false,
      payment_frequency=@time.NoFrequency,
      quote_frequency=@time.NoFrequency,
    )
    xccy_check_zeros(market, defaults, explicit, 1.0e-12)
  })
}

///|
test "crosscurrencyratehelpers.cpp::testResettingBasisSwapsQuoteFrequencyDefaultsToBase" {
  @testkit.with_saved_settings(() => {
    let market = XccyMarket::new()
    let defaults = market.resetting_helpers(
      false,
      true,
      false,
      payment_frequency=@time.Semiannual,
    )
    let explicit = market.resetting_helpers(
      false,
      true,
      false,
      payment_frequency=@time.Semiannual,
      quote_frequency=@time.Semiannual,
    )
    xccy_check_zeros(market, defaults, explicit, 1.0e-12)
  })
}

///|
test "crosscurrencyratehelpers.cpp::testBasisHelpersWithPaymentLagMatchUnderlyingSwaps" {
  @testkit.with_saved_settings(() => {
    let market = XccyMarket::new()
    let tenor = @time.Period::new(5, @time.Years)
    let curve = market.base_curve.get()
    let constant = market.fixed_notional_helper(
      tenor,
      -20.0,
      market.quote_curve,
      false,
      true,
      payment_lag=2,
    )
    @bootstrap.BootstrapHelper::set_term_structure(constant, Some(curve))
    @testkit.assert_golden(
      constant.impliedQuote(),
      constant.swap().fairPaySpread(),
      atol=1.0e-12,
      rtol=0.0,
    )
    let resetting = market.resetting_helper(
      tenor,
      -20.0,
      false,
      true,
      false,
      payment_lag=2,
    )
    @bootstrap.BootstrapHelper::set_term_structure(resetting, Some(curve))
    @testkit.assert_golden(
      resetting.impliedQuote(),
      resetting.swap().fairFxBaseSpread(),
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "crosscurrencyratehelpers.cpp::testConstNotionalHelperIgnoresIndexFixingCalendar" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2026, 7, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.WeekendsOnly::new()),
    )
    let us_calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(market=@calendars.GovernmentBond),
      ),
    )
    let actual360 = @daycounters.Actual360::new().to_day_counter()
    let collateral = heston_reference_curve(today, 0.04, actual360)
    let weekend = @indexes.OvernightIndex::new(
      "ON weekend",
      2,
      @currencies.usd_currency(),
      calendar,
      actual360,
      forwarding=collateral,
    ).as_ibor_index()
    let us = @indexes.OvernightIndex::new(
      "ON US",
      2,
      @currencies.usd_currency(),
      us_calendar,
      actual360,
      forwarding=collateral,
    ).as_ibor_index()
    let expected = @time.Date::new(2027, 7, 5)
    assert_true(
      @indexes.InterestRateIndex::fixing_calendar(us).is_holiday(expected),
    )
    let make_helper = index => {
      @xccy_helpers.ConstNotionalCrossCurrencySwapRateHelper::new(
        @quotes.make_quote_handle(0.0),
        @time.Period::new(1, @time.Years),
        2,
        calendar,
        @time.ModifiedFollowing,
        false,
        @time.Semiannual,
        @daycounters.Actual365Fixed::new().to_day_counter(),
        Some(index),
        collateral,
        false,
        float_payment_frequency=@time.Semiannual,
      )
    }
    let weekend_helper = make_helper(weekend)
    let us_helper = make_helper(us)
    assert_true(weekend_helper.swap().floatSchedule().end_date() == expected)
    assert_true(us_helper.swap().floatSchedule().end_date() == expected)
    assert_true(us_helper.swap().fixedSchedule().end_date() == expected)
    assert_true(
      @bootstrap.BootstrapHelper::maturity_date(us_helper) ==
      @bootstrap.BootstrapHelper::maturity_date(weekend_helper),
    )
    assert_false(
      @indexes.InterestRateIndex::fixing_calendar(us).equal(
        @indexes.InterestRateIndex::fixing_calendar(weekend),
      ),
    )
  })
}

///|
test "crosscurrencyratehelpers.cpp::testPaymentLagDoesNotDelayNotionalExchanges" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2026, 7, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let actual365 = @daycounters.Actual365Fixed::new().to_day_counter()
    let collateral = heston_reference_curve(today, 0.02, actual365)
    let forwarding = heston_reference_curve(today, 0.017, actual365)
    let tenor = @time.Period::new(3, @time.Months)
    let index = @ibor.Euribor::new(tenor, forwarding~).as_ibor_index()
    let helper = @xccy_helpers.ConstNotionalCrossCurrencySwapRateHelper::new(
      @quotes.make_quote_handle(0.02),
      tenor,
      2,
      calendar,
      @time.Following,
      false,
      @time.Quarterly,
      @daycounters.Actual360::new().to_day_counter(),
      Some(index),
      collateral,
      false,
      payment_lag=2,
    )
    let effective = @time.Date::new(2026, 7, 17)
    let maturity = @time.Date::new(2026, 10, 19)
    let coupon_payment = @time.Date::new(2026, 10, 21)
    for leg in @swapbase.Swap::legs(helper.swap()) {
      assert_eq(leg.length(), 3)
      assert_true(@observe.Event::date(leg[0]) == effective)
      assert_true(@observe.Event::date(leg[1]) == maturity)
      assert_true(@observe.Event::date(leg[2]) == coupon_payment)
    }
    assert_true(@bootstrap.BootstrapHelper::earliest_date(helper) == effective)
    assert_true(@bootstrap.BootstrapHelper::maturity_date(helper) == maturity)
    assert_true(
      @bootstrap.BootstrapHelper::latest_date(helper) == coupon_payment,
    )
  })
}

///|
fn xccy_check_fixed_floating_npv(
  collateral_on_fixed : Bool,
  payment_lag : Int32,
) -> Unit raise {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2030, 3, 20)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let collateral = heston_reference_curve(today, 0.02, dc)
    let forwarding = heston_reference_curve(today, 0.017, dc)
    let index_tenor = @time.Period::new(3, @time.Months)
    let index = @ibor.Euribor::new(index_tenor, forwarding~).as_ibor_index()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let fixed_dc = @daycounters.Thirty360::new(BondBasis).to_day_counter()
    let bdc = @time.Following
    let quotes = [(5, 0.018), (7, 0.019), (10, 0.022), (15, 0.024), (20, 0.028)]
    let helpers : Array[&@bootstrap.BootstrapHelper] = []
    for (years, rate) in quotes {
      helpers.push(
        @xccy_helpers.ConstNotionalCrossCurrencySwapRateHelper::new(
          @quotes.make_quote_handle(rate),
          @time.Period::new(years, @time.Years),
          5,
          calendar,
          bdc,
          true,
          @time.Annual,
          fixed_dc,
          Some(index),
          collateral,
          collateral_on_fixed,
          payment_lag~,
        ),
      )
    }
    let curve : &@yield.YieldTermStructure = xccy_bootstrap(today, helpers, dc)
    let bootstrapped = @observe.Handle::new(@observe.Observable::node)
    bootstrapped.link_to(Some(curve))
    let (fixed_discount, float_discount) = if collateral_on_fixed {
      (collateral, bootstrapped)
    } else {
      (bootstrapped, collateral)
    }
    let fixed_engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve=fixed_discount,
    )
    let float_engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve=float_discount,
    )
    let settlement = calendar.advance(today, 5, @time.Days)
    for (years, rate) in quotes {
      let tenor = @time.Period::new(years, @time.Years)
      let maturity = calendar.advance_period(
        settlement,
        tenor,
        convention=bdc,
        end_of_month=true,
      )
      let fixed_schedule = @schedules.Schedule::new(
        settlement,
        maturity,
        @time.Period::new(1, @time.Years),
        calendar,
        bdc,
        bdc,
        @time.Forward,
        true,
      )
      let float_schedule = @schedules.Schedule::new(
        settlement,
        maturity,
        index_tenor,
        calendar,
        bdc,
        bdc,
        @time.Forward,
        false,
      )
      let fixed_coupons = @cashflows.FixedRateLeg::new(fixed_schedule)
        .with_notional(1.0)
        .with_coupon_rate(rate, fixed_dc)
        .with_payment_lag(payment_lag)
        .with_payment_adjustment(bdc)
        .with_payment_calendar(calendar)
        .build()
      let float_coupons = @coupons_swaps.IborLeg::new(float_schedule, index)
        .with_notional(1.0)
        .with_spread(0.0)
        .with_payment_lag(payment_lag)
        .with_payment_adjustment(bdc)
        .with_payment_calendar(calendar)
        .build()
      let start = @cashflows.CashFlows::startDate(fixed_coupons)
      let end = @cashflows.CashFlows::maturityDate(fixed_coupons)
      let initial : &@cashflows.CashFlow = @cashflows.SimpleCashFlow::new(
        -1.0, start,
      )
      let final : &@cashflows.CashFlow = @cashflows.SimpleCashFlow::new(
        1.0, end,
      )
      let fixed = @swapbase.SwapBase::with_legs(
        [[initial, ..fixed_coupons, final]],
        [true],
      )
      let float = @swapbase.SwapBase::with_legs(
        [[initial, ..float_coupons, final]],
        [false],
      )
      @swapbase.set_swap_pricing_engine(fixed, fixed_engine)
      @swapbase.set_swap_pricing_engine(float, float_engine)
      let npv = @valuation.Instrument::npv(fixed) +
        @valuation.Instrument::npv(float)
      @testkit.assert_golden(npv, 0.0, atol=1.0e-10, rtol=0.0)
    }
  })
}

///|
test "crosscurrencyratehelpers.cpp::testConstNotionalHelperCollateralOnFixedLeg" {
  xccy_check_fixed_floating_npv(true, 0)
}

///|
test "crosscurrencyratehelpers.cpp::testConstNotionalHelperCollateralOnFloatingLeg" {
  xccy_check_fixed_floating_npv(false, 5)
}

///|
fn xccy_underlying_flow(flow : &@cashflows.CashFlow) -> &@cashflows.CashFlow {
  match @fx.as_fx_reset_coupon(flow) {
    Some(coupon) => {
      let underlying : &@cashflows.CashFlow = coupon.underlying()
      underlying
    }
    None => flow
  }
}

///|
fn xccy_check_coupon_mode(
  legs : Array[Array[&@cashflows.CashFlow]],
  indexed : Bool,
) -> Unit raise {
  let mut checked = 0
  for leg in legs {
    for flow in leg {
      if @coupons_swaps.as_ibor_coupon(xccy_underlying_flow(flow))
        is Some(coupon) {
        checked += 1
        guard @coupons_swaps.FloatingRateCoupon::pricer(coupon) is Some(pricer) else {
          fail("missing floating-rate coupon pricer")
        }
        guard pricer.as_ibor_pricer() is Some(ibor_pricer) else {
          fail("missing Ibor coupon pricer")
        }
        assert_eq(ibor_pricer.useIndexedCoupon(), indexed)
        break
      }
    }
  }
  assert_true(checked > 0)
}

///|
test "crosscurrencyratehelpers.cpp::testIndexedCouponOverrides" {
  @testkit.with_saved_settings(() => {
    let saved_at_par = @coupons_swaps.usingAtParCoupons()
    defer (if saved_at_par {
      @coupons_swaps.createAtParCoupons()
    } else {
      @coupons_swaps.createIndexedCoupons()
    })
    for
      (at_par, override, indexed) in [
        (true, Some(true), true),
        (false, Some(false), false),
        (true, None, false),
        (false, None, true),
      ] {
      if at_par {
        @coupons_swaps.createAtParCoupons()
      } else {
        @coupons_swaps.createIndexedCoupons()
      }
      let market = XccyMarket::new()
      let tenor = @time.Period::new(2, @time.Years)
      let quote = @quotes.make_quote_handle(-20.0 * 1.0e-4)
      let constant = @xccy_helpers.ConstNotionalCrossCurrencyBasisSwapRateHelper::new(
        quote,
        tenor,
        2,
        market.calendar,
        @time.Following,
        false,
        market.base_index,
        market.quote_index,
        market.quote_curve,
        false,
        true,
        payment_frequency=@time.Semiannual,
        quote_currency_payment_frequency=@time.Semiannual,
        use_indexed_coupons=override,
      )
      xccy_check_coupon_mode(@swapbase.Swap::legs(constant.swap()), indexed)
      let mtm = @xccy_helpers.MtMCrossCurrencyBasisSwapRateHelper::new(
        quote,
        tenor,
        2,
        market.calendar,
        @time.Following,
        false,
        market.base_index,
        market.quote_index,
        market.quote_curve,
        false,
        true,
        false,
        payment_frequency=@time.Semiannual,
        quote_currency_payment_frequency=@time.Semiannual,
        use_indexed_coupons=override,
      )
      xccy_check_coupon_mode(@swapbase.Swap::legs(mtm.swap()), indexed)
      let fixed = @xccy_helpers.ConstNotionalCrossCurrencySwapRateHelper::new(
        @quotes.make_quote_handle(0.01),
        tenor,
        2,
        market.calendar,
        @time.Following,
        false,
        @time.Annual,
        @daycounters.Thirty360::new(BondBasis).to_day_counter(),
        Some(market.quote_index),
        market.quote_curve,
        false,
        use_indexed_coupons=override,
      )
      xccy_check_coupon_mode(@swapbase.Swap::legs(fixed.swap()), indexed)
    }
  })
}

///|
priv struct XccyStubMarket {
  today : @time.Date
  dc : @time.DayCounter
  calendar : @time.Calendar
  short_index : @indexes.IborIndex
  long_index : @indexes.IborIndex
  usd_index : @indexes.IborIndex
  collateral : @observe.Handle[&@yield.YieldTermStructure]
  selection : @coupons_swaps.StubIndexSelection
}

///|
fn XccyStubMarket::new() -> Self raise {
  let today = @time.Date::new(2026, 5, 27)
  @observe.Settings::set(evaluation_date=Some(today))
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let short_index = @ibor.Bkbm2M::new(
    forwarding=heston_reference_curve(today, 0.02, dc),
  ).as_ibor_index()
  let long_index = @ibor.Bkbm3M::new(
    forwarding=heston_reference_curve(today, 0.04, dc),
  ).as_ibor_index()
  let collateral = heston_reference_curve(
    today,
    0.015,
    @daycounters.Actual360::new().to_day_counter(),
  )
  let usd_index = @ibor.Sofr::new(forwarding=collateral)
    .as_overnight_index()
    .as_ibor_index()
  let selection = @coupons_swaps.StubIndexSelection::new(
    @coupons_swaps.Interpolated,
    [Some(short_index), Some(long_index)],
  )
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.NewZealand::new()),
  )
  {
    today,
    dc,
    calendar,
    short_index,
    long_index,
    usd_index,
    collateral,
    selection,
  }
}

///|
fn XccyStubMarket::check_coupon(
  self : Self,
  leg : Array[&@cashflows.CashFlow],
) -> (Double, Double) raise {
  for flow in leg {
    let underlying = xccy_underlying_flow(flow)
    if @coupons_swaps.as_ibor_coupon(underlying) is Some(_) {
      guard @coupons_swaps.as_stub_ibor_coupon(underlying) is Some(coupon) else {
        fail("first Ibor coupon is missing the interpolated stub")
      }
      let fixing = @coupons_swaps.IborCoupon::fixingDate(coupon)
      let start = @cashflows.Coupon::accrual_start_date(coupon)
      let target = @cashflows.Coupon::accrual_end_date(coupon)
      let short_maturity = @indexes.InterestRateIndex::maturity_date(
        self.short_index,
        start,
      )
      let long_maturity = @indexes.InterestRateIndex::maturity_date(
        self.long_index,
        start,
      )
      assert_true(short_maturity < target && target < long_maturity)
      let short_rate = @indexes.InterestRateIndex::fixing(
        self.short_index,
        fixing,
      )
      let long_rate = @indexes.InterestRateIndex::fixing(
        self.long_index,
        fixing,
      )
      let weight = target.days_since(short_maturity).to_double() /
        long_maturity.days_since(short_maturity).to_double()
      let expected = short_rate + (long_rate - short_rate) * weight
      let actual = @coupons_swaps.IborCoupon::indexFixing(coupon)
      @testkit.assert_golden(actual, expected, atol=1.0e-14, rtol=0.0)
      return (actual, long_rate)
    }
  }
  fail("missing Ibor coupon")
}

///|
fn XccyStubMarket::bootstrap_and_check(
  self : Self,
  helpers : Array[&@bootstrap.BootstrapHelper],
) -> &@yield.YieldTermStructure raise {
  let curve : &@yield.YieldTermStructure = xccy_bootstrap(
    self.today,
    helpers,
    self.dc,
  )
  ignore(curve.discount_time(1.0))
  for helper in helpers {
    @testkit.assert_golden(
      helper.implied_quote(),
      helper.quote().get().value(),
      atol=1.0e-10,
      rtol=0.0,
    )
  }
  curve
}

///|
fn xccy_stub_tenors() -> Array[@time.Period] {
  [
    @time.Period::new(6, @time.Months),
    @time.Period::new(9, @time.Months),
    @time.Period::new(1, @time.Years),
  ]
}

///|
fn XccyStubMarket::constant_helper(
  self : Self,
  basis : Double,
  tenor : @time.Period,
  quote_stub : Bool,
  selection : @coupons_swaps.StubIndexSelection,
) -> @xccy_helpers.ConstNotionalCrossCurrencyBasisSwapRateHelper raise {
  let default = @coupons_swaps.StubIndexSelection::default_selection()
  let (base_index, quote_index, base_selection, quote_selection) = if quote_stub {
    (self.usd_index, self.long_index, default, selection)
  } else {
    (self.long_index, self.usd_index, selection, default)
  }
  @xccy_helpers.ConstNotionalCrossCurrencyBasisSwapRateHelper::new(
    @quotes.make_quote_handle(basis),
    tenor,
    2,
    self.calendar,
    @time.ModifiedFollowing,
    false,
    base_index,
    quote_index,
    self.collateral,
    quote_stub,
    true,
    payment_frequency=@time.Quarterly,
    quote_currency_payment_frequency=@time.Quarterly,
    use_indexed_coupons=Some(true),
    payment_lag_on_notional_exchanges=false,
    base_stub_index_selection=base_selection,
    quote_stub_index_selection=quote_selection,
  )
}

///|
fn XccyStubMarket::mtm_helper(
  self : Self,
  basis : Double,
  tenor : @time.Period,
  quote_stub : Bool,
  base_resettable : Bool,
  selection : @coupons_swaps.StubIndexSelection,
) -> @xccy_helpers.MtMCrossCurrencyBasisSwapRateHelper raise {
  let default = @coupons_swaps.StubIndexSelection::default_selection()
  let (base_index, quote_index, base_selection, quote_selection) = if quote_stub {
    (self.usd_index, self.long_index, default, selection)
  } else {
    (self.long_index, self.usd_index, selection, default)
  }
  @xccy_helpers.MtMCrossCurrencyBasisSwapRateHelper::new(
    @quotes.make_quote_handle(basis),
    tenor,
    2,
    self.calendar,
    @time.ModifiedFollowing,
    false,
    base_index,
    quote_index,
    self.collateral,
    quote_stub,
    true,
    base_resettable,
    payment_frequency=@time.Quarterly,
    quote_currency_payment_frequency=@time.Quarterly,
    use_indexed_coupons=Some(true),
    base_stub_index_selection=base_selection,
    quote_stub_index_selection=quote_selection,
  )
}

///|
test "crosscurrencyratehelpers.cpp::testConstNotionalBasisSwapsWithInterpolatedStubIndex" {
  @testkit.with_saved_settings(() => {
    let market = XccyStubMarket::new()
    let tenors = xccy_stub_tenors()
    let stub = market.constant_helper(
      -7.0e-4,
      tenors[1],
      false,
      market.selection,
    )
    ignore(market.check_coupon(@swapbase.Swap::legs(stub.swap())[0]))
    let interpolated = market.bootstrap_and_check([
      market.constant_helper(-5.0e-4, tenors[0], false, market.selection),
      stub,
      market.constant_helper(-9.0e-4, tenors[2], false, market.selection),
    ])
    let default = @coupons_swaps.StubIndexSelection::default_selection()
    let plain : &@yield.YieldTermStructure = xccy_bootstrap(
      market.today,
      [
        market.constant_helper(-5.0e-4, tenors[0], false, default),
        market.constant_helper(-7.0e-4, tenors[1], false, default),
        market.constant_helper(-9.0e-4, tenors[2], false, default),
      ],
      market.dc,
    )
    let date = @bootstrap.BootstrapHelper::maturity_date(stub)
    assert_true(
      (interpolated.discount(date) - plain.discount(date)).abs() > 1.0e-6,
    )
  })
}

///|
test "crosscurrencyratehelpers.cpp::testResettingBasisSwapsWithInterpolatedStubIndex" {
  @testkit.with_saved_settings(() => {
    let market = XccyStubMarket::new()
    let tenors = xccy_stub_tenors()
    for base_resettable in [false, true] {
      let stub = market.mtm_helper(
        -7.0e-4,
        tenors[1],
        false,
        base_resettable,
        market.selection,
      )
      let (actual, long_rate) = market.check_coupon(
        @swapbase.Swap::legs(stub.swap())[0],
      )
      assert_true((actual - long_rate).abs() > 1.0e-4)
      let interpolated = market.bootstrap_and_check([
        market.mtm_helper(
          -5.0e-4,
          tenors[0],
          false,
          base_resettable,
          market.selection,
        ),
        stub,
        market.mtm_helper(
          -9.0e-4,
          tenors[2],
          false,
          base_resettable,
          market.selection,
        ),
      ])
      let default = @coupons_swaps.StubIndexSelection::default_selection()
      let plain : &@yield.YieldTermStructure = xccy_bootstrap(
        market.today,
        [
          market.mtm_helper(-5.0e-4, tenors[0], false, base_resettable, default),
          market.mtm_helper(-7.0e-4, tenors[1], false, base_resettable, default),
          market.mtm_helper(-9.0e-4, tenors[2], false, base_resettable, default),
        ],
        market.dc,
      )
      let date = @bootstrap.BootstrapHelper::maturity_date(stub)
      assert_true(
        (interpolated.discount(date) - plain.discount(date)).abs() > 1.0e-6,
      )
    }
  })
}

///|
test "crosscurrencyratehelpers.cpp::testBasisSwapsWithQuoteLegStubIndex" {
  @testkit.with_saved_settings(() => {
    let market = XccyStubMarket::new()
    let tenors = xccy_stub_tenors()
    for base_resettable in [false, true] {
      let stub = market.mtm_helper(
        -7.0e-4,
        tenors[1],
        true,
        base_resettable,
        market.selection,
      )
      ignore(market.check_coupon(@swapbase.Swap::legs(stub.swap())[1]))
      ignore(
        market.bootstrap_and_check([
          market.mtm_helper(
            -5.0e-4,
            tenors[0],
            true,
            base_resettable,
            market.selection,
          ),
          stub,
          market.mtm_helper(
            -9.0e-4,
            tenors[2],
            true,
            base_resettable,
            market.selection,
          ),
        ]),
      )
    }
    let stub = market.constant_helper(
      -7.0e-4,
      tenors[1],
      true,
      market.selection,
    )
    ignore(market.check_coupon(@swapbase.Swap::legs(stub.swap())[1]))
    ignore(
      market.bootstrap_and_check([
        market.constant_helper(-5.0e-4, tenors[0], true, market.selection),
        stub,
        market.constant_helper(-9.0e-4, tenors[2], true, market.selection),
      ]),
    )
  })
}

///|
test "crosscurrencyratehelpers.cpp::testFixedVsFloatingSwapsWithFloatLegStubIndex" {
  @testkit.with_saved_settings(() => {
    let market = XccyStubMarket::new()
    let tenors = xccy_stub_tenors()
    let make_helper = (rate, tenor) => {
      @xccy_helpers.ConstNotionalCrossCurrencySwapRateHelper::new(
        @quotes.make_quote_handle(rate),
        tenor,
        2,
        market.calendar,
        @time.ModifiedFollowing,
        false,
        @time.Quarterly,
        market.dc,
        Some(market.long_index),
        market.collateral,
        true,
        use_indexed_coupons=Some(true),
        float_stub_index_selection=market.selection,
      )
    }
    let stub = make_helper(0.032, tenors[1])
    ignore(market.check_coupon(@swapbase.Swap::legs(stub.swap())[1]))
    ignore(
      market.bootstrap_and_check([
        make_helper(0.030, tenors[0]),
        stub,
        make_helper(0.034, tenors[2]),
      ]),
    )
  })
}

///|
test "crosscurrencyratehelpers.cpp::testMtMHelperMatchesStandaloneWithAsymmetricFxHolidays" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2024, 7, 3)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let us_calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(market=@calendars.Settlement),
      ),
    )
    let fx_calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.JointCalendar::new([calendar, us_calendar]),
      ),
    )
    let settlement_days = 3
    let fixing_days = 2
    let payment_lag = 2
    let start = calendar.advance(today, settlement_days, @time.Days)
    let fixing = fx_calendar.advance(start, -fixing_days, @time.Days)
    assert_true(start == @time.Date::new(2024, 7, 8))
    assert_true(fixing == today)
    assert_true(
      calendar.advance(start, -fixing_days, @time.Days) ==
      @time.Date::new(2024, 7, 4),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let eur_forecast = heston_reference_curve(today, 0.015, dc)
    let usd_curve = heston_reference_curve(today, 0.030, dc)
    let tenor = @time.Period::new(3, @time.Months)
    let eur_index = @ibor.Euribor::new(tenor, forwarding=eur_forecast).as_ibor_index()
    let usd_index = @ibor.USDLibor::new(tenor, forwarding=usd_curve).as_ibor_index()
    let eur = @currencies.eur_currency()
    let usd = @currencies.usd_currency()
    let manager = @money.ExchangeRateManager::instance()
    manager.add(
      @money.ExchangeRate::new(eur, usd, 1.25),
      start_date=fixing,
      end_date=fixing,
    )
    defer manager.clear()
    let basis = 10.0e-4
    let helper = @xccy_helpers.MtMCrossCurrencyBasisSwapRateHelper::new(
      @quotes.make_quote_handle(basis),
      @time.Period::new(1, @time.Years),
      settlement_days,
      calendar,
      @time.Following,
      false,
      eur_index,
      usd_index,
      usd_curve,
      false,
      false,
      false,
      payment_frequency=@time.Quarterly,
      payment_lag~,
      quote_currency_payment_frequency=@time.Semiannual,
      fx_reset_fixing_days=fixing_days,
      fx_reset_fixing_calendar=fx_calendar,
    )
    let eur_discount : &@yield.YieldTermStructure = xccy_bootstrap(
      today,
      [helper],
      dc,
    )
    ignore(
      @yield.YieldTermStructure::discount(
        eur_discount,
        @bootstrap.BootstrapHelper::maturity_date(helper),
      ),
    )
    let eur_handle = @observe.Handle::new(@observe.Observable::node)
    eur_handle.link_to(Some(eur_discount))
    let helper_swap = helper.swap()
    let make_swap = (days, reset_calendar) => {
      let swap = @fx.MtMCrossCurrencyBasisSwap::new(
        @fx.PayFxBaseCurrency,
        1.0,
        eur,
        helper_swap.fxBaseSchedule(),
        eur_index,
        0.0,
        1.0,
        1.0,
        usd,
        helper_swap.fxQuoteSchedule(),
        usd_index,
        0.0,
        1.0,
        false,
        fx_reset_fixing_days=days,
        fx_reset_fixing_calendar=reset_calendar,
        fx_base_payment_lag=payment_lag,
        fx_quote_payment_lag=payment_lag,
        fx_base_payment_convention=@time.Following,
        fx_quote_payment_convention=@time.Following,
      )
      @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
        swap,
        @fx.DiscountingMtMCrossCurrencyBasisSwapEngine::new(
          usd,
          usd_curve,
          eur,
          eur_handle,
          @quotes.make_quote_handle(1.0),
          include_settlement_date_flows=true,
        ),
      )
      swap
    }
    let standalone = make_swap(fixing_days, fx_calendar)
    let helper_leg = helper_swap.resettingLeg()
    let standalone_leg = standalone.resettingLeg()
    assert_eq(helper_leg.length(), standalone_leg.length())
    let mut first = None
    for i in 0..<helper_leg.length() {
      assert_true(
        @observe.Event::date(helper_leg[i]) ==
        @observe.Event::date(standalone_leg[i]),
      )
      match
        (
          @fx.as_fx_reset_coupon(helper_leg[i]),
          @fx.as_fx_reset_coupon(standalone_leg[i]),
        ) {
        (Some(actual), Some(expected)) => {
          if first is None {
            first = Some(actual)
          }
          assert_true(actual.fxResetDate() == expected.fxResetDate())
          assert_true(actual.fxResetValueDate() == expected.fxResetValueDate())
        }
        (None, None) => ()
        _ => fail("resetting legs have different coupon types at row \{i}")
      }
    }
    guard first is Some(first_coupon) else {
      fail("missing helper FX reset coupon")
    }
    assert_true(first_coupon.fxResetDate() == fixing)
    assert_true(first_coupon.fxResetValueDate() == start)
    @testkit.assert_golden(
      @valuation.Instrument::npv(helper_swap),
      @valuation.Instrument::npv(standalone),
      atol=1.0e-12,
      rtol=0.0,
    )
    let spread = standalone.fairFxQuoteSpread()
    @testkit.assert_golden(
      helper_swap.fairFxQuoteSpread(),
      spread,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      helper_swap.fairFxQuoteSpread(),
      basis,
      atol=1.0e-10,
      rtol=0.0,
    )
    let zero_lag = make_swap(0, @time.Calendar::new())
    let mut first_zero_lag = None
    for flow in zero_lag.resettingLeg() {
      if @fx.as_fx_reset_coupon(flow) is Some(coupon) {
        first_zero_lag = Some(coupon)
        break
      }
    }
    guard first_zero_lag is Some(coupon) else {
      fail("missing zero-lag FX reset coupon")
    }
    assert_true(coupon.fxResetDate() == start)
    assert_true((zero_lag.fairFxQuoteSpread() - spread).abs() > 1.0e-8)
  })
}
