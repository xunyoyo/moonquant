// Ported from QuantLib v1.44 test-suite/piecewiseyieldcurve.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006, 2007, 2008, 2009, 2017 StatPro Italia srl

///|
let pw_deposit_data : Array[(Int32, @time.TimeUnit, Double)] = [
  (1, @time.Weeks, 4.559),
  (1, @time.Months, 4.581),
  (2, @time.Months, 4.573),
  (3, @time.Months, 4.557),
  (6, @time.Months, 4.496),
  (9, @time.Months, 4.490),
].map(row => (row.0, row.1, row.2 / 100.0))

///|
let pw_fra_data : Array[(Int32, Double)] = [
  (1, 4.581),
  (2, 4.573),
  (3, 4.557),
  (6, 4.496),
  (9, 4.490),
].map(row => (row.0, row.1 / 100.0))

///|
let pw_swap_data : Array[(Int32, Double)] = [
  (1, 4.54),
  (2, 4.63),
  (3, 4.75),
  (4, 4.86),
  (5, 4.99),
  (6, 5.11),
  (7, 5.23),
  (8, 5.33),
  (9, 5.41),
  (10, 5.47),
  (12, 5.60),
  (15, 5.75),
  (20, 5.89),
  (25, 5.95),
  (30, 5.96),
].map(row => (row.0, row.1 / 100.0))

///|
fn pw_target() -> @time.Calendar {
  @time.Calendar::new(implementation=Some(@calendars.TARGET::new()))
}

///|
fn pw_actual360() -> @time.DayCounter {
  @daycounters.Actual360::new().to_day_counter()
}

///|
fn pw_actual365() -> @time.DayCounter {
  @daycounters.Actual365Fixed::new().to_day_counter()
}

///|
fn pw_bond_basis() -> @time.DayCounter {
  @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
}

///|
fn pw_close(actual : Double, expected : Double) -> Unit raise {
  @testkit.assert_golden(actual, expected, atol=1.0e-9, rtol=0.0)
}

///|
fn pw_swap_helpers(
  calendar : @time.Calendar,
  index : @indexes.IborIndex,
) -> Array[&@termstructures.BootstrapHelper] raise @base.QlError {
  let helpers : Array[&@termstructures.BootstrapHelper] = []
  for (years, rate) in pw_swap_data {
    helpers.push(
      @helpers.SwapRateHelper::with_index(
        @quotes.Value(rate),
        @time.Period::new(years, @time.Years),
        calendar,
        @time.Annual,
        @time.Unadjusted,
        pw_bond_basis(),
        index,
      ),
    )
  }
  helpers
}

///|
struct PiecewiseYieldCurveVars {
  raw_today : @time.Date
  today : @time.Date
  settlement : @time.Date
  calendar : @time.Calendar
  day_counter : @time.DayCounter
  instruments : Array[&@termstructures.BootstrapHelper]
}

///|
fn piecewise_yield_curve_vars(
  today~ : @time.Date = @time.Date::todays_date(),
) -> PiecewiseYieldCurveVars raise @base.QlError {
  let calendar = pw_target()
  let raw_today = today
  let today = calendar.adjust(today)
  @observe.Settings::set(evaluation_date=Some(today))
  let settlement = calendar.advance(today, 2, @time.Days)
  let day_counter = pw_actual360()
  let instruments : Array[&@termstructures.BootstrapHelper] = []
  for (length, units, rate) in pw_deposit_data {
    let index = @ibor.Euribor::new(@time.Period::new(length, units)).as_ibor_index()
    instruments.push(
      @helpers.DepositRateHelper::with_index(@quotes.Value(rate), index),
    )
  }
  for
    helper in pw_swap_helpers(calendar, @ibor.Euribor6M::new().as_ibor_index()) {
    instruments.push(helper)
  }
  { raw_today, today, settlement, calendar, day_counter, instruments, }
}

///|
fn pw_curve(
  reference_date : @time.Date,
  helpers : Array[&@termstructures.BootstrapHelper],
  dc : @time.DayCounter,
  traits : @piecewise.PiecewiseYieldCurveTraits,
  interpolator : &@piecewise.BootstrapInterpolator,
) -> @piecewise.PiecewiseYieldCurve raise @base.QlError {
  @piecewise.PiecewiseYieldCurve::new(
    reference_date,
    helpers,
    dc,
    traits~,
    interpolator~,
  )
}

///|
fn pw_swap_builder(
  tenor : @time.Period,
  index : @indexes.IborIndex,
  start : @time.Date,
) -> @coupons_swaps.MakeVanillaSwap {
  @coupons_swaps.MakeVanillaSwap::new(tenor, index, fixed_rate=0.0)
  .with_effective_date(start)
  .with_fixed_leg_day_count(pw_bond_basis())
  .with_fixed_leg_tenor(@time.Period::new(1, @time.Years))
  .with_fixed_leg_convention(@time.Unadjusted)
  .with_fixed_leg_termination_date_convention(@time.Unadjusted)
}

///|
fn pw_check_swaps(
  settlement : @time.Date,
  index : @indexes.IborIndex,
  calendar? : @time.Calendar,
) -> Unit raise {
  for (years, rate) in pw_swap_data {
    let builder = pw_swap_builder(
      @time.Period::new(years, @time.Years),
      index,
      settlement,
    )
    if calendar is Some(cal) {
      let _ = builder
        .with_fixed_leg_calendar(cal)
        .with_floating_leg_calendar(cal)
    }
    let swap = builder.build()
    pw_close(@swapbase.FixedVsFloatingSwap::fair_rate(swap), rate)
  }
}

///|
fn pw_check_deposits(
  today : @time.Date,
  handle : @observe.Handle[&@yield.YieldTermStructure],
) -> Unit raise {
  for (length, units, rate) in pw_deposit_data {
    let index = @ibor.Euribor::new(
      @time.Period::new(length, units),
      forwarding=handle,
    )
    pw_close(@curvebase.Index::fixing(index, today), rate)
  }
}

///|
fn pw_fra_date(
  vars : PiecewiseYieldCurveVars,
  index : @indexes.IborIndex,
  months : Int32,
) -> @time.Date raise @base.QlError {
  vars.calendar.advance(
    vars.settlement,
    months,
    @time.Months,
    convention=index.business_day_convention(),
    end_of_month=index.end_of_month(),
  )
}

///|
enum PwLogCubic {
  Spline
  Monotonic
  Kruger
}

///|
impl @piecewise.BootstrapInterpolator for PwLogCubic with fn global(_) {
  @interpolations.LOG_CUBIC_GLOBAL
}

///|
impl @piecewise.BootstrapInterpolator for PwLogCubic with fn required_points(_) {
  @interpolations.LOG_CUBIC_REQUIRED_POINTS
}

///|
impl @piecewise.BootstrapInterpolator for PwLogCubic with fn factory(self) {
  @interpolations.InterpolationFactory::with_update_flag((x, y, update) => {
    match self {
      Spline =>
        @interpolations.LogCubic::new(@interpolations.Spline, monotonic=false).interpolate(
          x,
          y,
          update~,
        )
      Monotonic =>
        @interpolations.MonotonicLogCubic::new().interpolate(x, y, update~)
      Kruger => @interpolations.KrugerLog::new().interpolate(x, y, update~)
    }
  })
}

///|
fn pw_joint_bma_calendar(
  bma : @indexes.BMAIndex,
  libor : @indexes.IborIndex,
) -> @time.Calendar {
  @time.Calendar::new(
    implementation=Some(
      @calendars.JointCalendar::from_two(
        @curvebase.Index::fixing_calendar(bma),
        @curvebase.Index::fixing_calendar(libor),
      ),
    ),
  )
}

///|
fn pw_global_market_helpers(
  calendar : @time.Calendar,
) -> Array[&@termstructures.BootstrapHelper] raise @base.QlError {
  let rate = [
    -0.373, -0.388, -0.402, -0.418, -0.431, -0.441, -0.45, -0.457, -0.463, -0.469,
    -0.461, -0.463, -0.479, -0.4511, -0.45418, -0.439, -0.4124, -0.37703, -0.3335,
    -0.28168, -0.22725, -0.1745, -0.12425, -0.07746, 0.0385, 0.1435, 0.17525, 0.17275,
    0.1515, 0.1225, 0.095, 0.0644,
  ]
  let index = @ibor.Euribor::new(@time.Period::new(6, @time.Months)).as_ibor_index()
  let helpers : Array[&@termstructures.BootstrapHelper] = [
    @helpers.DepositRateHelper::new(
      @quotes.Value(rate[0] / 100.0),
      @time.Period::new(6, @time.Months),
      2,
      calendar,
      @time.ModifiedFollowing,
      true,
      pw_actual360(),
    ),
  ]
  for i in 0..<12 {
    helpers.push(
      @helpers.FraRateHelper::with_period_start(
        @quotes.Value(rate[1 + i] / 100.0),
        @time.Period::new(i + 1, @time.Months),
        index,
      ),
    )
  }
  let tenors = [
    2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 15, 20, 25, 30, 35, 40, 45, 50,
  ]
  for i in 0..<tenors.length() {
    helpers.push(
      @helpers.SwapRateHelper::with_index(
        @quotes.Value(rate[13 + i] / 100.0),
        @time.Period::new(tenors[i], @time.Years),
        calendar,
        @time.Annual,
        @time.ModifiedFollowing,
        pw_bond_basis(),
        index,
      ),
    )
  }
  helpers
}

///|
fn pw_check_curve_consistency(
  vars : PiecewiseYieldCurveVars,
  interpolator : &@piecewise.BootstrapInterpolator,
) -> Unit raise {
  let curve = pw_curve(
    vars.settlement,
    vars.instruments,
    vars.day_counter,
    @piecewise.ForwardRate,
    interpolator,
  )
  let handle = test_yield_handle(curve)
  pw_check_deposits(vars.today, handle)
  let six_months = @ibor.Euribor6M::new(forwarding=handle).as_ibor_index()
  pw_check_swaps(vars.settlement, six_months)

  let bond_data : Array[(Int32, @time.TimeUnit, Int32, Double, Double)] = [
    (6, Months, 5, 4.75, 101.320),
    (1, Years, 3, 2.75, 100.590),
    (2, Years, 5, 5.00, 105.650),
    (5, Years, 11, 5.50, 113.610),
    (10, Years, 11, 3.75, 104.070),
  ]
  let dc = @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
  let bond_helpers : Array[&@termstructures.BootstrapHelper] = []
  let bonds : Array[(&@bonds.Bond, Double)] = []
  for (length, units, issue_years, coupon, price) in bond_data {
    let maturity = vars.calendar.advance(vars.today, length, units)
    let issue = vars.calendar.advance(maturity, -issue_years, @time.Years)
    let schedule = @schedules.Schedule::new(
      issue,
      maturity,
      @time.Period::new(6, @time.Months),
      vars.calendar,
      @time.Following,
      @time.Following,
      @time.Backward,
      false,
    )
    bond_helpers.push(
      @helpers.FixedRateBondHelper::new(
        @quotes.make_quote_handle(price),
        3,
        100.0,
        schedule,
        [coupon / 100.0],
        dc,
        payment_convention=@time.Following,
        redemption=100.0,
        issue_date=issue,
      ),
    )
    let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
      3,
      100.0,
      schedule,
      [coupon / 100.0],
      dc,
      payment_convention=@time.Following,
      redemption=100.0,
      issue_date=issue,
    )
    bonds.push((bond, price))
  }
  handle.link_to(
    Some(
      pw_curve(
        vars.settlement,
        bond_helpers,
        vars.day_counter,
        @piecewise.ForwardRate,
        interpolator,
      ),
    ),
  )
  let bond_engine = @bonds.DiscountingBondEngine::new(discount_curve=handle)
  for (bond, price) in bonds {
    @bonds.set_bond_pricing_engine(bond, bond_engine)
    pw_close(bond.clean_price(), price)
  }

  let index = @ibor.Euribor3M::new(forwarding=handle).as_ibor_index()
  for indexed in [true, false] {
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    for (months, rate) in pw_fra_data {
      helpers.push(
        @helpers.FraRateHelper::new_months(
          @quotes.Value(rate),
          months,
          months + 3,
          @indexes.InterestRateIndex::fixing_days(index),
          @curvebase.Index::fixing_calendar(index),
          index.business_day_convention(),
          index.end_of_month(),
          @indexes.InterestRateIndex::day_counter(index),
          pillar=@termstructures.LastRelevantDate,
          use_indexed_coupon=indexed,
        ),
      )
    }
    handle.link_to(
      Some(
        pw_curve(
          vars.settlement,
          helpers,
          vars.day_counter,
          @piecewise.ForwardRate,
          interpolator,
        ),
      ),
    )
    for (months, rate) in pw_fra_data {
      let start = pw_fra_date(vars, index, months)
      let fra = if indexed {
        @forwards.ForwardRateAgreement::new(
          index,
          start,
          @valuation.Long,
          rate,
          100.0,
          discount_curve=handle,
        )
      } else {
        @forwards.ForwardRateAgreement::with_maturity_date(
          index,
          start,
          pw_fra_date(vars, index, months + 3),
          @valuation.Long,
          rate,
          100.0,
          discount_curve=handle,
        )
      }
      pw_close(fra.forward_rate().rate(), rate)
    }
  }

  for asx in [false, true] {
    let row_rates = [4.581, 4.573, 4.557]
    let mut date : @time.Date = Default::default()
    let next_date = if asx {
      date => @futures_codes.ASX::next_date(date~, main_cycle=false)
    } else {
      date => @futures_codes.IMM::next_date(date~, main_cycle=false)
    }
    let kind = if asx {
      @instruments.Futures::ASX
    } else {
      @instruments.Futures::IMM
    }
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    let agreements = []
    for rate in row_rates {
      date = next_date(date)
      if @indexes.InterestRateIndex::fixing_date(index, date) < vars.today {
        date = next_date(date)
      }
      if !asx || @curvebase.Index::fixing_calendar(index).is_business_day(date) {
        helpers.push(
          @helpers.FuturesRateHelper::with_index(
            @quotes.Value(100.0 - rate),
            date,
            index,
            futures_type=kind,
          ),
        )
        agreements.push((date, rate / 100.0))
      }
    }
    handle.link_to(
      Some(
        pw_curve(
          vars.settlement,
          helpers,
          vars.day_counter,
          @piecewise.ForwardRate,
          interpolator,
        ),
      ),
    )
    for (start, rate) in agreements {
      let fra = @forwards.ForwardRateAgreement::new(
        index,
        start,
        @valuation.Long,
        rate,
        100.0,
        discount_curve=handle,
      )
      pw_close(fra.forward_rate().rate(), rate)
    }
  }
}

///|
fn pw_check_bma_consistency(
  date : @time.Date,
  interpolator : &@piecewise.BootstrapInterpolator,
) -> Unit raise {
  let bma = @indexes.BMAIndex::new()
  let tenor = @time.Period::new(3, @time.Months)
  let calendar = pw_joint_bma_calendar(
    bma,
    @ibor.USDLibor::new(tenor).as_ibor_index(),
  )
  let today = calendar.adjust(date)
  @observe.Settings::set(evaluation_date=Some(today))
  let settlement = calendar.advance(today, 2, @time.Days)
  let risk_free = test_yield_handle(
    @yield.FlatForward::with_rate(settlement, 0.04, pw_actual360()),
  )
  let libor = @ibor.USDLibor::new(tenor, forwarding=risk_free).as_ibor_index()
  let dc = @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
  let rows = [
    (1, 67.56),
    (2, 68.00),
    (3, 68.25),
    (4, 68.50),
    (5, 68.81),
    (7, 69.50),
    (10, 70.44),
    (15, 71.69),
    (20, 72.69),
    (30, 73.81),
  ]
  let helpers : Array[&@termstructures.BootstrapHelper] = []
  for (years, fraction) in rows {
    helpers.push(
      @helpers.BMASwapRateHelper::new(
        @quotes.make_quote_handle(fraction / 100.0),
        @time.Period::new(years, @time.Years),
        2,
        calendar,
        tenor,
        @time.Following,
        dc,
        bma,
        libor,
      ),
    )
  }
  let weekday = today.weekday().to_int()
  let last_wednesday = today.sub_days((weekday + 3) % 7)
  let fixing_calendar = @curvebase.Index::fixing_calendar(bma)
  let manager = @curvebase.IndexManager::instance()
  let name = @curvebase.Index::name(bma)
  let original = manager.get_history(name)
  let history = @fixings.TimeSeries::from_dates(
    original.dates(),
    original.values(),
  )
  defer manager.set_history(name, history)
  @curvebase.Index::add_fixing(
    bma,
    fixing_calendar.adjust(last_wednesday),
    0.03,
  )
  let handle = test_yield_handle(
    pw_curve(
      today,
      helpers,
      pw_actual360(),
      @piecewise.ForwardRate,
      interpolator,
    ),
  )
  let linked_bma = @indexes.BMAIndex::new(forwarding=handle)
  let engine = @swapbase.DiscountingSwapEngine::new(discount_curve=risk_free)
  for (years, fraction) in rows {
    let end = settlement.add_period(@time.Period::new(years, @time.Years))
    let bma_schedule = @schedules.MakeSchedule::new()
      .from(settlement)
      .to(end)
      .with_tenor(tenor)
      .with_calendar(fixing_calendar)
      .with_convention(@time.Following)
      .backwards()
      .build()
    let libor_schedule = @schedules.MakeSchedule::new()
      .from(settlement)
      .to(end)
      .with_tenor(tenor)
      .with_calendar(@curvebase.Index::fixing_calendar(libor))
      .with_convention(libor.business_day_convention())
      .end_of_month(flag=libor.end_of_month())
      .backwards()
      .build()
    let swap = @swaps.BMASwap::new(
      @swapbase.Payer,
      100.0,
      libor_schedule,
      0.75,
      0.0,
      libor,
      @indexes.InterestRateIndex::day_counter(libor),
      bma_schedule,
      linked_bma,
      dc,
    )
    @swapbase.set_swap_pricing_engine(swap, engine)
    pw_close(swap.fairLiborFraction(), fraction / 100.0)
  }
}

///|
test "piecewiseyieldcurve.cpp::testBadPreviousCurve" {
  @observe.with_saved_settings(() => {
    if @coupons_swaps.usingAtParCoupons() {
      let calendar = pw_target()
      let dc = pw_actual360()
      let fixed_dc = pw_bond_basis()
      let index = @ibor.Euribor1M::new().as_ibor_index()
      let rows = [
        (1, @time.Weeks, -0.003488),
        (2, @time.Weeks, -0.0033),
        (6, @time.Months, -0.00339),
        (2, @time.Years, -0.00336),
        (8, @time.Years, 0.00302),
        (50, @time.Years, 0.01185),
      ]
      let helpers : Array[&@termstructures.BootstrapHelper] = []
      for (length, units, rate) in rows {
        helpers.push(
          @helpers.SwapRateHelper::with_index(
            @quotes.Value(rate),
            @time.Period::new(length, units),
            calendar,
            @time.Monthly,
            @time.Unadjusted,
            fixed_dc,
            index,
          ),
        )
      }
      let today = @time.Date::new(2017, 10, 12)
      let test_date = @time.Date::new(2016, 12, 16)
      @observe.Settings::set(evaluation_date=Some(today))
      let curve = pw_curve(
        test_date,
        helpers,
        dc,
        @piecewise.ForwardRate,
        @piecewise.StandardBootstrapInterpolator::BackwardFlat,
      )
      let _ = @yield.YieldTermStructure::discount_time(curve, 1.0)
      @observe.Settings::set(evaluation_date=Some(test_date))
      let handle = test_yield_handle(curve)
      let linked = @ibor.Euribor1M::new(forwarding=handle).as_ibor_index()
      let engine = @swapbase.DiscountingSwapEngine::new(discount_curve=handle)
      for (length, units, rate) in rows {
        let swap = @coupons_swaps.MakeVanillaSwap::new(
            @time.Period::new(length, units),
            linked,
            fixed_rate=0.0,
          )
          .with_fixed_leg_day_count(fixed_dc)
          .with_fixed_leg_tenor(@time.Period::new(1, @time.Months))
          .with_fixed_leg_convention(@time.Unadjusted)
          .with_pricing_engine(Some(engine))
          .build()
        pw_close(@swapbase.FixedVsFloatingSwap::fair_rate(swap), rate)
      }
    }
  })
}

///|
test "piecewiseyieldcurve.cpp::testBmaHelperSwap" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let bma = @indexes.BMAIndex::new()
    let libor = @ibor.USDLibor::new(@time.Period::new(3, @time.Months)).as_ibor_index()
    let calendar = pw_joint_bma_calendar(bma, libor)
    let helper = @helpers.BMASwapRateHelper::new(
      @quotes.make_quote_handle(0.75),
      @time.Period::new(5, @time.Years),
      2,
      calendar,
      @time.Period::new(3, @time.Months),
      @time.Following,
      pw_actual360(),
      bma,
      libor,
    )
    let swap = helper.swap()
    assert_eq(
      @swapbase.Swap::start_date(swap),
      @termstructures.BootstrapHelper::earliest_date(helper),
    )
    assert_eq(swap.bmaLeg().length(), 20)
    @observe.Settings::set(
      evaluation_date=Some(
        calendar.advance_period(today, @time.Period::new(1, @time.Months)),
      ),
    )
    let updated = helper.swap()
    assert_false(
      physical_equal(
        @observe.Observable::node(updated),
        @observe.Observable::node(swap),
      ),
    )
    assert_eq(
      @swapbase.Swap::start_date(updated),
      @termstructures.BootstrapHelper::earliest_date(helper),
    )
  })
}

///|
test "piecewiseyieldcurve.cpp::testCA365Futures" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars()
    let currency : @currency.Currency = Default::default()
    let index = @indexes.IborIndex::new(
      "foo",
      @time.Period::new(3, @time.Months),
      2,
      currency,
      @time.Calendar::new(implementation=Some(@calendars.Canada::new())),
      @time.ModifiedFollowing,
      true,
      @daycounters.Actual365Fixed::new(convention=@daycounters.Canadian).to_day_counter(),
    )
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    let mut imm_date : @time.Date = Default::default()
    for i in 0..<3 {
      imm_date = @futures_codes.IMM::next_date(date=imm_date, main_cycle=false)
      if @indexes.InterestRateIndex::fixing_date(index, imm_date) < vars.today {
        imm_date = @futures_codes.IMM::next_date(
          date=imm_date,
          main_cycle=false,
        )
      }
      helpers.push(
        @helpers.FuturesRateHelper::with_index(
          @quotes.Value([95.419, 95.427, 95.443][i]),
          imm_date,
          index,
        ),
      )
    }
    let curve = @piecewise.PiecewiseYieldCurve::new(
      vars.settlement,
      helpers,
      vars.day_counter,
      traits=@piecewise.Discount,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    let _ = curve.nodes()
  })
}

///|
test "piecewiseyieldcurve.cpp::testConstructionWithExplicitBootstrap" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars()
    let iterative = @piecewise.PiecewiseYieldCurve::new(
      vars.settlement,
      vars.instruments,
      vars.day_counter,
      traits=@piecewise.ForwardRate,
      interpolator=@piecewise.StandardBootstrapInterpolator::Linear,
      bootstrap=@piecewise.IterativeBootstrap::new(),
    )
    let _ = @yield.YieldTermStructure::discount_time(
      iterative,
      1.0,
      extrapolate=true,
    )
    let local_curve = @piecewise.PiecewiseYieldCurve::new_with_local_bootstrap(
      vars.settlement,
      vars.instruments,
      vars.day_counter,
      traits=@piecewise.ForwardRate,
      interpolator=@interpolations.ConvexMonotone::new(),
      bootstrap=@termstructures.LocalBootstrap::new(),
    )
    let _ = @yield.YieldTermStructure::discount_time(
      local_curve,
      1.0,
      extrapolate=true,
    )
  })
}

///|
test "piecewiseyieldcurve.cpp::testConvexMonotoneForwardConsistency" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars()
    let interpolator = @piecewise.StandardBootstrapInterpolator::ConvexMonotone(
      @interpolations.ConvexMonotone::new(),
    )
    pw_check_curve_consistency(vars, interpolator)
    pw_check_bma_consistency(vars.raw_today, interpolator)
  })
}

///|
test "piecewiseyieldcurve.cpp::testCustomFuturesHelpers" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars()
    let dc = @daycounters.Actual360::new().to_day_counter()
    let start1 = vars.today.add_days(60)
    let end1 = vars.calendar.advance(
      start1,
      2,
      @time.Months,
      convention=@time.ModifiedFollowing,
      end_of_month=true,
    )
    let start2 = vars.today.add_days(120)
    let end2 = start2.add_days(45)
    let start3 = vars.today.add_days(180)
    let euribor3m = @ibor.Euribor3M::new().as_ibor_index()
    let helpers : Array[&@termstructures.BootstrapHelper] = [
      @helpers.FuturesRateHelper::new(
        @quotes.Value(97.0),
        start1,
        2,
        vars.calendar,
        @time.ModifiedFollowing,
        true,
        dc,
        futures_type=@instruments.Custom,
      ),
      @helpers.FuturesRateHelper::with_dates(
        @quotes.Value(96.5),
        start2,
        end2,
        dc,
        futures_type=@instruments.Custom,
      ),
      @helpers.FuturesRateHelper::with_index(
        @quotes.Value(96.0),
        start3,
        euribor3m,
        futures_type=@instruments.Custom,
      ),
    ]
    let curve = @piecewise.PiecewiseYieldCurve::new(
      vars.today,
      helpers,
      dc,
      traits=@piecewise.ForwardRate,
      interpolator=@piecewise.StandardBootstrapInterpolator::BackwardFlat,
    )
    let end3 = @curvebase.Index::fixing_calendar(euribor3m).advance_period(
      start3,
      @indexes.InterestRateIndex::tenor(euribor3m),
      convention=euribor3m.business_day_convention(),
    )
    for
      (start, end, price) in [
        (start1, end1, 97.0),
        (start2, end2, 96.5),
        (start3, end3, 96.0),
      ] {
      let rate = @yield.YieldTermStructure::forward_rate_dates(
        curve,
        start,
        end,
        dc,
        @curvebase.Simple,
      ).rate()
      @testkit.assert_golden(
        rate,
        (100.0 - price) / 100.0,
        atol=1.0e-8,
        rtol=0.0,
      )
    }
  })
}

///|
test "piecewiseyieldcurve.cpp::testDatedSwapHelpers" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 10, 28)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let dc = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
    let index = @ibor.Euribor6M::new().as_ibor_index()
    let manager = @curvebase.IndexManager::instance()
    let name = @curvebase.Index::name(index)
    let original = manager.get_history(name)
    let history = @fixings.TimeSeries::from_dates(
      original.dates(),
      original.values(),
    )
    defer manager.set_history(name, history)
    for (day, rate) in [(9, 0.0447), (11, 0.045), (24, 0.0442)] {
      @curvebase.Index::add_fixing(index, @time.Date::new(2024, 10, day), rate)
    }
    let dated = [
      (@time.Date::new(2024, 11, 1), @time.Date::new(2025, 11, 1), 0.0454),
      (@time.Date::new(2024, 10, 15), @time.Date::new(2026, 10, 15), 0.0463),
      (@time.Date::new(2024, 10, 28), @time.Date::new(2029, 11, 1), 0.0499),
      (@time.Date::new(2024, 11, 4), @time.Date::new(2034, 11, 4), 0.0547),
      (@time.Date::new(2024, 10, 11), @time.Date::new(2044, 10, 11), 0.0589),
    ]
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    for (start, end, rate) in dated {
      helpers.push(
        @helpers.SwapRateHelper::with_dates(
          @quotes.Value(rate),
          start,
          end,
          calendar,
          @time.Annual,
          @time.Unadjusted,
          dc,
          index,
        ),
      )
    }
    let curve = @piecewise.PiecewiseYieldCurve::new(
      today,
      helpers,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      traits=@piecewise.ZeroYield,
      interpolator=@piecewise.StandardBootstrapInterpolator::Linear,
    )
    let linked = @ibor.Euribor6M::new(forwarding=test_yield_handle(curve)).as_ibor_index()
    for (start, end, rate) in dated {
      let swap = pw_swap_builder(Default::default(), linked, start)
        .with_termination_date(end)
        .build()
      pw_close(@swapbase.FixedVsFloatingSwap::fair_rate(swap), rate)
    }
  })
}

///|
test "piecewiseyieldcurve.cpp::testDefaultInstantiation" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars()
    let cases : Array[
      (@piecewise.PiecewiseYieldCurveTraits, &@piecewise.BootstrapInterpolator),
    ] = [
      (Discount, @piecewise.StandardBootstrapInterpolator::LogLinear),
      (Discount, PwLogCubic::Spline),
      (Discount, PwLogCubic::Monotonic),
      (Discount, PwLogCubic::Kruger),
      (ForwardRate, @piecewise.StandardBootstrapInterpolator::BackwardFlat),
      (ForwardRate, @piecewise.StandardBootstrapInterpolator::ForwardFlat),
      (
        ForwardRate,
        @piecewise.StandardBootstrapInterpolator::ConvexMonotone(
          @interpolations.ConvexMonotone::new(),
        ),
      ),
    ]
    for (traits, interpolator) in cases {
      let _ = pw_curve(
        vars.settlement,
        vars.instruments,
        vars.day_counter,
        traits,
        interpolator,
      )
    }
  })
}

///|
test "piecewiseyieldcurve.cpp::testDepositForDates" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars()
    let fixing_date = vars.calendar.adjust(vars.today)
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    for (length, units, rate) in pw_deposit_data {
      let index = @ibor.Euribor::new(@time.Period::new(length, units)).as_ibor_index()
      helpers.push(
        @helpers.DepositRateHelper::with_fixing_date(
          @quotes.Value(rate),
          fixing_date,
          index,
        ),
      )
    }
    let handle = test_yield_handle(
      pw_curve(
        vars.settlement,
        helpers,
        pw_actual365(),
        @piecewise.ZeroYield,
        @piecewise.StandardBootstrapInterpolator::Linear,
      ),
    )
    pw_check_deposits(vars.today, handle)
  })
}

///|
test "piecewiseyieldcurve.cpp::testFlatForwardConsistency" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars()
    pw_check_curve_consistency(
      vars,
      @piecewise.StandardBootstrapInterpolator::BackwardFlat,
    )
    pw_check_bma_consistency(
      vars.raw_today,
      @piecewise.StandardBootstrapInterpolator::BackwardFlat,
    )
  })
}

///|
test "piecewiseyieldcurve.cpp::testFraForDates" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars()
    let index = @ibor.Euribor6M::new().as_ibor_index()
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    for (months, rate) in pw_fra_data {
      let start = pw_fra_date(vars, index, months)
      let end = pw_fra_date(vars, index, months + 3)
      helpers.push(
        @helpers.FraRateHelper::with_dates(
          @quotes.Value(rate),
          start,
          end,
          index,
          pillar=@termstructures.LastRelevantDate,
          use_indexed_coupon=false,
        ),
      )
    }
    let handle = test_yield_handle(
      pw_curve(
        vars.settlement,
        helpers,
        pw_actual365(),
        @piecewise.ZeroYield,
        @piecewise.StandardBootstrapInterpolator::Linear,
      ),
    )
    let linked = @ibor.Euribor6M::new(forwarding=handle).as_ibor_index()
    for (months, rate) in pw_fra_data {
      let fra = @forwards.ForwardRateAgreement::with_maturity_date(
        linked,
        pw_fra_date(vars, linked, months),
        pw_fra_date(vars, linked, months + 3),
        @valuation.Long,
        rate,
        100.0,
      )
      pw_close(fra.forward_rate().rate(), rate)
    }
  })
}

///|
test "piecewiseyieldcurve.cpp::testGlobalBootstrap" {
  @observe.with_saved_settings(() => {
    if @coupons_swaps.usingAtParCoupons() {
      let today = @time.Date::new(2019, 9, 26)
      @observe.Settings::set(evaluation_date=Some(today))
      let calendar = pw_target()
      let expected_dates = [
        (2020, 3, 31),
        (2020, 4, 30),
        (2020, 5, 29),
        (2020, 6, 30),
        (2020, 7, 31),
        (2020, 8, 31),
        (2020, 9, 30),
        (2020, 10, 30),
        (2020, 11, 30),
        (2020, 12, 31),
        (2021, 1, 29),
        (2021, 2, 26),
        (2021, 3, 31),
        (2021, 9, 30),
        (2022, 9, 30),
        (2023, 9, 29),
        (2024, 9, 30),
        (2025, 9, 30),
        (2026, 9, 30),
        (2027, 9, 30),
        (2028, 9, 29),
        (2029, 9, 28),
        (2030, 9, 30),
        (2031, 9, 30),
        (2034, 9, 29),
        (2039, 9, 30),
        (2044, 9, 30),
        (2049, 9, 30),
        (2054, 9, 30),
        (2059, 9, 30),
        (2064, 9, 30),
        (2069, 9, 30),
      ].map(row => @time.Date::new(row.0, row.1, row.2))
      let expected_zero_rates = [
        -0.00373354, -0.00381005, -0.00387689, -0.00394124, -0.00407706, -0.00413633,
        -0.00411935, -0.00416370, -0.00420557, -0.00424431, -0.00427824, -0.00430977,
        -0.00434401, -0.00445243, -0.00448506, -0.00433690, -0.00407401, -0.00372752,
        -0.00330050, -0.00279139, -0.00225477, -0.00173422, -0.00123688, -0.00077237,
        0.00038554, 0.00144248, 0.00175995, 0.00172873, 0.00150782, 0.00121145, 0.000933912,
        0.000628946,
      ]
      let index = @ibor.Euribor::new(@time.Period::new(6, @time.Months)).as_ibor_index()
      let helpers = pw_global_market_helpers(calendar)
      let additional_helpers : Array[&@termstructures.BootstrapHelper] = []
      for i in 0..<7 {
        additional_helpers.push(
          @helpers.FraRateHelper::with_period_start(
            @quotes.Value(-0.004),
            @time.Period::new(12 + i, @time.Months),
            index,
          ),
        )
      }
      let bootstrap = @piecewise.GlobalBootstrap::with_additional(
        additional_helpers,
        () => {
          let settlement = calendar.advance(today, 2, @time.Days)
          let dates = [today.sub_days(1)]
          for i in 0..<5 {
            dates.push(calendar.advance(settlement, i + 1, @time.Months))
          }
          dates.push(today.sub_days(2))
          dates
        },
        (_, _) => {
          let a = additional_helpers[0].implied_quote()
          let b = additional_helpers[6].implied_quote()
          Array::makei(5, k => {
            (5.0 - k.to_double()) / 6.0 * a +
            (1.0 + k.to_double()) / 6.0 * b -
            additional_helpers[1 + k].implied_quote()
          })
        },
        accuracy=1.0e-12,
      )
      let curve = @piecewise.PiecewiseYieldCurve::new_with_settlement_days_global_bootstrap(
        2,
        calendar,
        helpers,
        pw_actual365(),
        traits=@piecewise.SimpleZeroYield,
        interpolator=@piecewise.StandardBootstrapInterpolator::Linear,
        bootstrap~,
      )
      @curvebase.TermStructure::enable_extrapolation(curve)
      for i in 0..<expected_dates.length() {
        assert_eq(helpers[i].pillar_date(), expected_dates[i])
        let zero_rate = @yield.YieldTermStructure::zero_rate_date(
          curve,
          expected_dates[i],
          pw_actual360(),
          @curvebase.Continuous,
        ).rate()
        @testkit.assert_golden(
          (expected_zero_rates[i] - zero_rate).abs(),
          0.0,
          atol=1.0e-6,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "piecewiseyieldcurve.cpp::testGlobalBootstrapInitialGuessFn" {
  @observe.with_saved_settings(() => {
    if @coupons_swaps.usingAtParCoupons() {
      let vars = piecewise_yield_curve_vars(today=@time.Date::new(2019, 9, 25))
      let pillars = [@time.Date::new(2019, 10, 1)]
      for _ in 0..<8 {
        pillars.push(
          vars.calendar.adjust(pillars[pillars.length() - 1].add_days(45)),
        )
      }
      for helper in vars.instruments {
        let date = helper.pillar_date()
        if date > pillars[pillars.length() - 1] {
          pillars.push(date)
        }
      }
      let calls = Ref(0)
      let bootstrap = @piecewise.GlobalBootstrap::with_additional(
        vars.instruments,
        () => pillars.copy(),
        (times, data) => {
          let errors = vars.instruments.map(helper => helper.quote_error())
          let rates = Array::makei(times.length() - 1, i => {
            (data[i] / data[i + 1] - 1.0) / (times[i + 1] - times[i])
          })
          for i in 0..<(times.length() - 2) {
            errors.push(
              1.0e-2 * (rates[i + 1] - rates[i]) / (times[i + 1] - times[i]),
            )
          }
          errors
        },
        accuracy=1.0e-12,
        initial_guess_fn=(times, _) => {
          calls.val += 1
          Array::make(times.length() - 1, 1.0)
        },
      )
      let curve = @piecewise.PiecewiseYieldCurve::new_with_global_bootstrap(
        vars.settlement,
        [],
        pw_actual365(),
        traits=@piecewise.Discount,
        interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
        bootstrap~,
      )
      let dates = [
        (2019, 9, 27),
        (2019, 10, 1),
        (2019, 11, 15),
        (2019, 12, 30),
        (2020, 2, 13),
        (2020, 3, 30),
        (2020, 5, 14),
        (2020, 6, 29),
        (2020, 8, 13),
        (2020, 9, 28),
        (2021, 9, 27),
        (2022, 9, 27),
        (2023, 9, 27),
        (2024, 9, 27),
        (2025, 9, 29),
        (2026, 9, 28),
        (2027, 9, 27),
        (2028, 9, 27),
        (2029, 9, 27),
        (2031, 9, 29),
        (2034, 9, 27),
        (2039, 9, 27),
        (2044, 9, 27),
        (2049, 9, 27),
      ].map(row => @time.Date::new(row.0, row.1, row.2))
      let discounts = [
        1.0, 0.9994923431162580, 0.9938069118457880, 0.9882401711181712, 0.9828381250775845,
        0.9774079566030049, 0.9721182498392723, 0.9667951580943512, 0.9617336341824015,
        0.9564548068987965, 0.9135007024272714, 0.8698607442445871, 0.8266650007699866,
        0.7829682196126155, 0.7399209887960153, 0.6973589159124343, 0.6565792747227167,
        0.6180250998622848, 0.5818438569698231, 0.5127051907762759, 0.4218543471337612,
        0.3050840671400172, 0.2225943633033588, 0.165544906093695,
      ]
      let nodes = curve.nodes()
      assert_eq(nodes.length(), dates.length())
      for i in 0..<nodes.length() {
        assert_eq(nodes[i].0, dates[i])
        @testkit.assert_golden(nodes[i].1, discounts[i], atol=1.0e-10, rtol=0.0)
      }
      assert_eq(calls.val, 1)
    }
  })
}

///|
test "piecewiseyieldcurve.cpp::testGlobalBootstrapInstrumentWeights" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars(today=@time.Date::new(2025, 10, 23))
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    for rate in [0.01, 0.02] {
      helpers.push(
        @helpers.DepositRateHelper::new(
          @quotes.Value(rate),
          @time.Period::new(6, @time.Months),
          2,
          vars.calendar,
          @time.ModifiedFollowing,
          true,
          vars.day_counter,
        ),
      )
    }
    let interpolator = @piecewise.StandardBootstrapInterpolator::LogLinear
    let weights = [0.1, 0.9]
    let curve1 : &@yield.YieldTermStructure = @piecewise.PiecewiseYieldCurve::new_with_global_bootstrap(
      vars.today,
      helpers,
      vars.day_counter,
      traits=@piecewise.Discount,
      interpolator~,
      bootstrap=@piecewise.GlobalBootstrap::new(
        accuracy=1.0e-10,
        instrument_weights=weights,
      ),
    )
    let curve2 : &@yield.YieldTermStructure = @piecewise.PiecewiseYieldCurve::new_with_global_bootstrap(
      vars.today,
      [],
      vars.day_counter,
      traits=@piecewise.Discount,
      interpolator~,
      bootstrap=@piecewise.GlobalBootstrap::with_additional_fixed_penalties(
        helpers,
        () => [helpers[0].pillar_date(), helpers[1].pillar_date()],
        () => {
          [
            weights[0] * helpers[0].quote_error(),
            weights[1] * helpers[1].quote_error(),
          ]
        },
        accuracy=1.0e-10,
      ),
    )
    let discount1 = curve1.discount_time(0.3)
    @testkit.assert_close_percent(discount1, curve2.discount_time(0.3), 1.0e-13)
  })
}

///|
test "piecewiseyieldcurve.cpp::testGlobalBootstrapPenalty" {
  @observe.with_saved_settings(() => {
    if @coupons_swaps.usingAtParCoupons() {
      @observe.Settings::set(evaluation_date=Some(@time.Date::new(2019, 9, 26)))
      let calendar = pw_target()
      let helpers = pw_global_market_helpers(calendar)
      let dates = [
        (2020, 3, 31),
        (2020, 4, 30),
        (2020, 5, 29),
        (2020, 6, 30),
        (2020, 7, 31),
        (2020, 8, 31),
        (2020, 9, 30),
        (2020, 10, 30),
        (2020, 11, 30),
        (2020, 12, 31),
        (2021, 1, 29),
        (2021, 2, 26),
        (2021, 3, 31),
        (2021, 9, 30),
        (2022, 9, 30),
        (2023, 9, 29),
        (2024, 9, 30),
        (2025, 9, 30),
        (2026, 9, 30),
        (2027, 9, 30),
        (2028, 9, 29),
        (2029, 9, 28),
        (2030, 9, 30),
        (2031, 9, 30),
        (2034, 9, 29),
        (2039, 9, 30),
        (2044, 9, 30),
        (2049, 9, 30),
        (2054, 9, 30),
        (2059, 9, 30),
        (2064, 9, 30),
        (2069, 9, 30),
      ].map(row => @time.Date::new(row.0, row.1, row.2))
      let without_penalty = [
        -0.00373354, -0.00386194, -0.00395205, -0.00403303, -0.00408033, -0.00410875,
        -0.00411935, -0.00419161, -0.00424817, -0.00429923, -0.00428029, -0.00429178,
        -0.00434401, -0.00445243, -0.00448506, -0.0043369, -0.00407401, -0.00372752,
        -0.0033005, -0.00279139, -0.00225477, -0.00173422, -0.00123688, -0.00077236,
        0.00038550, 0.00144208, 0.00175947, 0.00172834, 0.00150757, 0.00121131, 0.00093384,
        0.00062891,
      ]
      let with_penalty = [
        -0.00377892, -0.00386127, -0.00394737, -0.00402914, -0.00409541, -0.00413252,
        -0.00415463, -0.00419484, -0.00424238, -0.00427875, -0.00429712, -0.00431898,
        -0.00436027, -0.00445297, -0.00448502, -0.00433694, -0.00407406, -0.00372755,
        -0.00330018, -0.00279133, -0.00225491, -0.00173429, -0.00123643, -0.00077298,
        0.00038547, 0.00144206, 0.00175948, 0.00172834, 0.00150756, 0.00121135, 0.00093379,
        0.00062895,
      ]
      let baseline = @piecewise.GlobalBootstrap::new(accuracy=1.0e-12)
      let penalized = @piecewise.GlobalBootstrap::with_additional(
        [],
        () => [],
        (times, data) => {
          Array::makei(times.length() - 1, i => {
            0.01 * (data[i + 1] - data[i]) / (times[i + 1] - times[i])
          })
        },
        accuracy=1.0e-12,
      )
      for
        (bootstrap, expected) in [
          (baseline, without_penalty),
          (penalized, with_penalty),
        ] {
        let curve : &@yield.YieldTermStructure = @piecewise.PiecewiseYieldCurve::new_with_settlement_days_global_bootstrap(
          2,
          calendar,
          helpers,
          pw_actual365(),
          traits=@piecewise.ForwardRate,
          interpolator=@piecewise.StandardBootstrapInterpolator::BackwardFlat,
          bootstrap~,
        )
        for i in 0..<dates.length() {
          assert_eq(helpers[i].pillar_date(), dates[i])
          let rate = curve
            .zero_rate_date(dates[i], pw_actual360(), @curvebase.Continuous)
            .rate()
          @testkit.assert_golden(rate, expected[i], atol=1.0e-6, rtol=0.0)
        }
      }
    }
  })
}

///|
test "piecewiseyieldcurve.cpp::testHelperDatesFromNonBusinessEvaluationDate" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 6, 20)
    @observe.Settings::set(evaluation_date=Some(today))
    let index = @ibor.Euribor6M::new().as_ibor_index()
    let calendar = @curvebase.Index::fixing_calendar(index)
    let fixing_days = @indexes.InterestRateIndex::fixing_days(index)
    let expected_spot = calendar.advance(today, fixing_days, @time.Days)
    let deposit = @helpers.DepositRateHelper::new(
      @quotes.Value(0.03),
      @time.Period::new(6, @time.Months),
      fixing_days,
      calendar,
      index.business_day_convention(),
      index.end_of_month(),
      @indexes.InterestRateIndex::day_counter(index),
    )
    assert_eq(
      @termstructures.BootstrapHelper::earliest_date(deposit),
      expected_spot,
    )
    let fra = @helpers.FraRateHelper::new_months_with_index(
      @quotes.Value(0.03),
      3,
      index,
    )
    let expected_fra = calendar.advance(
      expected_spot,
      3,
      @time.Months,
      convention=index.business_day_convention(),
      end_of_month=index.end_of_month(),
    )
    assert_eq(@termstructures.BootstrapHelper::earliest_date(fra), expected_fra)
    let bma = @indexes.BMAIndex::new()
    let libor = @ibor.USDLibor::new(@time.Period::new(3, @time.Months)).as_ibor_index()
    let joint = pw_joint_bma_calendar(bma, libor)
    let helper = @helpers.BMASwapRateHelper::new(
      @quotes.make_quote_handle(0.75),
      @time.Period::new(5, @time.Years),
      3,
      joint,
      @time.Period::new(3, @time.Months),
      @time.Following,
      pw_actual360(),
      bma,
      libor,
    )
    assert_eq(
      @termstructures.BootstrapHelper::earliest_date(helper),
      joint.advance(today, 3, @time.Days, convention=@time.Following),
    )
  })
}

///|
test "piecewiseyieldcurve.cpp::testIterativeBootstrapRetries" {
  @observe.with_saved_settings(() => {
    let asof = @time.Date::new(2019, 9, 25)
    @observe.Settings::set(evaluation_date=Some(asof))
    let dc = pw_actual365()
    let usd_dates = [
      (2019, 9, 25),
      (2019, 9, 26),
      (2019, 10, 8),
      (2019, 10, 16),
      (2019, 10, 22),
      (2019, 10, 30),
      (2019, 12, 2),
      (2019, 12, 31),
      (2020, 1, 29),
      (2020, 3, 2),
      (2020, 3, 31),
      (2020, 4, 29),
      (2020, 5, 29),
      (2020, 7, 1),
      (2020, 7, 29),
      (2020, 8, 31),
      (2020, 9, 30),
    ].map(row => @time.Date::new(row.0, row.1, row.2))
    let usd_dfs = [
      1.000000000, 0.999940837, 0.999309357, 0.998894646, 0.998574816, 0.998162528,
      0.996552511, 0.995197584, 0.993915264, 0.992530008, 0.991329696, 0.990179606,
      0.989005698, 0.987751691, 0.986703371, 0.985495036, 0.984413446,
    ]
    let interpolator = @piecewise.StandardBootstrapInterpolator::LogLinear
    let usd = @yield.InterpolatedDiscountCurve::with_interpolator(
      usd_dates,
      usd_dfs,
      dc,
      @piecewise.BootstrapInterpolator::factory(interpolator),
    )
    let usd_handle = test_yield_handle(usd)
    let spot = @quotes.make_quote_handle(56.881)
    let calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(
          market=@calendars.UnitedStatesMarket::GovernmentBond,
        ),
      ),
    )
    let start = calendar.advance(calendar.adjust(asof), 2, @time.Days)
    let instruments : Array[&@termstructures.BootstrapHelper] = []
    let dated : Array[&@termstructures.BootstrapHelper] = []
    for
      (length, units, points) in [
        (1, @time.Months, 8.5157),
        (2, @time.Months, 12.7180),
        (3, @time.Months, 17.8310),
        (6, @time.Months, 30.3680),
        (9, @time.Months, 45.5520),
        (1, @time.Years, 60.7370),
      ] {
      let tenor = @time.Period::new(length, units)
      let quote = @quotes.make_quote_handle(points)
      instruments.push(
        @helpers.FxSwapRateHelper::new(
          quote,
          spot,
          tenor,
          2,
          calendar,
          @time.Following,
          false,
          true,
          usd_handle,
        ),
      )
      dated.push(
        @helpers.FxSwapRateHelper::with_dates(
          quote,
          spot,
          start,
          calendar.advance_period(start, tenor),
          true,
          usd_handle,
        ),
      )
    }
    let default_curve : &@yield.YieldTermStructure = pw_curve(
      asof,
      instruments,
      dc,
      @piecewise.Discount,
      interpolator,
    )
    let spot_date = @time.Date::new(2019, 9, 27)
    let failure = Ok(default_curve.discount(spot_date)) catch {
      error => Err(error)
    }
    guard failure is Err(error) else {
      fail("expected bootstrap to require retries")
    }
    assert_true(
      error.message().contains("1st iteration: failed at 1st alive instrument"),
    )
    let bootstrap = @piecewise.IterativeBootstrap::new(max_attempts=5)
    let curve = @piecewise.PiecewiseYieldCurve::new(
      asof,
      instruments,
      dc,
      traits=@piecewise.Discount,
      interpolator~,
      bootstrap~,
    )
    let curve_view : &@yield.YieldTermStructure = curve
    let spot_df = curve_view.discount(spot_date)
    let year_date = @time.Date::new(2020, 9, 28)
    let usd_curve = usd_handle.get()
    let fwd = spot_df *
      spot.get().value() /
      curve_view.discount(year_date) /
      (usd_curve.discount(spot_date) / usd_curve.discount(year_date))
    @testkit.assert_golden(
      fwd,
      spot.get().value() + 60.7370,
      atol=1.0e-10,
      rtol=0.0,
    )
    let dated_curve = @piecewise.PiecewiseYieldCurve::new(
      asof,
      dated,
      dc,
      traits=@piecewise.Discount,
      interpolator~,
      bootstrap~,
    )
    let dates = curve.dates()
    assert_eq(dates, dated_curve.dates())
    let dated_view : &@yield.YieldTermStructure = dated_curve
    for date in dates {
      @testkit.assert_close_percent(
        curve_view.discount(date),
        dated_view.discount(date),
        1.0e-6,
      )
    }
  })
}

///|
test "piecewiseyieldcurve.cpp::testJpyLibor" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2007, 10, 4)
    @observe.Settings::set(evaluation_date=Some(today))
    let japan = @time.Calendar::new(
      implementation=Some(@calendars.Japan::new()),
    )
    let settlement = japan.advance(today, 2, @time.Days)
    let tenor = @time.Period::new(6, @time.Months)
    let index = @ibor.JPYLibor::new(tenor).as_ibor_index()
    let helpers = pw_swap_helpers(japan, index)
    let handle = test_yield_handle(
      pw_curve(
        settlement,
        helpers,
        pw_actual360(),
        @piecewise.Discount,
        @piecewise.StandardBootstrapInterpolator::LogLinear,
      ),
    )
    let linked = @ibor.JPYLibor::new(tenor, forwarding=handle).as_ibor_index()
    pw_check_swaps(settlement, linked, calendar=japan)
  })
}

///|
test "piecewiseyieldcurve.cpp::testLargeRates" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2017, 10, 12)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.WeekendsOnly::new()),
    )
    let dc = @daycounters.Actual360::new().to_day_counter()
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    for
      entry in [
        (1, @time.Weeks, 2.418633),
        (2, @time.Weeks, 1.361540),
        (3, @time.Weeks, 1.195362),
        (1, @time.Months, 0.829009),
      ] {
      let (length, units, rate) = entry
      helpers.push(
        @helpers.DepositRateHelper::new(
          @quotes.Value(rate),
          @time.Period::new(length, units),
          0,
          calendar,
          @time.Following,
          false,
          dc,
        ),
      )
    }
    let curve = @piecewise.PiecewiseYieldCurve::new(
      today,
      helpers,
      dc,
      traits=@piecewise.ForwardRate,
      interpolator=@piecewise.StandardBootstrapInterpolator::BackwardFlat,
      bootstrap=@piecewise.IterativeBootstrap::new(max_value=3.0),
    )
    let _ = @yield.YieldTermStructure::discount_time(curve, 0.01)
    let _ = @yield.YieldTermStructure::discount_time(curve, 0.01)
  })
}

///|
test "piecewiseyieldcurve.cpp::testLiborFixing" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars()
    let helpers = vars.instruments[pw_deposit_data.length():].to_owned()
    let curve = pw_curve(
      vars.settlement,
      helpers,
      vars.day_counter,
      @piecewise.Discount,
      @piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    let index = @ibor.Euribor6M::new(forwarding=test_yield_handle(curve)).as_ibor_index()
    let name = @curvebase.Index::name(index)
    let manager = @curvebase.IndexManager::instance()
    let original = manager.get_history(name)
    let history = @fixings.TimeSeries::from_dates(
      original.dates(),
      original.values(),
    )
    defer manager.set_history(name, history)
    @curvebase.Index::clear_fixings(index)
    pw_check_swaps(vars.settlement, index)
    let observer = @observe.Node::new()
    observer.register_with(@observe.Observable::node(curve))
    let revision = observer.verify()
    @curvebase.Index::add_fixing(index, vars.today, 0.0425)
    assert_true(observer.verify() > revision)
    pw_check_swaps(vars.settlement, index)
  })
}
