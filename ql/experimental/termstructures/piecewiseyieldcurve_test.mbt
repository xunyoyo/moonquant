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
fn pw_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(@observe.Observable::node)
  handle.link_to(Some(curve))
  handle
}

///|
struct PiecewiseYieldCurveVars {
  today : @time.Date
  settlement : @time.Date
  calendar : @time.Calendar
  day_counter : @time.DayCounter
  instruments : Array[&@bootstrap.BootstrapHelper]
  rates : Array[@quotes.SimpleQuote]
}

///|
fn piecewise_yield_curve_vars(
  today~ : @time.Date = @time.Date::new(2024, 1, 9),
) -> PiecewiseYieldCurveVars raise @base.QlError {
  let calendar = pw_target()
  let today = calendar.adjust(today)
  @observe.Settings::set(evaluation_date=Some(today))
  let settlement = calendar.advance(today, 2, @time.Days)
  let day_counter = pw_actual360()
  let instruments : Array[&@bootstrap.BootstrapHelper] = []
  let rates = []
  for (length, units, rate) in pw_deposit_data {
    let index = @ibor.Euribor::new(@time.Period::new(length, units)).as_ibor_index()
    instruments.push(
      @helpers.DepositRateHelper::with_index(pw_quote(rates, rate), index),
    )
  }
  let index = @ibor.Euribor6M::new().as_ibor_index()
  for (years, rate) in pw_swap_data {
    instruments.push(
      @helpers.SwapRateHelper::with_index(
        pw_quote(rates, rate),
        @time.Period::new(years, @time.Years),
        calendar,
        @time.Annual,
        @time.Unadjusted,
        pw_bond_basis(),
        index,
      ),
    )
  }
  { today, settlement, calendar, day_counter, instruments, rates, }
}

///|
fn pw_quote(
  rates : Array[@quotes.SimpleQuote],
  value : Double,
) -> @quotes.QuoteHandleInput {
  let quote = @quotes.SimpleQuote::new(Some(value))
  rates.push(quote)
  @quotes.ExistingHandle(@quotes.quote_handle(quote))
}

///|
fn pw_curve(
  reference_date : @time.Date,
  helpers : Array[&@bootstrap.BootstrapHelper],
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
  tolerance : Double,
) -> Unit raise {
  for (years, rate) in pw_swap_data {
    let swap = pw_swap_builder(
      @time.Period::new(years, @time.Years),
      index,
      settlement,
    ).build()
    pw_close(@swapbase.FixedVsFloatingSwap::fair_rate(swap), rate, tolerance)
  }
}

///|
fn pw_check_deposits(
  today : @time.Date,
  handle : @observe.Handle[&@yield.YieldTermStructure],
  tolerance : Double,
) -> Unit raise {
  for (length, units, rate) in pw_deposit_data {
    let index = @ibor.Euribor::new(
      @time.Period::new(length, units),
      forwarding=handle,
    )
    pw_close(@curvebase.Index::fixing(index, today), rate, tolerance)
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
fn pw_check_curve_consistency(
  vars : PiecewiseYieldCurveVars,
  traits : @piecewise.PiecewiseYieldCurveTraits,
  interpolator : &@piecewise.BootstrapInterpolator,
  tolerance : Double,
  local_interpolator : @interpolations.ConvexMonotone?,
) -> Unit raise {
  let curve = pw_consistency_curve(
    vars.settlement,
    vars.instruments,
    vars.day_counter,
    traits,
    interpolator,
    local_interpolator,
  )
  let handle = pw_handle(curve)
  pw_check_deposits(vars.today, handle, tolerance)
  let six_months = @ibor.Euribor6M::new(forwarding=handle).as_ibor_index()
  pw_check_swaps(vars.settlement, six_months, tolerance)

  let bond_data : Array[(Int32, @time.TimeUnit, Int32, Double, Double)] = [
    (6, Months, 5, 4.75, 101.320),
    (1, Years, 3, 2.75, 100.590),
    (2, Years, 5, 5.00, 105.650),
    (5, Years, 11, 5.50, 113.610),
    (10, Years, 11, 3.75, 104.070),
  ]
  let dc = @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
  let bond_helpers : Array[&@bootstrap.BootstrapHelper] = []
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
      pw_consistency_curve(
        vars.settlement,
        bond_helpers,
        vars.day_counter,
        traits,
        interpolator,
        local_interpolator,
      ),
    ),
  )
  let bond_engine = @bonds.DiscountingBondEngine::new(discount_curve=handle)
  for (bond, price) in bonds {
    @bonds.set_bond_pricing_engine(bond, bond_engine)
    pw_close(bond.clean_price(), price, tolerance)
  }

  let index = @ibor.Euribor3M::new(forwarding=handle).as_ibor_index()
  for indexed in [true, false] {
    let helpers : Array[&@bootstrap.BootstrapHelper] = []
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
          pillar=@bootstrap.LastRelevantDate,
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
          traits,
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
      pw_close(fra.forward_rate().rate(), rate, tolerance)
    }
  }

  for asx in [false, true] {
    let row_rates = [4.581, 4.573, 4.557]
    let mut date = vars.today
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
    let helpers : Array[&@bootstrap.BootstrapHelper] = []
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
          traits,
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
      pw_close(fra.forward_rate().rate(), rate, tolerance)
    }
  }
}

///|
fn pw_check_bma_consistency(
  date : @time.Date,
  traits : @piecewise.PiecewiseYieldCurveTraits,
  interpolator : &@piecewise.BootstrapInterpolator,
  tolerance : Double,
  local_interpolator : @interpolations.ConvexMonotone?,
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
  let risk_free = pw_handle(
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
  let helpers : Array[&@bootstrap.BootstrapHelper] = []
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
  let handle = pw_handle(
    pw_consistency_curve(
      today,
      helpers,
      pw_actual360(),
      traits,
      interpolator,
      local_interpolator,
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
    pw_close(swap.fairLiborFraction(), fraction / 100.0, tolerance)
  }
}

///|
fn pw_close(
  actual : Double,
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
}

///|
fn pw_consistency_curve(
  reference : @time.Date,
  helpers : Array[&@bootstrap.BootstrapHelper],
  dc : @time.DayCounter,
  traits : @piecewise.PiecewiseYieldCurveTraits,
  interpolator : &@piecewise.BootstrapInterpolator,
  local_interpolator : @interpolations.ConvexMonotone?,
) -> @piecewise.PiecewiseYieldCurve raise @base.QlError {
  match local_interpolator {
    Some(interpolator) =>
      @piecewise.PiecewiseYieldCurve::new_with_local_bootstrap(
        reference,
        helpers,
        dc,
        traits~,
        interpolator~,
        bootstrap=@bootstrap.LocalBootstrap::new(),
      )
    None => pw_curve(reference, helpers, dc, traits, interpolator)
  }
}

///|
struct PwSplineInterpolator(@interpolations.Cubic)

///|
impl @piecewise.BootstrapInterpolator for PwSplineInterpolator with fn global(_) {
  @interpolations.CUBIC_GLOBAL
}

///|
impl @piecewise.BootstrapInterpolator for PwSplineInterpolator with fn required_points(
  _,
) {
  @interpolations.CUBIC_REQUIRED_POINTS
}

///|
impl @piecewise.BootstrapInterpolator for PwSplineInterpolator with fn factory(
  self,
) {
  @interpolations.InterpolationFactory::with_update_flag((x, y, update) => {
    self.0.interpolate(x, y, update~)
  })
}

///|
fn pw_run_consistency(
  traits : @piecewise.PiecewiseYieldCurveTraits,
  interpolator : &@piecewise.BootstrapInterpolator,
  tolerance~ : Double = 1.0e-9,
  bma_tolerance~ : Double = 1.0e-9,
  local_interpolator? : @interpolations.ConvexMonotone,
) -> Unit raise {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars()
    pw_check_curve_consistency(
      vars, traits, interpolator, tolerance, local_interpolator,
    )
    pw_check_bma_consistency(
      vars.today,
      traits,
      interpolator,
      bma_tolerance,
      local_interpolator,
    )
  }) catch {
    @base.QlError::_ as error => fail(error.message())
    error => raise error
  }
}

///|
test "piecewiseyieldcurve.cpp::testLogLinearDiscountConsistency" {
  pw_run_consistency(
    @piecewise.Discount,
    @piecewise.StandardBootstrapInterpolator::LogLinear,
  )
}

///|
test "piecewiseyieldcurve.cpp::testLinearDiscountConsistency" {
  pw_run_consistency(
    @piecewise.Discount,
    @piecewise.StandardBootstrapInterpolator::Linear,
  )
}

///|
test "piecewiseyieldcurve.cpp::testLinearZeroConsistency" {
  pw_run_consistency(
    @piecewise.ZeroYield,
    @piecewise.StandardBootstrapInterpolator::Linear,
  )
}

///|
test "piecewiseyieldcurve.cpp::testSplineZeroConsistency" {
  let cubic = @interpolations.Cubic::new(
    approximation=@interpolations.Spline,
    monotonic=true,
    left_condition=@interpolations.SecondDerivative,
    left_condition_value=0.0,
    right_condition=@interpolations.SecondDerivative,
    right_condition_value=0.0,
  )
  pw_run_consistency(@piecewise.ZeroYield, PwSplineInterpolator(cubic))
}

///|
test "piecewiseyieldcurve.cpp::testLinearForwardConsistency" {
  pw_run_consistency(
    @piecewise.ForwardRate,
    @piecewise.StandardBootstrapInterpolator::Linear,
  )
}

///|
test "piecewiseyieldcurve.cpp::testLocalBootstrapConsistency" {
  let convex = @interpolations.ConvexMonotone::new()
  pw_run_consistency(
    @piecewise.ForwardRate,
    @piecewise.StandardBootstrapInterpolator::ConvexMonotone(convex),
    tolerance=1.0e-6,
    bma_tolerance=1.0e-7,
    local_interpolator=convex,
  )
}

///|
fn pw_fra_helpers(
  index : @indexes.IborIndex,
  indexed : Bool,
) -> Array[&@bootstrap.BootstrapHelper] raise @base.QlError {
  [
    for (months, rate) in pw_fra_data => {
      @helpers.FraRateHelper::new_months(
        @quotes.Value(rate),
        months,
        months + 3,
        @indexes.InterestRateIndex::fixing_days(index),
        @curvebase.Index::fixing_calendar(index),
        index.business_day_convention(),
        index.end_of_month(),
        @indexes.InterestRateIndex::day_counter(index),
        pillar=@bootstrap.LastRelevantDate,
        use_indexed_coupon=indexed,
      )
    }
  ]
}

///|
test "piecewiseyieldcurve.cpp::testParFraRegression" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars(today=@time.Date::new(2023, 2, 23))
    let prototype = @ibor.Euribor3M::new().as_ibor_index()
    let helpers = pw_fra_helpers(prototype, false)
    let handle = pw_handle(
      pw_curve(
        vars.settlement,
        helpers,
        pw_actual360(),
        @piecewise.ZeroYield,
        @piecewise.StandardBootstrapInterpolator::Linear,
      ),
    )
    let index = prototype.clone(handle)
    for (months, rate) in pw_fra_data {
      let start = pw_fra_date(vars, index, months)
      let end = pw_fra_date(vars, index, months + 3)
      let fra = @forwards.ForwardRateAgreement::with_maturity_date(
        index,
        start,
        end,
        @valuation.Long,
        rate,
        100.0,
        discount_curve=handle,
      )
      pw_close(fra.forward_rate().rate(), rate, 1.0e-6)
    }
  })
}

///|
test "piecewiseyieldcurve.cpp::testObservability" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars()
    let curve = @piecewise.PiecewiseYieldCurve::new_with_settlement_days(
      2,
      vars.calendar,
      vars.instruments,
      pw_actual360(),
      traits=@piecewise.Discount,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    @observe.LazyObjectBehavior::forward_first_notification_only(curve)
    let observer = @observe.Node::new()
    observer.register_with(@observe.Observable::node(curve))
    for i, quote in vars.rates {
      let pillar = @bootstrap.BootstrapHelper::pillar_date(vars.instruments[i])
      let time = pw_actual360().year_fraction(vars.settlement, pillar)
      let discount = @yield.YieldTermStructure::discount_time(curve, time)
      let before = observer.verify()
      let value = @quotes.Quote::value(quote)
      quote.set_value(value * 1.01)
      assert_true(
        observer.verify() > before,
        msg="observer was not notified of an underlying rate change",
      )
      assert_true(
        @yield.YieldTermStructure::discount_time(curve, time, extrapolate=true) !=
        discount,
      )
      quote.set_value(@quotes.Quote::value(quote) / 1.01)
    }
    let _ = curve.max_date()
    let before = observer.verify()
    @observe.Settings::set(
      evaluation_date=Some(vars.calendar.advance(vars.today, 15, @time.Days)),
    )
    let after = observer.verify()
    assert_true(
      after > before,
      msg="observer was not notified of an evaluation date change",
    )
    assert_false(@observe.LazyObjectBehavior::is_calculated(curve))
    @observe.Settings::set(evaluation_date=Some(vars.today))
    // K0046 maps notification-time sampling to pull-based revisions.
    // The second date change leaves the curve invalidated until queried.
    assert_false(@observe.LazyObjectBehavior::is_calculated(curve))
    let _ = curve.max_date()
    assert_true(@observe.LazyObjectBehavior::is_calculated(curve))
    assert_eq(@curvebase.TermStructure::reference_date(curve), vars.settlement)
  })
}

///|
test "piecewiseyieldcurve.cpp::testSwapRateHelperLastRelevantDate" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2016, 12, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let flat = pw_handle(
      @yield.FlatForward::with_rate(today, 0.02, pw_actual365()),
    )
    let libor = @ibor.USDLibor::new(
      @time.Period::new(3, @time.Months),
      forwarding=flat,
    ).as_ibor_index()
    let calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(
          market=@calendars.UnitedStatesMarket::GovernmentBond,
        ),
      ),
    )
    let helper = @helpers.SwapRateHelper::with_index(
      @quotes.Value(0.02),
      @time.Period::new(50, @time.Years),
      calendar,
      @time.Semiannual,
      @time.ModifiedFollowing,
      pw_bond_basis(),
      libor,
    )
    let curve = pw_curve(
      today,
      [helper],
      pw_actual365(),
      @piecewise.Discount,
      @piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    let _ = @yield.YieldTermStructure::discount_time(curve, 1.0)
  })
}

///|
test "piecewiseyieldcurve.cpp::testSwapRateHelperSpotDate" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2019, 10, 10)))
    let libor = @ibor.USDLibor::new(@time.Period::new(3, @time.Months)).as_ibor_index()
    let calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(
          market=@calendars.UnitedStatesMarket::GovernmentBond,
        ),
      ),
    )
    let helper = @helpers.SwapRateHelper::with_index(
      @quotes.Value(0.02),
      @time.Period::new(5, @time.Years),
      calendar,
      @time.Semiannual,
      @time.ModifiedFollowing,
      pw_bond_basis(),
      libor,
    )
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2019, 10, 11)))
    assert_eq(
      @swapbase.Swap::start_date(helper.swap()),
      @time.Date::new(2019, 10, 15),
    )
  })
}

///|
test "piecewiseyieldcurve.cpp::testSwapHelpersWithOnceFrequency" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2024, 1, 9)))
    let tenor = @time.Period::new(4, @time.Weeks)
    let dc = pw_actual360()
    let mexico = @time.Calendar::new(
      implementation=Some(@calendars.Mexico::new()),
    )
    let index = @indexes.IborIndex::new(
      "TestIndex",
      tenor,
      1,
      @currencies.mxn_currency(),
      mexico,
      @time.Following,
      false,
      dc,
    )
    let rate = @quotes.Value(0.02)
    let _ = @helpers.SwapRateHelper::with_index(
      rate,
      tenor,
      mexico,
      @time.Once,
      @time.Following,
      dc,
      index,
    )
    let _ = @helpers.OISRateHelper::new(
      rate,
      2,
      tenor,
      @ibor.Estr::new().as_overnight_index(),
      payment_convention=@time.Following,
      payment_frequency=@time.Once,
    )
  })
}

///|
test "piecewiseyieldcurve.cpp::testSwapRateHelperWithCouponPricer" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2020, 6, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = pw_target()
    let quotes = [(2, 0.015), (5, 0.020), (10, 0.025), (20, 0.030)]
    let vol_curve = @optionlet.ConstantOptionletVolatility::with_reference_date(
      today,
      calendar,
      @time.Following,
      0.20,
      pw_actual365(),
    )
    let vol : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    vol.link_to(Some(vol_curve))
    let pricer : &@coupons_swaps.FloatingRateCouponPricer = @coupons_swaps.BlackIborCouponPricer::new(
      volatility=vol,
    )
    let projected : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let index = @ibor.Euribor6M::new(forwarding=projected).as_ibor_index()
    let helpers : Array[&@bootstrap.BootstrapHelper] = []
    for (years, rate) in quotes {
      let helper = @helpers.SwapRateHelper::with_index(
        @quotes.Value(rate),
        @time.Period::new(years, @time.Years),
        calendar,
        @time.Annual,
        @time.ModifiedFollowing,
        pw_bond_basis(),
        index,
        coupon_pricer=Some(pricer),
      )
      for flow in @swapbase.FixedVsFloatingSwap::floating_leg(helper.swap()) {
        guard @coupons_swaps.as_floating_rate_coupon(flow) is Some(coupon) else {
          fail("expected a floating rate coupon")
        }
        guard @coupons_swaps.FloatingRateCoupon::pricer(coupon) is Some(actual) else {
          fail("coupon pricer was not attached")
        }
        assert_true(
          physical_equal(
            @observe.Observable::node(actual),
            @observe.Observable::node(pricer),
          ),
        )
      }
      helpers.push(helper)
    }
    projected.link_to(
      Some(
        pw_curve(
          today,
          helpers,
          pw_actual365(),
          @piecewise.Discount,
          @piecewise.StandardBootstrapInterpolator::LogLinear,
        ),
      ),
    )
    for (years, rate) in quotes {
      let swap = @coupons_swaps.MakeVanillaSwap::new(
          @time.Period::new(years, @time.Years),
          index,
          fixed_rate=rate,
        )
        .with_discounting_term_structure(projected)
        .with_fixed_leg_day_count(pw_bond_basis())
        .with_fixed_leg_tenor(@time.Period::new(1, @time.Years))
        .with_fixed_leg_convention(@time.ModifiedFollowing)
        .with_fixed_leg_termination_date_convention(@time.ModifiedFollowing)
        .with_fixed_leg_calendar(calendar)
        .with_fixed_leg_end_of_month(value=false)
        .with_floating_leg_calendar(calendar)
        .with_floating_leg_end_of_month(value=false)
        .build()
      @coupons_swaps.setCouponPricer(
        @swapbase.FixedVsFloatingSwap::floating_leg(swap),
        pricer,
      )
      pw_close(@valuation.Instrument::npv(swap), 0.0, 1.0e-6)
    }
  })
}

///|
fn pw_global_discount_curve(
  reference : @time.Date,
  helpers : Array[&@bootstrap.BootstrapHelper],
  day_counter : @time.DayCounter,
  bootstrap : @piecewise.GlobalBootstrap,
) -> @piecewise.PiecewiseYieldCurve raise @base.QlError {
  @piecewise.PiecewiseYieldCurve::new_with_global_bootstrap(
    reference,
    helpers,
    day_counter,
    traits=@piecewise.Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
    bootstrap~,
  )
}

///|
struct PwFuturesVariables {
  quotes : @piecewise.SimpleQuoteVariables
  adjustments : Array[@derived.FuturesConvAdjustmentQuote]
}

///|
impl @piecewise.AdditionalBootstrapVariables for PwFuturesVariables with fn initialize(
  self,
  valid_data,
) raise {
  @piecewise.AdditionalBootstrapVariables::initialize(self.quotes, valid_data)
}

///|
impl @piecewise.AdditionalBootstrapVariables for PwFuturesVariables with fn update(
  self,
  values,
) raise {
  @piecewise.AdditionalBootstrapVariables::update(self.quotes, values)
  // QuantLib pushes this invalidation from SimpleQuote to each adjustment.
  // The baseline quote exposes its cache reset through update().
  for adjustment in self.adjustments {
    adjustment.update()
  }
}

///|
test "piecewiseyieldcurve.cpp::testGlobalBootstrapVariables" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars(today=@time.Date::new(2019, 9, 25))
    let curve = pw_global_discount_curve(
      vars.settlement,
      vars.instruments,
      pw_actual365(),
      @piecewise.GlobalBootstrap::new(),
    )
    let helpers = vars.instruments.copy()
    let first_swap = helpers.remove(pw_deposit_data.length())
    let index = @ibor.Euribor3M::new().as_ibor_index()
    let mut imm_date = vars.today
    let volatility = @quotes.SimpleQuote::new(None)
    let vol_handle = @quotes.quote_handle(volatility)
    let mean_reversion = @quotes.make_quote_handle(0.03)
    let adjustments = []
    for rate in [4.581, 4.573, 4.557] {
      let price = @quotes.make_quote_handle(100.0 - rate)
      imm_date = @futures_codes.IMM::next_date(date=imm_date)
      if @indexes.InterestRateIndex::fixing_date(index, imm_date) < vars.today {
        imm_date = @futures_codes.IMM::next_date(date=imm_date)
      }
      let adjustment = @derived.FuturesConvAdjustmentQuote::new(
        index, imm_date, price, vol_handle, mean_reversion,
      )
      adjustments.push(adjustment)
      let handle : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(
        @observe.Observable::node,
      )
      handle.link_to(Some(adjustment), register_as_observer=false)
      helpers.push(
        @helpers.FuturesRateHelper::with_index(
          @quotes.ExistingHandle(price),
          imm_date,
          index,
          convexity_adjustment=@quotes.ExistingHandle(handle),
          futures_type=@instruments.Futures::IMM,
        ),
      )
    }
    let quotes = @piecewise.SimpleQuoteVariables::new(
      [volatility],
      initial_guesses=[1.0],
      lower_bounds=[0.0],
    )
    let variables = PwFuturesVariables::{ quotes, adjustments, }
    let bootstrap = @piecewise.GlobalBootstrap::with_additional_fixed_penalties(
      [first_swap],
      () => [],
      () => [1.0e4 * @bootstrap.BootstrapHelper::quote_error(first_swap)],
      accuracy=1.0e-12,
      additional_variables=variables,
    )
    let futures_curve = pw_global_discount_curve(
      vars.settlement,
      helpers,
      pw_actual365(),
      bootstrap,
    )
    assert_true(curve.dates() != futures_curve.dates())
    for helper in vars.instruments {
      let pillar = @bootstrap.BootstrapHelper::pillar_date(helper)
      @testkit.assert_close_percent(
        @yield.YieldTermStructure::discount(curve, pillar),
        @yield.YieldTermStructure::discount(futures_curve, pillar),
        1.0e-6,
      )
    }
  }) catch {
    @base.QlError::_ as error => fail(error.message())
    error => raise error
  }
}

///|
fn pw_multi_curve_swap_helper(
  rate : @quotes.QuoteHandleInput,
  years : Int32,
  index : @indexes.IborIndex,
  discount : @observe.Handle[&@yield.YieldTermStructure],
) -> @helpers.SwapRateHelper raise @base.QlError {
  @helpers.SwapRateHelper::with_index(
    rate,
    @time.Period::new(years, @time.Years),
    @curvebase.Index::fixing_calendar(index),
    @time.Annual,
    @time.Following,
    pw_bond_basis(),
    index,
    discounting_curve=discount,
  )
}

///|
fn pw_check_multi_curve_swap(
  years : Int32,
  index : @indexes.IborIndex,
  rate : Double,
  discount : @observe.Handle[&@yield.YieldTermStructure],
) -> Unit raise {
  let swap = @coupons_swaps.MakeVanillaSwap::new(
      @time.Period::new(years, @time.Years),
      index,
      fixed_rate=rate,
    )
    .with_settlement_days(@indexes.InterestRateIndex::fixing_days(index))
    .with_fixed_leg_day_count(pw_bond_basis())
    .with_fixed_leg_tenor(@time.Period::new(1, @time.Years))
    .with_fixed_leg_convention(@time.Following)
    .with_fixed_leg_termination_date_convention(@time.Following)
    .build()
  @swapbase.set_swap_pricing_engine(
    swap,
    @swapbase.DiscountingSwapEngine::new(discount_curve=discount),
  )
  pw_close(@valuation.Instrument::npv(swap), 0.0, 1.0e-10)
}

///|
fn pw_forward_swap_schedule(
  start : @time.Date,
  maturity : @time.Date,
  index : @indexes.IborIndex,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.MakeSchedule::new()
  .from(start)
  .to(maturity)
  .with_tenor(@indexes.InterestRateIndex::tenor(index))
  .with_calendar(@curvebase.Index::fixing_calendar(index))
  .with_convention(index.business_day_convention())
  .end_of_month(flag=index.end_of_month())
  .forwards()
  .build()
}

///|
test "piecewiseyieldcurve.cpp::testMultiCurveTwoPiecewiseYieldCurves" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars(today=@time.Date::new(2025, 10, 23))
    let accuracy = 1.0e-10
    let discount = pw_handle(
      @yield.FlatForward::with_rate(vars.settlement, 0.02, pw_actual360()),
    )
    let projection_3m : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let projection_6m : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let index_3m = @ibor.Euribor3M::new(forwarding=projection_3m).as_ibor_index()
    let index_6m = @ibor.Euribor6M::new(forwarding=projection_6m).as_ibor_index()
    let calendar = @curvebase.Index::fixing_calendar(index_3m)
    let fixing_days = @indexes.InterestRateIndex::fixing_days(index_3m)
    let convention = index_3m.business_day_convention()
    let eom = index_3m.end_of_month()
    let rate = @quotes.ExistingHandle(@quotes.make_quote_handle(0.03))
    let spread = @quotes.ExistingHandle(@quotes.make_quote_handle(0.0020))
    let helpers_3m : Array[&@bootstrap.BootstrapHelper] = []
    let helpers_6m : Array[&@bootstrap.BootstrapHelper] = []
    for months in 1..<=9 {
      helpers_3m.push(
        @helpers.FraRateHelper::new_months(
          rate,
          months,
          months + 3,
          fixing_days,
          calendar,
          convention,
          eom,
          @indexes.InterestRateIndex::day_counter(index_3m),
          pillar=@bootstrap.LastRelevantDate,
        ),
      )
    }
    let basis_helper = (tenor, bootstrap_base) => {
      @termstructures.IborIborBasisSwapRateHelper::new(
        spread,
        tenor,
        fixing_days,
        calendar,
        convention,
        eom,
        Some(index_3m),
        Some(index_6m),
        discount,
        bootstrap_base,
      )
    }
    for years in 2..<=10 {
      helpers_3m.push(basis_helper(@time.Period::new(years, @time.Years), true))
    }
    for i in 1..<=3 {
      helpers_6m.push(
        basis_helper(@time.Period::new(i * 6, @time.Months), false),
      )
    }
    for years in 2..<=10 {
      helpers_6m.push(
        pw_multi_curve_swap_helper(rate, years, index_6m, discount),
      )
    }
    let curve_3m = pw_global_discount_curve(
      vars.today,
      helpers_3m,
      pw_actual360(),
      @piecewise.GlobalBootstrap::new(accuracy~),
    )
    let curve_6m = pw_global_discount_curve(
      vars.today,
      helpers_6m,
      pw_actual360(),
      @piecewise.GlobalBootstrap::new(accuracy~),
    )
    let multi = @piecewise.MultiCurve::new(accuracy~)
    let discount_3m = multi.add_bootstrapped_curve(projection_3m, curve_3m)
    let _ = multi.add_bootstrapped_curve(projection_6m, curve_6m)
    let start = calendar.advance(vars.today, fixing_days, @time.Days)
    for months in 1..<=9 {
      let fra_start = calendar.advance(
        start,
        months,
        @time.Months,
        convention~,
        end_of_month=eom,
      )
      let fra = @forwards.ForwardRateAgreement::new(
        index_3m,
        fra_start,
        @valuation.Long,
        0.03,
        1.0,
        discount_curve=discount_3m,
      )
      @testkit.assert_close_percent(fra.forward_rate().rate(), 0.03, 1.0e-10)
    }
    let basis_tenors = [
      for years in 2..<=10 => @time.Period::new(years, @time.Years)
    ]
    for i in 1..<=3 {
      basis_tenors.push(@time.Period::new(i * 6, @time.Months))
    }
    for tenor in basis_tenors {
      let maturity = calendar.advance_period(start, tenor, convention~)
      let base_leg = @coupons_swaps.IborLeg::new(
          pw_forward_swap_schedule(start, maturity, index_3m),
          index_3m,
        )
        .with_spread(0.0020)
        .with_notional(1.0)
        .build()
      let other_leg = @coupons_swaps.IborLeg::new(
          pw_forward_swap_schedule(start, maturity, index_6m),
          index_6m,
        )
        .with_notional(1.0)
        .build()
      let swap = @swapbase.SwapBase::new(base_leg, other_leg)
      @swapbase.set_swap_pricing_engine(
        swap,
        @swapbase.DiscountingSwapEngine::new(discount_curve=discount),
      )
      pw_close(@valuation.Instrument::npv(swap), 0.0, 1.0e-10)
    }
    for years in 2..<=10 {
      pw_check_multi_curve_swap(years, index_6m, 0.03, discount)
    }
  }) catch {
    @base.QlError::_ as error => fail(error.message())
    error => raise error
  }
}

///|
test "piecewiseyieldcurve.cpp::testMultiCurvePiecewiseYieldCurveAndSpreadedCurve" {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars(today=@time.Date::new(2025, 10, 23))
    let accuracy = 1.0e-10
    let projection : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let ois : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let index = @ibor.Euribor3M::new(forwarding=projection).as_ibor_index()
    let rate = @quotes.ExistingHandle(@quotes.make_quote_handle(0.03))
    let spread = @quotes.make_quote_handle(-0.01)
    let helpers : Array[&@bootstrap.BootstrapHelper] = []
    for years in 1..<=10 {
      helpers.push(pw_multi_curve_swap_helper(rate, years, index, ois))
    }
    let curve = pw_global_discount_curve(
      vars.today,
      helpers,
      pw_actual360(),
      @piecewise.GlobalBootstrap::new(accuracy~),
    )
    let multi = @piecewise.MultiCurve::new(accuracy~)
    let projected = multi.add_bootstrapped_curve(projection, curve)
    let spreaded = @yield.ZeroSpreadedTermStructure::new(projection, spread)
    let discounted = multi.add_non_bootstrapped_curve(ois, spreaded)
    let ois_rate = @yield.YieldTermStructure::zero_rate(
      discounted.get(),
      1.0,
      @curvebase.Continuous,
    )
    let projected_rate = @yield.YieldTermStructure::zero_rate(
      projected.get(),
      1.0,
      @curvebase.Continuous,
    )
    @testkit.assert_close_percent(
      ois_rate.rate() - projected_rate.rate(),
      -0.01,
      1.0e-10,
    )
    for years in 1..<=10 {
      pw_check_multi_curve_swap(years, index, 0.03, discounted)
    }
  }) catch {
    @base.QlError::_ as error => fail(error.message())
    error => raise error
  }
}

///|
fn pw_check_spread_curve(global_bootstrap : Bool) -> Unit raise {
  @observe.with_saved_settings(() => {
    let vars = piecewise_yield_curve_vars(today=@time.Date::new(2019, 9, 23))
    let dc = pw_actual365()
    let base = pw_curve(
      vars.settlement,
      vars.instruments,
      dc,
      @piecewise.Discount,
      @piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    @curvebase.TermStructure::enable_extrapolation(base)
    let base_handle = pw_handle(base)
    let rows = [
      (1, 4.44),
      (3, 4.55),
      (6, 4.81),
      (9, 5.01),
      (15, 5.25),
      (30, 5.36),
    ]
    let prototype = @ibor.Euribor3M::new().as_ibor_index()
    let helpers : Array[&@bootstrap.BootstrapHelper] = []
    for (years, rate) in rows {
      helpers.push(
        @helpers.SwapRateHelper::with_index(
          @quotes.Value(rate / 100.0),
          @time.Period::new(years, @time.Years),
          vars.calendar,
          @time.Annual,
          @time.Unadjusted,
          pw_bond_basis(),
          prototype,
        ),
      )
    }
    let interpolator = @piecewise.StandardBootstrapInterpolator::LogLinear
    let curve = if global_bootstrap {
      @piecewise.PiecewiseSpreadYieldCurve::new_with_global_bootstrap(
        base_handle,
        helpers,
        interpolator~,
        bootstrap=@piecewise.GlobalBootstrap::new(),
      )
    } else {
      @piecewise.PiecewiseSpreadYieldCurve::new(
        base_handle,
        helpers,
        interpolator~,
      )
    }
    @curvebase.TermStructure::enable_extrapolation(curve)
    let index = prototype.clone(pw_handle(curve))
    for (years, rate) in rows {
      let swap = pw_swap_builder(
        @time.Period::new(years, @time.Years),
        index,
        vars.settlement,
      ).build()
      pw_close(
        @swapbase.FixedVsFloatingSwap::fair_rate(swap),
        rate / 100.0,
        1.0e-9,
      )
    }
    let mut previous = vars.settlement
    for helper in helpers {
      let pillar = @bootstrap.BootstrapHelper::pillar_date(helper)
      let middle = previous.add_days(pillar.days_since(previous) / 2)
      let full_rate = @yield.YieldTermStructure::forward_rate_dates(
        curve,
        previous,
        pillar,
        dc,
        @curvebase.Continuous,
      ).rate()
      let half_rate = @yield.YieldTermStructure::forward_rate_dates(
        curve,
        previous,
        middle,
        dc,
        @curvebase.Continuous,
      ).rate()
      assert_true((full_rate - half_rate).abs() > 1.0e-4)
      previous = pillar
    }
    let max_date = curve.max_date()
    assert_eq(max_date, base.max_date())
    let year = @time.Period::new(1, @time.Years)
    let before = max_date.sub_period(year)
    let after = max_date.add_period(year)
    let spread = (start, end) => {
      @yield.YieldTermStructure::forward_rate_dates(
        curve,
        start,
        end,
        dc,
        @curvebase.Continuous,
      ).rate() -
      @yield.YieldTermStructure::forward_rate_dates(
        base,
        start,
        end,
        dc,
        @curvebase.Continuous,
      ).rate()
    }
    @testkit.assert_close_percent(
      spread(before, max_date),
      spread(max_date, after),
      1.0e-9,
    )
    let dates = curve.dates()
    let times = curve.times()
    let data = curve.data()
    let nodes = curve.nodes()
    assert_eq(dates.length(), helpers.length() + 1)
    assert_eq(times.length(), helpers.length() + 1)
    assert_eq(data.length(), helpers.length() + 1)
    assert_eq(nodes.length(), helpers.length() + 1)
    assert_eq(dates[0], vars.settlement)
    assert_eq(times[0], 0.0)
    assert_eq(data[0], 1.0)
    assert_true(nodes[0] == (vars.settlement, 1.0))
    for i, helper in helpers {
      let pillar = @bootstrap.BootstrapHelper::pillar_date(helper)
      assert_eq(dates[i + 1], pillar)
      assert_eq(
        times[i + 1],
        @curvebase.TermStructure::time_from_reference(curve, pillar),
      )
      assert_true(nodes[i + 1] == (dates[i + 1], data[i + 1]))
    }
    let raw = @yield.InterpolatedSpreadDiscountCurve::new(
      curve.base_curve(),
      dates,
      data,
    )
    @curvebase.TermStructure::enable_extrapolation(raw)
    for years in 0..<33 {
      let date = vars.settlement.add_period(
        @time.Period::new(years, @time.Years),
      )
      @testkit.assert_close_percent(
        @yield.YieldTermStructure::discount(curve, date),
        @yield.YieldTermStructure::discount(raw, date),
        1.0e-9,
      )
    }
  }) catch {
    @base.QlError::_ as error => fail(error.message())
    error => raise error
  }
}

///|
test "piecewiseyieldcurve.cpp::testPiecewiseSpreadYieldCurve" {
  pw_check_spread_curve(false)
  pw_check_spread_curve(true)
}
