// Ported from QuantLib v1.44 test-suite/inflationcpiswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Chris Kenyon

///|
fn cpi_swap_nominal(
  dc : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let quotes = [
    (26, 11, 2009, 0.475),
    (2, 12, 2009, 0.47498),
    (29, 12, 2009, 0.49988),
    (25, 2, 2010, 0.59955),
    (18, 3, 2010, 0.65361),
    (25, 5, 2010, 0.82830),
    (16, 9, 2010, 0.78960),
    (16, 12, 2010, 0.93762),
    (17, 3, 2011, 1.12037),
    (16, 6, 2011, 1.31308),
    (22, 9, 2011, 1.52011),
    (25, 11, 2011, 1.78399),
    (26, 11, 2012, 2.41170),
    (25, 11, 2013, 2.83935),
    (25, 11, 2014, 3.12888),
    (25, 11, 2015, 3.34298),
    (25, 11, 2016, 3.50632),
    (27, 11, 2017, 3.63666),
    (26, 11, 2018, 3.74723),
    (25, 11, 2019, 3.83988),
    (25, 11, 2021, 4.00508),
    (25, 11, 2024, 4.16042),
    (26, 11, 2029, 4.15577),
    (27, 11, 2034, 4.04933),
    (25, 11, 2039, 3.95217),
    (25, 11, 2049, 3.80932),
    (25, 11, 2059, 3.80849),
    (25, 11, 2069, 3.72677),
    (27, 11, 2079, 3.63082),
  ]
  let dates = []
  let rates = []
  for (day, month, year, rate) in quotes {
    dates.push(date(day, month, year))
    rates.push(rate / 100.0)
  }
  let curve = @yield.InterpolatedZeroCurve::new(dates, rates, dc)
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  handle.link_to(Some(curve))
  handle
}

///|
fn zero_coupon_cpi_swap(
  nominal : Double,
  fixed_rate : Double,
  today : @time.Date,
  maturity : @time.Date,
  calendar : @time.Calendar,
  index : @inflation.ZeroInflationIndex,
  inflation_nominal? : Double,
) -> @swaps.CPISwap raise @base.QlError {
  let one_date = @schedules.Schedule::from_dates(
    [maturity],
    calendar~,
    convention=@time.ModifiedFollowing,
  )
  let lag = months(2)
  let base_cpi = @inflation.CPI::lagged_fixing(
    index,
    today,
    lag,
    @inflation.Flat,
  )
  let dc = @time.DayCounter::new()
  // The one-date schedule bypasses the floating coupon builder. MoonBit's
  // CPISwap signature takes a concrete index even for this schedule.
  let unused_index = @ibor.GBPLibor::new(months(6)).as_ibor_index()
  @swaps.CPISwap::new(
    @swapbase.Payer,
    nominal,
    true,
    0.0,
    dc,
    one_date,
    @time.ModifiedFollowing,
    0,
    unused_index,
    fixed_rate,
    base_cpi,
    dc,
    one_date,
    @time.ModifiedFollowing,
    lag,
    index,
    observation_interpolation=@inflation.Flat,
    inflation_nominal?,
  )
}

///|
fn check_cpi_swap_fair_results(nominal : Double, expired : Bool) -> Unit raise {
  with_inflation_test_settings(() => {
    let (today, calendar, dc, index) = cpi_uk_market()
    let maturity = date(25, 11, 2059)
    let swap = zero_coupon_cpi_swap(
      nominal, 0.1, today, maturity, calendar, index,
    )
    @swapbase.set_swap_pricing_engine(
      swap,
      @swapbase.DiscountingSwapEngine::new(discount_curve=cpi_swap_nominal(dc)),
    )
    if expired {
      @observe.Settings::set(
        evaluation_date=Some(maturity.add_period(years(1))),
      )
    }
    assert_eq(@valuation.Instrument::is_expired(swap), expired)
    if !expired {
      assert_eq(@swapbase.Swap::leg_bps(swap, 0), 0.0)
      assert_eq(@swapbase.Swap::leg_bps(swap, 1), 0.0)
    }
    assert_inflation_error(() => swap.fairRate(), "result not available")
    assert_inflation_error(() => swap.fairSpread(), "result not available")
  })
}

///|
test "inflationcpiswap.cpp::testZeroBpsFairRateAndSpread" {
  check_cpi_swap_fair_results(0.0, false)
}

///|
test "inflationcpiswap.cpp::testExpiredSwapFairRateAndSpread" {
  check_cpi_swap_fair_results(1000000.0, true)
}

///|
test "inflationcpiswap.cpp::zciisconsistency" {
  with_inflation_test_settings(() => {
    let (today, calendar, dc, index) = cpi_uk_market()
    let maturity = date(25, 11, 2059)
    let quote = 0.03714
    let zero = @swaps.ZeroCouponInflationSwap::new(
      @swapbase.Payer,
      1000000.0,
      today,
      maturity,
      calendar,
      @time.ModifiedFollowing,
      dc,
      quote,
      index,
      months(2),
      @inflation.Flat,
    )
    let engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve=cpi_swap_nominal(dc),
    )
    @swapbase.set_swap_pricing_engine(zero, engine)
    assert_true(@valuation.Instrument::npv(zero).abs() < 1.0e-3)
    let swap = zero_coupon_cpi_swap(
      1000000.0 * @core_math.pow(1.0 + quote, 50.0),
      0.0,
      today,
      maturity,
      calendar,
      index,
      inflation_nominal=1000000.0,
    )
    @swapbase.set_swap_pricing_engine(swap, engine)
    assert_true(@valuation.Instrument::npv(swap).abs() < 1.0e-3)
    for i in 0..<2 {
      assert_true(
        (@swapbase.Swap::leg_npv(swap, i) - @swapbase.Swap::leg_npv(zero, i)).abs() <
        1.0e-3,
      )
    }
  })
}

///|
fn cpi_consistency_swap(
  today : @time.Date,
  calendar : @time.Calendar,
  index : @inflation.ZeroInflationIndex,
  nominal_curve : @observe.Handle[&@yield.YieldTermStructure],
  subtract_nominal : Bool,
) -> @swaps.CPISwap raise @base.QlError {
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let float_schedule = cpi_fixed_schedule(calendar, @time.ModifiedFollowing)
  let fixed_schedule = cpi_fixed_schedule(calendar, @time.Unadjusted)
  let libor = @ibor.GBPLibor::new(months(6), forwarding=nominal_curve).as_ibor_index()
  let swap = @swaps.CPISwap::new(
    @swapbase.Payer,
    1000000.0,
    subtract_nominal,
    0.0,
    dc,
    float_schedule,
    @time.ModifiedFollowing,
    0,
    libor,
    0.1,
    206.1,
    dc,
    fixed_schedule,
    @time.ModifiedFollowing,
    months(3),
    index,
    observation_interpolation=@inflation.Flat,
  )
  let float_fixings = [
    0.06255, 0.05975, 0.0637, 0.018425, 0.0073438, -1.0, -1.0,
  ]
  let cpi_fixings = [211.4, 217.2, 211.4, 213.4, -2.0, -2.0]
  let leg = swap.cpiLeg()
  for i in 0..<float_schedule.size() {
    let d = float_schedule.at(i)
    if d < today {
      @curvebase.Index::add_fixing(
        libor,
        d,
        float_fixings[i],
        force_overwrite=true,
      )
    }
    if @inflation_cashflows.as_inflation_coupon(leg[i]) is Some(coupon) &&
      @inflation_cashflows.as_cpi_coupon(coupon) is Some(cpi) {
      let fixing_date = coupon.fixingDate()
      if fixing_date < today.sub_period(months(1)) {
        @inflation.InflationIndex::add_fixing(
          index,
          fixing_date,
          cpi_fixings[i],
          force_overwrite=true,
        )
      }
    }
  }
  @swapbase.set_swap_pricing_engine(
    swap,
    @swapbase.DiscountingSwapEngine::new(discount_curve=nominal_curve),
  )
  swap
}

///|
test "inflationcpiswap.cpp::consistency" {
  with_inflation_test_settings(() => {
    let (today, calendar, dc, index) = cpi_uk_market()
    let nominal_curve = cpi_swap_nominal(dc)
    let swap = cpi_consistency_swap(today, calendar, index, nominal_curve, true)
    let mut expected = 0.0
    for cf in swap.cpiLeg() {
      let payment = @observe.Event::date(cf)
      if payment > today {
        expected += cf.amount() * nominal_curve.get().discount(payment)
      }
      if @inflation_cashflows.as_inflation_coupon(cf) is Some(coupon) &&
        @inflation_cashflows.as_cpi_coupon(coupon) is Some(cpi) {
        assert_true(
          (coupon.rate() - 0.1 * (cpi.indexFixing() / 206.1)).abs() < 1.0e-8,
        )
      }
    }
    assert_true((expected - @swapbase.Swap::leg_npv(swap, 0)).abs() < 1.0e-5)
    let limit = if @coupons_swaps.usingAtParCoupons() { 1.0e-5 } else { 3.0e-5 }
    assert_true(
      (1.0 - @valuation.Instrument::npv(swap) / 4191797.54).abs() < limit,
    )
  })
}

///|
test "inflationcpiswap.cpp::cpibondconsistency" {
  with_inflation_test_settings(() => {
    let (today, calendar, dc, index) = cpi_uk_market()
    let nominal_curve = cpi_swap_nominal(dc)
    let swap = cpi_consistency_swap(
      today, calendar, index, nominal_curve, false,
    )
    let bond : &@bonds.Bond = @bonds.CPIBond::new(
      1,
      1000000.0,
      206.1,
      months(3),
      index,
      @inflation.Flat,
      cpi_fixed_schedule(calendar, @time.Unadjusted),
      [0.1],
      @daycounters.Actual365Fixed::new().to_day_counter(),
      payment_convention=@time.ModifiedFollowing,
    )
    @bonds.set_bond_pricing_engine(
      bond,
      @bonds.DiscountingBondEngine::new(discount_curve=nominal_curve),
    )
    assert_true(
      (@valuation.Instrument::npv(bond) - @swapbase.Swap::leg_npv(swap, 0)).abs() <
      1.0e-5,
    )
  })
}
