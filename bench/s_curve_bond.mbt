// Scenarios 5-8: yield-curve bootstrap / lookup and fixed-rate bond.

///|
fn build_curve(
  today : @time.Date,
) -> (@piecewise.PiecewiseYieldCurve, @time.Date) raise {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let actual360 = @daycounters.Actual360::new().to_day_counter()
  let fixing_days = 2
  let d6m = @helpers.DepositRateHelper::new(
    @quotes.Value(0.03385),
    @time.Period::new(6, @time.Months),
    fixing_days,
    calendar,
    @time.ModifiedFollowing,
    true,
    actual360,
  )
  let thirty360_european = @daycounters.Thirty360::new(@daycounters.European).to_day_counter()
  let euribor_6m = @ibor.Euribor6M::new().as_ibor_index()
  let instruments : Array[&@termstructures.BootstrapHelper] = [d6m]
  for
    pair in [(2, 0.0295), (3, 0.0323), (5, 0.0359), (10, 0.0412), (15, 0.0433)] {
    let (years, rate) = pair
    instruments.push(
      @helpers.SwapRateHelper::with_index(
        @quotes.Value(rate),
        @time.Period::new(years, @time.Years),
        calendar,
        @time.Annual,
        @time.Unadjusted,
        thirty360_european,
        euribor_6m,
      ),
    )
  }
  let spot_date = calendar.advance(today, fixing_days, @time.Days)
  let curve = @piecewise.PiecewiseYieldCurve::new(
    spot_date,
    instruments,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    traits=Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
  )
  (curve, spot_date)
}

///|
fn scenario_curve_bootstrap() -> Scenario raise {
  let today = @time.Date::new(2026, 1, 15)
  @observe.Settings::set(evaluation_date=Some(today))
  let units = 50
  {
    name: "curve_bootstrap",
    units,
    reps: 15,
    run: () => {
      let mut s = 0.0
      for _ in 0..<units {
        let (curve, spot_date) = build_curve(today)
        let ts : &@yield.YieldTermStructure = curve
        for k in 1..<=14 {
          s = s +
            @yield.YieldTermStructure::discount(
              ts,
              spot_date.add_period(@time.Period::new(k, @time.Years)),
            )
        }
      }
      s
    },
  }
}

///|
fn scenario_curve_lookup() -> Scenario raise {
  let today = @time.Date::new(2026, 1, 15)
  @observe.Settings::set(evaluation_date=Some(today))
  let (curve, spot_date) = build_curve(today)
  let ts : &@yield.YieldTermStructure = curve
  let n = 200_000
  let base = spot_date.serial_number()
  let dates = Array::makei(n, i => @time.Date::from_serial(base + i % 5000))
  ignore(@yield.YieldTermStructure::discount(ts, dates[0]))
  {
    name: "curve_lookup",
    units: n,
    reps: 15,
    run: () => {
      let mut s = 0.0
      for i in 0..<n {
        s = s + @yield.YieldTermStructure::discount(ts, dates[i])
      }
      s
    },
  }
}

// Bond: 10y annual 4.5% bond issued 2026-01-15, redemption 100, ActualActual
// (Bond), NullCalendar, unadjusted, settlement 0 days => settlement on the
// issue date, so every cash-flow time is an integer number of years and the
// price is  sum_k 4.5 / (1+y)^k + 100 / (1+y)^10.

///|
fn make_bond() -> &@qlbonds.Bond raise {
  let today = @time.Date::new(2026, 1, 15)
  @observe.Settings::set(evaluation_date=Some(today))
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let schedule = @schedules.Schedule::new(
    today,
    @time.Date::new(2036, 1, 15),
    @time.Period::from_frequency(@time.Annual),
    calendar,
    @time.Unadjusted,
    @time.Unadjusted,
    @time.Backward,
    false,
  )
  let bond : &@qlbonds.Bond = @qlbonds.FixedRateBond::new(
    0,
    100.0,
    schedule,
    [0.045],
    @daycounters.ActualActual::new(@daycounters.Bond).to_day_counter(),
    payment_convention=@time.Unadjusted,
    redemption=100.0,
    issue_date=today,
  )
  bond
}

///|
fn bond_closed_form(y : Double) -> Double {
  let mut pv = 0.0
  let mut df = 1.0
  for _ in 1..<=10 {
    df = df / (1.0 + y)
    pv = pv + 4.5 * df
  }
  pv + 100.0 * df
}

///|
fn scenario_bond_price() -> Scenario raise {
  let bond = make_bond()
  let dc = @daycounters.ActualActual::new(@daycounters.Bond).to_day_counter()
  let n = 20_000
  let ys = Array::makei(n, j => 0.01 + j.to_double() * 0.000001)
  {
    name: "bond_price",
    units: n,
    reps: 15,
    run: () => {
      let mut s = 0.0
      for j in 0..<n {
        s = s +
          bond.clean_price_with_rate(
            ys[j],
            dc,
            @curvebase.Compounded,
            @time.Annual,
          )
      }
      s
    },
  }
}

///|
fn scenario_bond_yield() -> Scenario raise {
  let bond = make_bond()
  let dc = @daycounters.ActualActual::new(@daycounters.Bond).to_day_counter()
  let n = 2_000
  let prices = Array::makei(n, j => {
    bond_closed_form(0.01 + j.to_double() * 0.00002)
  })
  {
    name: "bond_yield",
    units: n,
    reps: 15,
    run: () => {
      let mut s = 0.0
      for j in 0..<n {
        s = s +
          bond.yield_from_price(
            @qlbonds.BondPrice::new(prices[j], @qlbonds.Clean),
            dc,
            @curvebase.Compounded,
            @time.Annual,
            accuracy=1.0e-10,
            max_evaluations=100,
            guess=0.05,
          )
      }
      s
    },
  }
}
