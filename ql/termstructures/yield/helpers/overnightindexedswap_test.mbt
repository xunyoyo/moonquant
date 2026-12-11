// Ported from QuantLib v1.44 test-suite/overnightindexedswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Roland Lichters
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2026 Sergio Araujo
// Copyright (C) 2026 Kyrylo Protsenko

///|
test "overnightindexedswap.cpp::testMakeOISDefaultSettlementDays" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 5, 12)
    @observe.Settings::set(evaluation_date=Some(today))
    let indices : Array[(String, @indexes.OvernightIndex)] = [
      ("SONIA", @ibor.Sonia::new().as_overnight_index()),
      ("CORRA", @ibor.Corra::new().as_overnight_index()),
      ("EONIA", @ibor.Eonia::new().as_overnight_index()),
      ("ESTR", @ibor.Estr::new().as_overnight_index()),
      ("FedFunds", @ibor.FedFunds::new().as_overnight_index()),
      ("SOFR", @ibor.Sofr::new().as_overnight_index()),
      ("AONIA", @ibor.Aonia::new().as_overnight_index()),
      ("TONAR", @ibor.Tonar::new().as_overnight_index()),
      ("SARON", @ibor.Saron::new().as_overnight_index()),
      ("NZOCR", @ibor.Nzocr::new().as_overnight_index()),
      ("DESTR", @ibor.Destr::new().as_overnight_index()),
      ("SWESTR", @ibor.Swestr::new().as_overnight_index()),
      ("KOFR", @ibor.Kofr::new().as_overnight_index()),
    ]
    for (name, index) in indices {
      let swap = @coupons_swaps.MakeOIS::new(
        @time.Period::new(6, @time.Months),
        index,
        fixed_rate=0.01,
      ).build()
      let settlement_days = match name {
        "SONIA" => 0
        "CORRA" => 1
        _ => 2
      }
      let expected = today.add_days(settlement_days)
      assert_true(
        @swapbase.Swap::start_date(swap) == expected,
        msg="default settlement days mismatch for " + name,
      )
    }

    for (name, index) in indices {
      let settlement_days = if name == "CORRA" { 2 } else { 1 }
      let swap = @coupons_swaps.MakeOIS::new(
          @time.Period::new(6, @time.Months),
          index,
          fixed_rate=0.01,
        )
        .with_settlement_days(settlement_days)
        .build()
      assert_true(
        @swapbase.Swap::start_date(swap) == today.add_days(settlement_days),
      )
    }

    let weekend = @time.Date::new(2025, 5, 10)
    @observe.Settings::set(evaluation_date=Some(weekend))
    let sonia = @coupons_swaps.MakeOIS::new(
      @time.Period::new(6, @time.Months),
      indices[0].1,
      fixed_rate=0.01,
    ).build()
    assert_true(
      @swapbase.Swap::start_date(sonia) == @time.Date::new(2025, 5, 12),
    )
    let corra = @coupons_swaps.MakeOIS::new(
      @time.Period::new(6, @time.Months),
      indices[1].1,
      fixed_rate=0.01,
    ).build()
    assert_true(
      @swapbase.Swap::start_date(corra) == @time.Date::new(2025, 5, 12),
    )
    let eonia = @coupons_swaps.MakeOIS::new(
      @time.Period::new(6, @time.Months),
      indices[2].1,
      fixed_rate=0.01,
    ).build()
    assert_true(
      @swapbase.Swap::start_date(eonia) == @time.Date::new(2025, 5, 13),
    )
  })
}

///|
priv struct OisMarketDatum {
  settlement_days : Int32
  length : Int32
  unit : @time.TimeUnit
  rate : Double
}

///|
fn ois_datum(
  settlement_days : Int32,
  length : Int32,
  unit : @time.TimeUnit,
  rate : Double,
) -> OisMarketDatum {
  { settlement_days, length, unit, rate, }
}

///|
let ois_deposit_data : Array[OisMarketDatum] = [
  ois_datum(0, 1, Days, 1.10),
  ois_datum(1, 1, Days, 1.10),
  ois_datum(2, 1, Weeks, 1.40),
  ois_datum(2, 2, Weeks, 1.50),
  ois_datum(2, 1, Months, 1.70),
  ois_datum(2, 2, Months, 1.90),
  ois_datum(2, 3, Months, 2.05),
  ois_datum(2, 4, Months, 2.08),
  ois_datum(2, 5, Months, 2.11),
  ois_datum(2, 6, Months, 2.13),
]

///|
let estr_swap_data : Array[OisMarketDatum] = [
  ois_datum(2, 1, Weeks, 1.245),
  ois_datum(2, 2, Weeks, 1.269),
  ois_datum(2, 3, Weeks, 1.277),
  ois_datum(2, 1, Months, 1.281),
  ois_datum(2, 2, Months, 1.18),
  ois_datum(2, 3, Months, 1.143),
  ois_datum(2, 4, Months, 1.125),
  ois_datum(2, 5, Months, 1.116),
  ois_datum(2, 6, Months, 1.111),
  ois_datum(2, 7, Months, 1.109),
  ois_datum(2, 8, Months, 1.111),
  ois_datum(2, 9, Months, 1.117),
  ois_datum(2, 10, Months, 1.129),
  ois_datum(2, 11, Months, 1.141),
  ois_datum(2, 12, Months, 1.153),
  ois_datum(2, 15, Months, 1.218),
  ois_datum(2, 18, Months, 1.308),
  ois_datum(2, 21, Months, 1.407),
  ois_datum(2, 2, Years, 1.510),
  ois_datum(2, 3, Years, 1.916),
  ois_datum(2, 4, Years, 2.254),
  ois_datum(2, 5, Years, 2.523),
  ois_datum(2, 6, Years, 2.746),
  ois_datum(2, 7, Years, 2.934),
  ois_datum(2, 8, Years, 3.092),
  ois_datum(2, 9, Years, 3.231),
  ois_datum(2, 10, Years, 3.380),
  ois_datum(2, 11, Years, 3.457),
  ois_datum(2, 12, Years, 3.544),
  ois_datum(2, 15, Years, 3.702),
  ois_datum(2, 20, Years, 3.703),
  ois_datum(2, 25, Years, 3.541),
  ois_datum(2, 30, Years, 3.369),
]

///|
priv struct OisFixture {
  today : @time.Date
  settlement : @time.Date
  calendar : @time.Calendar
  index : @indexes.OvernightIndex
  curve : @observe.Handle[&@yield.YieldTermStructure]
}

///|
fn ois_actual_360() -> @time.DayCounter {
  @daycounters.Actual360::new().to_day_counter()
}

///|
fn ois_actual_365() -> @time.DayCounter {
  @daycounters.Actual365Fixed::new().to_day_counter()
}

///|
fn ois_yield_handle() -> @observe.Handle[&@yield.YieldTermStructure] {
  @observe.Handle::new(@observe.Observable::node)
}

///|
fn OisFixture::new() -> Self raise @base.QlError {
  let curve = ois_yield_handle()
  let index = @ibor.Estr::new(forwarding=curve).as_overnight_index()
  let calendar = @curvebase.Index::fixing_calendar(index)
  let today = @time.Date::new(2009, 2, 5)
  @observe.Settings::set(evaluation_date=Some(today))
  let settlement = calendar.advance(today, 2, Days, convention=Following)
  curve.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.05, ois_actual_365())),
  )
  { today, settlement, calendar, index, curve, }
}

///|
fn OisFixture::swap_builder(
  self : Self,
  length : @time.Period,
  fixed_rate : Double,
  spread : Double,
  telescopic : Bool,
  payment_lag~ : Int32 = 0,
  averaging_method~ : @core.RateAveraging = Compound,
) -> @coupons_swaps.MakeOIS raise @base.QlError {
  @coupons_swaps.MakeOIS::new(length, self.index)
  .with_fixed_rate(fixed_rate)
  .with_effective_date(self.settlement)
  .with_overnight_leg_spread(spread)
  .with_nominal(100.0)
  .with_payment_lag(payment_lag)
  .with_discounting_term_structure(self.curve)
  .with_telescopic_value_dates(telescopic)
  .with_averaging_method(averaging_method)
}

///|
fn OisFixture::schedule(
  self : Self,
  frequency : @time.Frequency,
) -> @schedules.Schedule raise @base.QlError {
  let spot = self.calendar.advance(self.today, 2, Days)
  @schedules.MakeSchedule::new()
  .from(spot)
  .to(self.calendar.advance(spot, 2, Years))
  .with_calendar(self.calendar)
  .with_frequency(frequency)
  .build()
}

///|
fn[T] assert_ois_error(
  result : Result[T, Error],
  message : String,
) -> Unit raise {
  match result {
    Err(@base.QlError::Requirement(actual))
    | Err(@base.QlError::Failure(actual))
    | Err(@base.QlError::Postcondition(actual))
    | Err(@base.QlError::Assertion(actual)) =>
      assert_true(actual.contains(message), msg=actual)
    Err(error) => raise error
    Ok(_) => fail("Expected QuantLib error containing \{message}")
  }
}

///|
fn check_ois_bootstrap(
  telescopic : Bool,
  averaging_method : @core.RateAveraging,
  tolerance : Double,
  pricer? : &@coupons_swaps.FloatingRateCouponPricer,
) -> Unit raise {
  @observe.with_saved_settings(() => {
    let vars = OisFixture::new()
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    let estr = @ibor.Estr::new().as_overnight_index()
    if pricer is None {
      let euribor = @ibor.Euribor3M::new()
      for datum in ois_deposit_data {
        let term = @time.Period::new(datum.length, datum.unit)
        let helper = @helpers.DepositRateHelper::new(
          ExistingHandle(@quotes.make_quote_handle(0.01 * datum.rate)),
          term,
          datum.settlement_days,
          @curvebase.Index::fixing_calendar(euribor),
          euribor.business_day_convention(),
          euribor.end_of_month(),
          @indexes.InterestRateIndex::day_counter(euribor),
        )
        if term.less_equal(@time.Period::new(2, Days)) {
          helpers.push(helper)
        }
      }
    }
    let spread = @quotes.make_quote_handle(0.0)
    for datum in estr_swap_data {
      let helper = @helpers.OISRateHelper::new(
        ExistingHandle(@quotes.make_quote_handle(0.01 * datum.rate)),
        datum.settlement_days,
        @time.Period::new(datum.length, datum.unit),
        estr,
        telescopic_value_dates=telescopic,
        payment_lag=2,
        payment_convention=Following,
        payment_frequency=Annual,
        overnight_spread=ExistingHandle(spread),
        pillar=LastRelevantDate,
        averaging_method~,
        pricer~,
      )
      helpers.push(helper)
    }
    let curve = @piecewise.PiecewiseYieldCurve::new(
      vars.today,
      helpers,
      ois_actual_365(),
      traits=Discount,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    vars.curve.link_to(Some(curve))
    for datum in estr_swap_data {
      let term = @time.Period::new(datum.length, datum.unit)
      let swap = vars
        .swap_builder(term, 0.0, 0.0, false, payment_lag=2, averaging_method~)
        .build()
      if pricer is Some(pricer) {
        @coupons_swaps.setCouponPricer(swap.overnight_leg(), pricer)
      }
      @testkit.assert_golden(
        @swapbase.FixedVsFloatingSwap::fair_rate(swap),
        datum.rate / 100.0,
        atol=tolerance,
        rtol=0.0,
      )
    }
  })
}

///|
test "overnightindexedswap.cpp::testBaseBootstrap" {
  check_ois_bootstrap(false, Compound, 1.0e-8)
}

///|
test "overnightindexedswap.cpp::testBootstrapWithArithmeticAverage" {
  check_ois_bootstrap(false, Simple, 1.0e-8)
}

///|
test "overnightindexedswap.cpp::testBootstrapWithTelescopicDates" {
  check_ois_bootstrap(true, Compound, 1.0e-8)
}

///|
test "overnightindexedswap.cpp::testBootstrapWithTelescopicDatesAndArithmeticAverage" {
  // The approximation omits the convexity correction.
  check_ois_bootstrap(true, Simple, 1.0e-5)
}

///|
test "overnightindexedswap.cpp::testBootstrapWithCustomPricer" {
  let pricer = @coupons_swaps.ArithmeticAveragedOvernightIndexedCouponPricer::new(
    mean_reversion=0.02,
    volatility=0.15,
    by_approx=true,
  )
  check_ois_bootstrap(false, Simple, 1.0e-8, pricer~)
}

///|
fn check_ois_lookback_bootstrap(
  lookback_days : Int32,
  lockout_days : Int32,
  apply_observation_shift : Bool,
  telescopic : Bool,
  payment_lag : Int32,
) -> Unit raise {
  @observe.with_saved_settings(() => {
    let vars = OisFixture::new()
    let estr = @ibor.Estr::new().as_overnight_index()
    let spread = @quotes.make_quote_handle(0.0)
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    for datum in estr_swap_data {
      helpers.push(
        @helpers.OISRateHelper::new(
          ExistingHandle(@quotes.make_quote_handle(0.01 * datum.rate)),
          datum.settlement_days,
          @time.Period::new(datum.length, datum.unit),
          estr,
          telescopic_value_dates=telescopic,
          payment_lag~,
          payment_convention=Following,
          payment_frequency=Annual,
          overnight_spread=ExistingHandle(spread),
          pillar=LastRelevantDate,
          averaging_method=Compound,
          lookback_days~,
          lockout_days~,
          apply_observation_shift~,
        ),
      )
    }
    let curve = @piecewise.PiecewiseYieldCurve::new(
      vars.today,
      helpers,
      ois_actual_365(),
      traits=ForwardRate,
      interpolator=@piecewise.StandardBootstrapInterpolator::BackwardFlat,
    )
    vars.curve.link_to(Some(curve))
    for datum in estr_swap_data {
      let term = @time.Period::new(datum.length, datum.unit)
      let swap = vars
        .swap_builder(term, 0.0, 0.0, telescopic, payment_lag~)
        .with_lookback_days(lookback_days)
        .with_lockout_days(lockout_days)
        .with_observation_shift(value=apply_observation_shift)
        .build()
      @testkit.assert_golden(
        @swapbase.FixedVsFloatingSwap::fair_rate(swap),
        datum.rate / 100.0,
        atol=1.0e-8,
        rtol=0.0,
      )
    }
  })
}

///|
test "overnightindexedswap.cpp::testBootstrapWithLookbackDays" {
  check_ois_lookback_bootstrap(2, 0, false, false, 2)
  let result = Ok(check_ois_lookback_bootstrap(2, 0, false, true, 2)) catch {
    error => Err(error)
  }
  assert_ois_error(result, "Telescopic formula cannot be applied")
}

///|
test "overnightindexedswap.cpp::testBootstrapWithLookbackDaysAndShift" {
  check_ois_lookback_bootstrap(2, 0, true, false, 2)
  check_ois_lookback_bootstrap(2, 0, true, true, 2)
}

///|
test "overnightindexedswap.cpp::testBootstrapWithLockoutDays" {
  check_ois_lookback_bootstrap(2, 2, false, false, 0)
  let result = Ok(check_ois_lookback_bootstrap(2, 2, false, true, 0)) catch {
    error => Err(error)
  }
  assert_ois_error(result, "Telescopic formula cannot be applied")
}

///|
test "overnightindexedswap.cpp::testBootstrapWithLockoutDaysAndShift" {
  check_ois_lookback_bootstrap(2, 2, true, false, 0)
  check_ois_lookback_bootstrap(2, 2, true, true, 0)
}

///|
priv struct OisMonotonicLogCubic {
  interpolator : @interpolations.MonotonicLogCubic
}

///|
impl @piecewise.BootstrapInterpolator for OisMonotonicLogCubic with fn global(_) {
  @interpolations.LOG_CUBIC_GLOBAL
}

///|
impl @piecewise.BootstrapInterpolator for OisMonotonicLogCubic with fn required_points(
  _,
) {
  @interpolations.LOG_CUBIC_REQUIRED_POINTS
}

///|
impl @piecewise.BootstrapInterpolator for OisMonotonicLogCubic with fn factory(
  self,
) {
  @interpolations.InterpolationFactory::with_update_flag((times, values, update) => {
    self.interpolator.interpolate(times, values, update~)
  })
}

///|
test "overnightindexedswap.cpp::testBootstrapRegression" {
  @observe.with_saved_settings(() => {
    let data = [
      ois_datum(0, 1, Days, 0.0066),
      ois_datum(2, 1, Weeks, 0.006445),
      ois_datum(2, 2, Weeks, 0.006455),
      ois_datum(2, 3, Weeks, 0.00645),
      ois_datum(2, 1, Months, 0.00675),
      ois_datum(2, 2, Months, 0.007),
      ois_datum(2, 3, Months, 0.00724),
      ois_datum(2, 4, Months, 0.007533),
      ois_datum(2, 5, Months, 0.00785),
      ois_datum(2, 6, Months, 0.00814),
      ois_datum(2, 9, Months, 0.00889),
      ois_datum(2, 1, Years, 0.00967),
      ois_datum(2, 2, Years, 0.01221),
      ois_datum(2, 3, Years, 0.01413),
      ois_datum(2, 4, Years, 0.01555),
      ois_datum(2, 5, Years, 0.01672),
      ois_datum(2, 10, Years, 0.02005),
      ois_datum(2, 12, Years, 0.0208),
      ois_datum(2, 15, Years, 0.02152),
      ois_datum(2, 20, Years, 0.02215),
      ois_datum(2, 25, Years, 0.02233),
      ois_datum(2, 30, Years, 0.02234),
      ois_datum(2, 40, Years, 0.02233),
    ]
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2017, 2, 21)))
    let fed_funds = @ibor.FedFunds::new()
    let index = fed_funds.as_overnight_index()
    let deposit = data[0]
    let helpers : Array[&@termstructures.BootstrapHelper] = [
      @helpers.DepositRateHelper::new(
        Value(deposit.rate),
        @time.Period::new(deposit.length, deposit.unit),
        @indexes.InterestRateIndex::fixing_days(index),
        @curvebase.Index::fixing_calendar(index),
        fed_funds.business_day_convention(),
        fed_funds.end_of_month(),
        @indexes.InterestRateIndex::day_counter(index),
      ),
    ]
    for datum in data[1:] {
      helpers.push(
        @helpers.OISRateHelper::new(
          ExistingHandle(@quotes.make_quote_handle(datum.rate)),
          datum.settlement_days,
          @time.Period::new(datum.length, datum.unit),
          index,
          telescopic_value_dates=false,
          payment_lag=2,
          payment_convention=Following,
          payment_frequency=Annual,
          overnight_spread=Value(0.0),
          // This bootstrap fails with LastRelevantDate.
          pillar=MaturityDate,
        ),
      )
    }
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.UnitedStates::new(market=GovernmentBond)),
    )
    let curve = @piecewise.PiecewiseYieldCurve::new_with_settlement_days(
      0,
      calendar,
      helpers,
      ois_actual_365(),
      traits=Discount,
      interpolator=OisMonotonicLogCubic::{
        interpolator: @interpolations.MonotonicLogCubic::new(),
      },
    )
    ignore(@yield.YieldTermStructure::discount_time(curve, 1.0))
  })
}

///|
test "overnightindexedswap.cpp::test131BootstrapRegression" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2012, 12, 11)
    @observe.Settings::set(evaluation_date=Some(today))
    let estr = @ibor.Estr::new().as_overnight_index()
    let helpers : Array[&@termstructures.BootstrapHelper] = [
      @helpers.OISRateHelper::new(
        ExistingHandle(@quotes.make_quote_handle(0.070 / 100.0)),
        2,
        @time.Period::new(1, Weeks),
        estr,
      ),
      @helpers.OISRateHelper::with_dates(
        ExistingHandle(@quotes.make_quote_handle(0.046 / 100.0)),
        @time.Date::new(2013, 1, 16),
        @time.Date::new(2013, 2, 13),
        estr,
      ),
    ]
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let curve = @piecewise.PiecewiseYieldCurve::new_with_settlement_days(
      0,
      calendar,
      helpers,
      ois_actual_365(),
      traits=ForwardRate,
      interpolator=@piecewise.StandardBootstrapInterpolator::BackwardFlat,
    )
    ignore(curve.nodes())
  })
}

///|
test "overnightindexedswap.cpp::testBootstrapWithDifferentCalendars" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 4, 10)
    @observe.Settings::set(evaluation_date=Some(today))
    let index = @ibor.Sofr::new().as_overnight_index()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.UnitedStates::new(market=FederalReserve)),
    )
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    for
      datum in [
        ois_datum(2, 1, Years, 0.037755),
        ois_datum(2, 2, Years, 0.034115),
        ois_datum(2, 3, Years, 0.033417),
      ] {
      helpers.push(
        @helpers.OISRateHelper::new(
          ExistingHandle(@quotes.make_quote_handle(datum.rate)),
          datum.settlement_days,
          @time.Period::new(datum.length, datum.unit),
          index,
          telescopic_value_dates=false,
          payment_lag=0,
          payment_convention=Following,
          payment_frequency=Annual,
          payment_calendar=calendar,
          overnight_spread=Value(0.0),
          pillar=LastRelevantDate,
          averaging_method=Compound,
          fixed_calendar=calendar,
          lockout_days=0,
          apply_observation_shift=false,
          rule=Backward,
          overnight_calendar=calendar,
        ),
      )
    }
    let last = helpers[helpers.length() - 1]
    // Good Friday is a SOFR holiday. The Federal Reserve calendar stays open.
    assert_eq(last.maturity_date(), @time.Date::new(2028, 4, 14))
    assert_eq(last.latest_relevant_date(), @time.Date::new(2028, 4, 17))
    let curve = @piecewise.PiecewiseYieldCurve::new(
      today,
      helpers,
      ois_actual_365(),
      traits=ForwardRate,
      interpolator=@piecewise.StandardBootstrapInterpolator::BackwardFlat,
    )
    ignore(curve.nodes())
  })
}

///|
test "overnightindexedswap.cpp::testFairRate" {
  @observe.with_saved_settings(() => {
    let vars = OisFixture::new()
    for years in [1, 2, 5, 10, 20] {
      let length = @time.Period::new(years, Years)
      for spread in [-0.001, -0.01, 0.0, 0.01, 0.001] {
        let swap = vars.swap_builder(length, 0.0, spread, false).build()
        let telescopic = vars.swap_builder(length, 0.0, spread, true).build()
        let rate = @swapbase.FixedVsFloatingSwap::fair_rate(swap)
        @testkit.assert_golden(
          @swapbase.FixedVsFloatingSwap::fair_rate(telescopic),
          rate,
          atol=1.0e-10,
          rtol=0.0,
        )
        let par_swap = vars.swap_builder(length, rate, spread, false).build()
        @testkit.assert_golden(
          @valuation.Instrument::npv(par_swap),
          0.0,
          atol=1.0e-10,
          rtol=0.0,
        )
        let telescopic_par_swap = vars
          .swap_builder(
            length,
            @swapbase.FixedVsFloatingSwap::fair_rate(par_swap),
            spread,
            true,
          )
          .build()
        @testkit.assert_golden(
          @valuation.Instrument::npv(telescopic_par_swap),
          0.0,
          atol=1.0e-10,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "overnightindexedswap.cpp::testFairSpread" {
  @observe.with_saved_settings(() => {
    let vars = OisFixture::new()
    for years in [1, 2, 5, 10, 20] {
      let length = @time.Period::new(years, Years)
      for rate in [0.04, 0.05, 0.06, 0.07] {
        let swap = vars.swap_builder(length, rate, 0.0, false).build()
        let telescopic = vars.swap_builder(length, rate, 0.0, true).build()
        let spread = @swapbase.FixedVsFloatingSwap::fair_spread(swap)
        @testkit.assert_golden(
          @swapbase.FixedVsFloatingSwap::fair_spread(telescopic),
          spread,
          atol=1.0e-10,
          rtol=0.0,
        )
        for use_telescopic_dates in [false, true] {
          let par_swap = vars
            .swap_builder(length, rate, spread, use_telescopic_dates)
            .build()
          @testkit.assert_golden(
            @valuation.Instrument::npv(par_swap),
            0.0,
            atol=1.0e-10,
            rtol=0.0,
          )
        }
      }
    }
  })
}

///|
test "overnightindexedswap.cpp::testCachedValue" {
  @observe.with_saved_settings(() => {
    let vars = OisFixture::new()
    @observe.Settings::set(evaluation_date=Some(vars.today))
    let settlement = vars.calendar.advance(vars.today, 2, Days)
    let vars = { ..vars, settlement, }
    let flat = 0.05
    vars.curve.link_to(
      Some(@yield.FlatForward::with_rate(settlement, flat, ois_actual_360())),
    )
    let fixed_rate = @math.exp(flat) - 1.0
    for telescopic in [false, true] {
      let swap = vars
        .swap_builder(@time.Period::new(1, Years), fixed_rate, 0.0, telescopic)
        .build()
      @testkit.assert_golden(
        @valuation.Instrument::npv(swap),
        0.001730450147,
        atol=1.0e-11,
        rtol=0.0,
      )
    }
  })
}

///|
fn assert_ois_schedule(
  swap : @coupons_swaps.OvernightIndexedSwap,
  overnight_tenor : @time.Period,
  payment_frequency : @time.Frequency,
) -> Unit raise {
  assert_eq(
    @swapbase.FixedVsFloatingSwap::fixed_schedule(swap).tenor(),
    @time.Period::new(1, Years),
  )
  assert_eq(swap.overnight_schedule().tenor(), overnight_tenor)
  assert_eq(swap.payment_frequency(), payment_frequency)
}

///|
test "overnightindexedswap.cpp::testConstructorsAndNominals" {
  @observe.with_saved_settings(() => {
    let vars = OisFixture::new()
    let annual = vars.schedule(Annual)
    let semiannual = vars.schedule(Semiannual)
    let years = @time.Period::new(1, Years)
    let months = @time.Period::new(6, Months)
    let nominal = 100000.0
    let counter = ois_actual_360()
    let fixed_expected = [nominal, nominal / 2.0]
    let overnight_expected = [nominal, nominal, nominal / 2.0, nominal / 2.0]

    let swap = @coupons_swaps.OvernightIndexedSwap::new(
      Payer,
      nominal,
      annual,
      0.03,
      counter,
      vars.index,
    )
    assert_ois_schedule(swap, years, Annual)
    assert_eq(@swapbase.FixedVsFloatingSwap::nominal(swap), nominal)
    assert_eq(@swapbase.FixedVsFloatingSwap::nominals(swap), [nominal])
    assert_eq(@swapbase.FixedVsFloatingSwap::fixed_nominals(swap), [nominal])
    assert_eq(swap.overnight_nominals(), [nominal])

    let swap = @coupons_swaps.OvernightIndexedSwap::with_notionals(
      Payer,
      fixed_expected.copy(),
      annual,
      0.03,
      counter,
      vars.index,
    )
    assert_ois_schedule(swap, years, Annual)
    let result = Ok(@swapbase.FixedVsFloatingSwap::nominal(swap)) catch {
      error => Err(error)
    }
    assert_ois_error(result, "nominal is not constant")
    assert_eq(@swapbase.FixedVsFloatingSwap::nominals(swap), fixed_expected)
    assert_eq(
      @swapbase.FixedVsFloatingSwap::fixed_nominals(swap),
      fixed_expected,
    )
    assert_eq(swap.overnight_nominals(), fixed_expected)

    let swap = @coupons_swaps.OvernightIndexedSwap::new(
      Payer,
      nominal,
      annual,
      0.03,
      counter,
      vars.index,
      overnight_schedule=semiannual,
    )
    assert_ois_schedule(swap, months, Semiannual)
    assert_eq(@swapbase.FixedVsFloatingSwap::nominal(swap), nominal)
    assert_eq(@swapbase.FixedVsFloatingSwap::nominals(swap), [nominal])
    assert_eq(@swapbase.FixedVsFloatingSwap::fixed_nominals(swap), [nominal])
    assert_eq(swap.overnight_nominals(), [nominal])

    let swap = @coupons_swaps.OvernightIndexedSwap::with_notionals(
      Payer,
      fixed_expected.copy(),
      annual,
      0.03,
      counter,
      vars.index,
      overnight_notionals=overnight_expected.copy(),
      overnight_schedule=semiannual,
    )
    assert_ois_schedule(swap, months, Semiannual)
    let nominal_result = Ok(@swapbase.FixedVsFloatingSwap::nominal(swap)) catch {
      error => Err(error)
    }
    assert_ois_error(nominal_result, "nominal is not constant")
    let nominals_result = Ok(@swapbase.FixedVsFloatingSwap::nominals(swap)) catch {
      error => Err(error)
    }
    assert_ois_error(nominals_result, "different nominals")
    assert_eq(
      @swapbase.FixedVsFloatingSwap::fixed_nominals(swap),
      fixed_expected,
    )
    assert_eq(swap.overnight_nominals(), overnight_expected)
  })
}

///|
test "overnightindexedswap.cpp::testNotifications" {
  @observe.with_saved_settings(() => {
    let vars = OisFixture::new()
    let counter = ois_actual_360()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let forecast = ois_yield_handle()
    forecast.link_to(
      Some(
        @yield.FlatForward::with_settlement_days_rate(
          0, calendar, 0.02, counter,
        ),
      ),
    )
    let discount = ois_yield_handle()
    discount.link_to(
      Some(
        @yield.FlatForward::with_settlement_days_rate(
          0, calendar, 0.02, counter,
        ),
      ),
    )
    let index = @ibor.Estr::new(forwarding=forecast).as_overnight_index()
    let swap = @coupons_swaps.OvernightIndexedSwap::new(
      Payer,
      100000.0,
      vars.schedule(Annual),
      0.03,
      counter,
      index,
    )
    @swapbase.set_swap_pricing_engine(
      swap,
      @swapbase.DiscountingSwapEngine::new(discount_curve=discount),
    )
    ignore(@valuation.Instrument::npv(swap))
    // Observe the swap's revision on demand (K0046).
    let flag = @observe.Node::new()
    flag.register_with(@observe.Observable::node(swap))
    let before = flag.verify()
    forecast.link_to(
      Some(
        @yield.FlatForward::with_settlement_days_rate(
          0, calendar, 0.03, counter,
        ),
      ),
    )
    assert_true(flag.verify() > before)
  })
}

///|
test "overnightindexedswap.cpp::testMakeOisEndOfMonthRegression2453" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 12, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let curve = ois_yield_handle()
    curve.link_to(
      Some(
        @yield.FlatForward::with_settlement_days_rate(
          0,
          calendar,
          0.03,
          ois_actual_365(),
        ),
      ),
    )
    let index = @ibor.Aonia::new(forwarding=curve).as_overnight_index()
    // Rolling backwards from the adjusted maturity used to create a front stub.
    let swap = @coupons_swaps.MakeOIS::new(@time.Period::new(3, Years), index)
      .with_settlement_days(1)
      .with_end_of_month(value=true)
      .build()
    assert_eq(swap.overnight_schedule()[0], @time.Date::new(2025, 12, 17))
    assert_eq(swap.overnight_schedule()[1], @time.Date::new(2026, 12, 17))
  })
}

///|
test "overnightindexedswap.cpp::testRoundingPrecision" {
  @observe.with_saved_settings(() => {
    let vars = OisFixture::new()
    let precision = 6
    let fixed_rate = 0.03
    let length = @time.Period::new(2, Years)
    let plain = vars.swap_builder(length, fixed_rate, 0.0, false).build()
    let rounded = vars
      .swap_builder(length, fixed_rate, 0.0, false)
      .with_rounding_precision(Some(precision))
      .build()
    assert_eq(rounded.rounding_precision(), Some(precision))
    assert_eq(plain.rounding_precision(), None)

    let rounding = @qlmath.closest_rounding(precision)
    let rounded_leg = rounded.overnight_leg()
    let plain_leg = plain.overnight_leg()
    let mut any_rounding_applied = false
    for i, cashflow in rounded_leg {
      guard cashflow.as_coupon() is Some(rounded_coupon) else {
        fail("expected a coupon in the rounded overnight leg")
      }
      guard plain_leg[i].as_coupon() is Some(plain_coupon) else {
        fail("expected a coupon in the plain overnight leg")
      }
      let rate = rounded_coupon.rate()
      @testkit.assert_golden(rate, plain_coupon.rate(), atol=1.0e-15, rtol=0.0)
      let expected = rounded_coupon.nominal() *
        rounding.round(rate) *
        rounded_coupon.accrual_period()
      let amount = cashflow.amount()
      @testkit.assert_golden(amount, expected, atol=1.0e-10, rtol=0.0)
      if amount != plain_leg[i].amount() {
        any_rounding_applied = true
      }
    }
    assert_true(any_rounding_applied)

    let calculated = rounded.overnight_leg_npv()
    let curve = vars.curve.get()
    let mut expected_npv = 0.0
    for cashflow in rounded_leg {
      expected_npv += cashflow.amount() *
        curve.discount(@observe.Event::date(cashflow))
    }
    @testkit.assert_golden(calculated, expected_npv, atol=1.0e-10, rtol=0.0)

    let atm = vars
      .swap_builder(length, @base.null(), 0.0, false)
      .with_rounding_precision(Some(precision))
      .build()
    @testkit.assert_golden(
      @valuation.Instrument::npv(atm),
      0.0,
      atol=1.0e-10,
      rtol=0.0,
    )

    let constructed = @coupons_swaps.OvernightIndexedSwap::new(
      Payer,
      100.0,
      @swapbase.FixedVsFloatingSwap::fixed_schedule(rounded),
      fixed_rate,
      ois_actual_360(),
      vars.index,
      overnight_schedule=rounded.overnight_schedule(),
      spread=0.0,
      payment_lag=0,
      payment_adjustment=Following,
      telescopic_value_dates=false,
      averaging_method=Compound,
      lockout_days=0,
      observation_shift=false,
      rounding_precision=precision,
    )
    for i, cashflow in constructed.overnight_leg() {
      assert_eq(cashflow.amount(), rounded_leg[i].amount())
    }
  })
}

///|
test "overnightindexedswap.cpp::testSeasonedSwaps" {
  @observe.with_saved_settings(() => {
    let vars = OisFixture::new()
    let lengths : Array[(Int32, @time.TimeUnit)] = [
      (1, Years),
      (2, Years),
      (5, Years),
      (10, Years),
      (20, Years),
    ]
    let spreads = [-0.001, -0.01, 0.0, 0.01, 0.001]
    let effective_date = @time.Date::new(2009, 2, 2)

    let manager = @curvebase.IndexManager::instance()
    let index_name = @curvebase.Index::name(vars.index)
    let original_history = if manager.has_history(index_name) {
      Some(@curvebase.Index::time_series(vars.index))
    } else {
      None
    }
    defer (match original_history {
      Some(history) => manager.set_history(index_name, history)
      None => @curvebase.Index::clear_fixings(vars.index)
    })

    @curvebase.Index::clear_fixings(vars.index)
    @curvebase.Index::add_fixings_from_arrays(
      vars.index,
      [
        @time.Date::new(2009, 2, 2),
        @time.Date::new(2009, 2, 3),
        @time.Date::new(2009, 2, 4),
        @time.Date::new(2009, 2, 5),
      ],
      [0.0010, 0.0011, 0.0012, 0.0013],
    )

    for (length, unit) in lengths {
      for spread in spreads {
        let period = @time.Period::new(length, unit)
        let swap = vars
          .swap_builder(period, 0.0, spread, false)
          .with_effective_date(effective_date)
          .build()
        let telescopic = vars
          .swap_builder(period, 0.0, spread, true)
          .with_effective_date(effective_date)
          .build()
        @testkit.assert_golden(
          @valuation.Instrument::npv(swap),
          @valuation.Instrument::npv(telescopic),
          atol=1.0e-10,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "overnightindexedswap.cpp::testSettlementDaysEffectiveDateConflict" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2009, 2, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = ois_yield_handle()
    curve.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.05, ois_actual_365())),
    )
    let index = @ibor.Estr::new(forwarding=curve).as_overnight_index()
    let effective_date = @time.Date::new(2009, 2, 9)
    let null_date : @time.Date = @base.null()

    let settlement_then_effective = (@coupons_swaps.MakeOIS::new(
      @time.Period::new(5, Years),
      index,
      fixed_rate=0.03,
    )
    .with_settlement_days(2)
    .with_effective_date(effective_date)
    .build()
    |> swap => { Ok(swap) }) catch {
      error => Err(error)
    }
    assert_ois_error(settlement_then_effective, "cannot set both")

    let effective_then_settlement = (@coupons_swaps.MakeOIS::new(
      @time.Period::new(5, Years),
      index,
      fixed_rate=0.03,
    )
    .with_effective_date(effective_date)
    .with_settlement_days(2)
    .build()
    |> swap => { Ok(swap) }) catch {
      error => Err(error)
    }
    assert_ois_error(effective_then_settlement, "cannot set both")

    let settlement_only = @coupons_swaps.MakeOIS::new(
        @time.Period::new(5, Years),
        index,
        fixed_rate=0.03,
      )
      .with_settlement_days(2)
      .build()
    assert_true(@swapbase.Swap::start_date(settlement_only) != null_date)

    let effective_only = @coupons_swaps.MakeOIS::new(
        @time.Period::new(5, Years),
        index,
        fixed_rate=0.03,
      )
      .with_effective_date(effective_date)
      .build()
    assert_eq(@swapbase.Swap::start_date(effective_only), effective_date)

    let defaults = @coupons_swaps.MakeOIS::new(
      @time.Period::new(5, Years),
      index,
      fixed_rate=0.03,
    ).build()
    assert_true(@swapbase.Swap::start_date(defaults) != null_date)
  })
}

///|
test "overnightindexedswap.cpp::testSpotDateFromNonBusinessEvaluationDate" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 6, 20)
    @observe.Settings::set(evaluation_date=Some(today))
    let index = @ibor.Estr::new().as_overnight_index()
    let calendar = @curvebase.Index::fixing_calendar(index)
    let expected_start = calendar.advance(today, 2, Days)
    let swap = @coupons_swaps.MakeOIS::new(
        @time.Period::new(1, Years),
        index,
        fixed_rate=0.03,
      )
      .with_settlement_days(2)
      .build()
    assert_eq(@swapbase.Swap::start_date(swap), expected_start)
  })
}

///|
test "overnightindexedswap.cpp::testSettlementCalendar" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 7, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let index = @ibor.Estr::new().as_overnight_index()
    let settlement_calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.JointCalendar::from_two(
          @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
          @time.Calendar::new(
            implementation=Some(
              @calendars.UnitedStates::new(
                market=@calendars.UnitedStatesMarket::Settlement,
              ),
            ),
          ),
        ),
      ),
    )
    let expected_start = settlement_calendar.advance(today, 2, Days)
    let swap = @coupons_swaps.MakeOIS::new(
        @time.Period::new(1, Years),
        index,
        fixed_rate=0.03,
      )
      .with_settlement_days(2)
      .with_settlement_calendar(settlement_calendar)
      .build()
    assert_eq(@swapbase.Swap::start_date(swap), expected_start)
    assert_true(
      expected_start !=
      @curvebase.Index::fixing_calendar(index).advance(today, 2, Days),
    )
  })
}
