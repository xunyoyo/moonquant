// Ported from QuantLib v1.44 ql/termstructures/yield/ratehelpers.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
test "ratehelpers restores FlatForward from TermStructure" {
  let reference_date = @time.Date::new(2025, 1, 2)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @yield.FlatForward::with_rate(reference_date, 0.03, day_counter)
  let structure : &@curvebase.TermStructure = curve
  guard @yield.as_yield_term_structure(structure) is Some(recovered) else {
    fail("FlatForward was not recovered")
  }
  assert_true(
    (@yield.YieldTermStructure::discount(
      recovered,
      reference_date.add_days(365),
    ) -
    @math.exp(-0.03)).abs() <
    1.0e-12,
  )
}

///|
test "ratehelpers validates custom FRA pillar, visitors, and inspectors" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2024, 6, 10)))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let counter = @daycounters.Actual360::new().to_day_counter()
    let index = @ibor.USDLibor::new(@time.Period::new(3, @time.Months)).as_ibor_index()
    let start = @time.Date::new(2025, 1, 2)
    let end = @time.Date::new(2025, 4, 2)
    let invalid = Ok(
      @helpers.FraRateHelper::with_dates(
        @quotes.Value(0.02),
        start,
        end,
        index,
        pillar=@termstructures.CustomDate,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(invalid is Err(@base.QlError::Requirement(_)))
    let fra = @helpers.FraRateHelper::with_dates(
      @quotes.Value(0.02),
      start,
      end,
      index,
      pillar=@termstructures.MaturityDate,
    )
    let curve = @yield.FlatForward::with_rate(start, 0.03, counter)
    fra.setTermStructure(Some(curve))
    assert_true(fra.impliedQuote() > 0.02)
    let visitor_value = Ref(false)
    fra.accept(@observe.Visitor::new(_ => visitor_value.val = true))
    assert_true(visitor_value.val)
    let custom_calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let fx = @helpers.FxSwapRateHelper::new(
      @quotes.make_quote_handle(0.001),
      @quotes.make_quote_handle(1.10),
      @time.Period::new(1, @time.Months),
      2,
      custom_calendar,
      @time.ModifiedFollowing,
      false,
      true,
      @observe.Handle::new(@observe.Observable::node),
    )
    assert_eq(fx.tenor(), @time.Period::new(1, @time.Months))
    assert_eq(fx.fixingDays(), 2)
    assert_true(fx.isFxBaseCurrencyCollateralCurrency())
    assert_true(fx.calendar().equal(custom_calendar))
    assert_true(fx.adjustmentCalendar().equal(custom_calendar))
    let _ = @helpers.FxSwapRateHelper::with_dates(
      @quotes.make_quote_handle(0.0),
      @quotes.make_quote_handle(1.0),
      start,
      end,
      false,
      @observe.Handle::new(@observe.Observable::node),
    )
    let swap = @helpers.SwapRateHelper::with_index(
      @quotes.Value(0.03),
      @time.Period::new(2, @time.Years),
      calendar,
      @time.Annual,
      @time.Unadjusted,
      @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter(),
      index,
    )
    assert_true(swap.forwardStart() == @time.Period::new(0, @time.Days))
    assert_true(@helpers.SwapRateHelper::spread(swap) == 0.0)
  })
}

///|
test "ratehelpers futures constructors, convexity updates, and curve relinking" {
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2024, 6, 19)
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2024, 6, 10)))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let adjustment = @quotes.SimpleQuote::new(Some(0.001))
    let helper = @helpers.FuturesRateHelper::new(
      @quotes.Value(96.0),
      start,
      3,
      calendar,
      @time.Unadjusted,
      false,
      dc,
      convexity_adjustment=@quotes.ExistingHandle(
        @quotes.quote_handle(adjustment),
      ),
    )
    let end = @termstructures.BootstrapHelper::maturity_date(helper)
    let t = dc.year_fraction(
      start,
      end,
      reference_period_start=start,
      reference_period_end=end,
    )
    let missing = Ok(helper.impliedQuote()) catch { error => Err(error) }
    assert_true(missing is Err(@base.QlError::Requirement(_)))
    let curve = @yield.FlatForward::with_rate(start, 0.04, dc)
    helper.set_curve(curve)
    let forward = (@math.exp(0.04 * t) - 1.0) / t
    @testkit.assert_golden(
      helper.impliedQuote(),
      100.0 * (1.0 - forward - 0.001),
      atol=1.0e-12,
      rtol=0.0,
    )
    adjustment.set_value(0.002)
    @testkit.assert_golden(
      helper.convexityAdjustment(),
      0.002,
      atol=0.0,
      rtol=0.0,
    )
    @testkit.assert_golden(
      helper.impliedQuote(),
      100.0 * (1.0 - forward - 0.002),
      atol=1.0e-12,
      rtol=0.0,
    )
    helper.set_curve(@yield.FlatForward::with_rate(start, 0.05, dc))
    @testkit.assert_golden(
      helper.impliedQuote(),
      100.0 * (1.0 - (@math.exp(0.05 * t) - 1.0) / t - 0.002),
      atol=1.0e-12,
      rtol=0.0,
    )
    let automatic = @helpers.FuturesRateHelper::with_dates(
      @quotes.Value(96.0),
      start,
      @base.null(),
      dc,
    )
    assert_eq(
      @termstructures.BootstrapHelper::maturity_date(automatic),
      @time.Date::new(2024, 9, 18),
    )
    let index = @ibor.USDLibor::new(@time.Period::new(3, @time.Months)).as_ibor_index()
    let indexed = @helpers.FuturesRateHelper::with_index(
      @quotes.Value(96.0),
      start,
      index,
    )
    assert_eq(
      @termstructures.BootstrapHelper::maturity_date(indexed),
      @time.Date::new(2024, 9, 19),
    )
    let asx = @helpers.FuturesRateHelper::with_dates(
      @quotes.Value(96.0),
      @time.Date::new(2024, 6, 14),
      @base.null(),
      dc,
      futures_type=@instruments.ASX,
    )
    assert_eq(
      @termstructures.BootstrapHelper::maturity_date(asx),
      @time.Date::new(2024, 9, 13),
    )
    let custom = @helpers.FuturesRateHelper::with_dates(
      @quotes.Value(96.0),
      start,
      start.sub_days(1),
      dc,
      futures_type=@instruments.Custom,
    )
    assert_eq(
      @termstructures.BootstrapHelper::maturity_date(custom),
      start.sub_days(1),
    )
    let invalid = Ok(
      @helpers.FuturesRateHelper::with_dates(
        @quotes.Value(96.0),
        start,
        start,
        dc,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(invalid is Err(@base.QlError::Requirement(_)))
  })
}

///|
test "ratehelpers deposit fixed dates and relative dates, FRA indexed maturity and pillars" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 6, 10)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let index = @ibor.USDLibor::new(@time.Period::new(3, @time.Months)).as_ibor_index()
    let fixed = @helpers.DepositRateHelper::with_fixing_date(
      @quotes.Value(0.03),
      today,
      index,
    )
    let relative = @helpers.DepositRateHelper::with_index(
      @quotes.Value(0.03),
      index,
    )
    let first = @termstructures.BootstrapHelper::earliest_date(fixed)
    assert_eq(@termstructures.BootstrapHelper::earliest_date(relative), first)
    let curve = @yield.FlatForward::with_rate(today, 0.03, dc)
    fixed.setTermStructure(Some(curve))
    relative.setTermStructure(Some(curve))
    @testkit.assert_golden(
      fixed.impliedQuote(),
      relative.impliedQuote(),
      atol=0.0,
      rtol=0.0,
    )
    @observe.Settings::set(evaluation_date=Some(today.add_days(1)))
    assert_eq(@termstructures.BootstrapHelper::earliest_date(fixed), first)
    assert_true(
      @termstructures.BootstrapHelper::earliest_date(relative) > first,
    )
    let start = @time.Date::new(2025, 1, 2)
    let end = @time.Date::new(2025, 5, 2)
    let indexed = @helpers.FraRateHelper::with_dates(
      @quotes.Value(0.03),
      start,
      end,
      index,
    )
    let spanning = @helpers.FraRateHelper::with_dates(
      @quotes.Value(0.03),
      start,
      end,
      index,
      use_indexed_coupon=false,
      pillar=@termstructures.CustomDate,
      custom_pillar_date=end,
    )
    assert_eq(
      @termstructures.BootstrapHelper::latest_relevant_date(indexed),
      index.maturity_date(start),
    )
    assert_eq(
      @termstructures.BootstrapHelper::latest_relevant_date(spanning),
      end,
    )
    indexed.setTermStructure(Some(curve))
    spanning.setTermStructure(Some(curve))
    let t = dc.year_fraction(start, end)
    @testkit.assert_golden(
      spanning.impliedQuote(),
      (@math.exp(0.03 * t) - 1.0) / t,
      atol=1.0e-12,
      rtol=0.0,
    )
    assert_true(indexed.impliedQuote() != spanning.impliedQuote())
    let imm = @helpers.FraRateHelper::with_imm_offsets(
      @quotes.Value(0.03),
      1,
      2,
      index,
    )
    assert_eq(
      @termstructures.BootstrapHelper::earliest_date(imm),
      @time.Date::new(2024, 6, 19),
    )
    assert_eq(
      @termstructures.BootstrapHelper::maturity_date(imm),
      @time.Date::new(2024, 9, 18),
    )
    let synthetic = @helpers.FraRateHelper::new_months(
      @quotes.Value(0.03),
      3,
      6,
      2,
      @curvebase.Index::fixing_calendar(index),
      @time.ModifiedFollowing,
      false,
      dc,
    )
    synthetic.setTermStructure(Some(curve))
    assert_true(synthetic.impliedQuote() > 0.03)
  })
}

///|
test "ratehelpers FX collateral branches, quote updates, and curve relinking" {
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2024, 6, 10)
    let end = @time.Date::new(2024, 9, 10)
    @observe.Settings::set(evaluation_date=Some(start))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let collateral = test_yield_handle(
      @yield.FlatForward::with_rate(start, 0.02, dc),
    )
    let spot = @quotes.SimpleQuote::new(Some(1.1))
    let t = dc.year_fraction(start, end)
    for is_base in [true, false] {
      let helper = @helpers.FxSwapRateHelper::with_dates(
        @quotes.make_quote_handle(0.0),
        @quotes.quote_handle(spot),
        start,
        end,
        is_base,
        collateral,
      )
      helper.setTermStructure(
        Some(@yield.FlatForward::with_rate(start, 0.05, dc)),
      )
      let sign = if is_base { 1.0 } else { -1.0 }
      @testkit.assert_golden(
        helper.impliedQuote(),
        (@math.exp(sign * 0.03 * t) - 1.0) * @quotes.Quote::value(spot),
        atol=1.0e-12,
        rtol=0.0,
      )
      spot.set_value(1.2)
      @testkit.assert_golden(
        helper.impliedQuote(),
        (@math.exp(sign * 0.03 * t) - 1.0) * 1.2,
        atol=1.0e-12,
        rtol=0.0,
      )
      helper.setTermStructure(
        Some(@yield.FlatForward::with_rate(start, 0.04, dc)),
      )
      @testkit.assert_golden(
        helper.impliedQuote(),
        (@math.exp(sign * 0.02 * t) - 1.0) * 1.2,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}

///|
test "ratehelpers swap inspectors before curve binding and exogenous discounting" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 6, 10)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let index = @ibor.Euribor6M::new().as_ibor_index()
    let discount = test_yield_handle(
      @yield.FlatForward::with_rate(today, 0.02, dc),
    )
    let spread = @quotes.SimpleQuote::new(Some(0.001))
    let helper = @helpers.SwapRateHelper::with_index(
      @quotes.Value(0.03),
      @time.Period::new(5, @time.Years),
      calendar,
      @time.Annual,
      @time.Unadjusted,
      dc,
      index,
      spread=@quotes.quote_handle(spread),
      discounting_curve=discount,
    )
    let _ = helper.swap()
    helper.setTermStructure(
      Some(@yield.FlatForward::with_rate(today, 0.03, dc)),
    )
    let before = helper.impliedQuote()
    assert_true(before > 0.03)
    spread.set_value(0.002)
    assert_true(helper.impliedQuote() > before)
    helper.setTermStructure(
      Some(@yield.FlatForward::with_rate(today, 0.04, dc)),
    )
    assert_true(helper.impliedQuote() > before)
    @testkit.assert_golden(
      discount.get().zero_rate(1.0, @curvebase.Continuous).rate(),
      0.02,
      atol=1.0e-12,
      rtol=0.0,
    )
    let prior = @termstructures.BootstrapHelper::earliest_date(helper)
    @observe.Settings::set(evaluation_date=Some(today.add_days(1)))
    let _ = helper.swap()
    assert_true(@termstructures.BootstrapHelper::earliest_date(helper) > prior)
  })
}

///|
test "ratehelpers BMA swap inspectors and binding retain live Ibor discount handle" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 6, 10)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let forwarding = test_yield_handle(
      @yield.FlatForward::with_rate(today, 0.04, dc),
    )
    let index = @ibor.USDLibor::new(
      @time.Period::new(3, @time.Months),
      forwarding~,
    ).as_ibor_index()
    let helper = @helpers.BMASwapRateHelper::new(
      @quotes.make_quote_handle(0.75),
      @time.Period::new(2, @time.Years),
      // Thursday settlement keeps the first Wednesday fixing in the future.
      3,
      calendar,
      @time.Period::new(3, @time.Months),
      @time.ModifiedFollowing,
      dc,
      @indexes.BMAIndex::new(),
      index,
    )
    let _ = helper.swap()
    helper.setTermStructure(
      Some(@yield.FlatForward::with_rate(today, 0.03, dc)),
    )
    let before = helper.impliedQuote()
    assert_true(before > 0.0)
    forwarding.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, dc)))
    assert_true(helper.impliedQuote() < before)
    helper.setTermStructure(
      Some(@yield.FlatForward::with_rate(today, 0.04, dc)),
    )
    assert_true(helper.impliedQuote() > 0.0)
  }) catch {
    @base.QlError::_ as error => fail(error.message())
    error => fail(error.to_string())
  }
}
