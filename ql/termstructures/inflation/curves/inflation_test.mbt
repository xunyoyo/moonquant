// Ported from QuantLib v1.44 test-suite/inflation.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2009 Chris Kenyon
// Copyright (C) 2008 Piero Del Boca

///|
fn months(n : Int32) -> @time.Period {
  @time.Period::new(n, @time.Months)
}

///|
fn years(n : Int32) -> @time.Period {
  @time.Period::new(n, @time.Years)
}

///|
fn date(
  day : Int32,
  month : Int32,
  year : Int32,
) -> @time.Date raise @base.QlError {
  @time.Date::new(year, month, day)
}

///|
fn set_date(
  day : Int32,
  month : Int32,
  year : Int32,
) -> @time.Date raise @base.QlError {
  let today = date(day, month, year)
  @observe.Settings::set(evaluation_date=Some(today))
  today
}

///|
fn month_fixings(
  index : &@inflation.InflationIndex,
  start : @time.Date,
  values : ArrayView[Double],
) -> Unit raise @base.QlError {
  for i, value in values {
    index.add_fixing(start.add_period(months(i)), value)
  }
}

///|
fn assert_inflation_error(
  action : () -> Double raise @base.QlError,
  message : String,
) -> Unit raise {
  let result = Ok(action()) catch { error => Err(error) }
  guard result is Err(error) else { fail("expected an inflation error") }
  assert_true(error.message().contains(message))
}

///|
test "inflation.cpp::testPeriod" {
  for year in 1950..<=2050 {
    let days = [
      0,
      31,
      if @time.Date::is_leap(year) {
        29
      } else {
        28
      },
      31,
      30,
      31,
      30,
      31,
      31,
      30,
      31,
      30,
      31,
    ]
    for month in 1..<=12 {
      let d = date(1, month, year)
      for
        (frequency, first, last) in [
          (@time.Monthly, month, month),
          (@time.Quarterly, (month - 1) / 3 * 3 + 1, (month - 1) / 3 * 3 + 3),
          (@time.Semiannual, (month - 1) / 6 * 6 + 1, (month - 1) / 6 * 6 + 6),
          (@time.Annual, 1, 12),
        ] {
        let (actual_first, actual_last) = @inflation.inflation_period(
          d, frequency,
        )
        assert_eq(actual_first, date(1, first, year))
        assert_eq(actual_last, date(days[last], last, year))
      }
    }
  }
}

///|
fn cpi_flat_interpolation(
  interpolation : @inflation.InterpolationType,
) -> Unit raise {
  with_inflation_test_settings(() => {
    let today = set_date(10, 2, 2022)
    let handle : @observe.Handle[&@inflation.ZeroInflationTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    if interpolation == @inflation.AsIndex {
      let curve = @curves.InterpolatedZeroInflationCurve::new(
        today,
        [today.sub_period(months(3)), today.add_period(years(5))],
        [0.02, 0.02],
        @time.Monthly,
        @daycounters.Actual360::new().to_day_counter(),
      )
      handle.link_to(Some(curve))
    }
    let index = @inflation_indexes.UKRPI::new(term_structure=handle).as_zero_inflation_index()
    month_fixings(index, date(1, 11, 2020), [293.5, 295.4, 294.6, 296.0, 296.9])
    for
      (day, month, expected) in [(10, 2, 293.5), (12, 5, 296.0), (25, 6, 296.9)] {
      @testkit.assert_close_percent(
        @inflation.CPI::lagged_fixing(
          index,
          date(day, month, 2021),
          months(3),
          interpolation,
        ),
        expected,
        1.0e-8,
      )
    }
  })
}

///|
test "inflation.cpp::testCpiAsIndexInterpolation" {
  cpi_flat_interpolation(@inflation.AsIndex)
}

///|
test "inflation.cpp::testCpiFlatInterpolation" {
  cpi_flat_interpolation(@inflation.Flat)
}

///|
test "inflation.cpp::testCpiLinearInterpolation" {
  with_inflation_test_settings(() => {
    ignore(set_date(10, 2, 2022))
    let index = @inflation_indexes.UKRPI::new().as_zero_inflation_index()
    month_fixings(index, date(1, 11, 2020), [293.5, 295.4, 294.6, 296.0, 296.9])
    let fixing = (day, month) => {
      @inflation.CPI::lagged_fixing(
        index,
        date(day, month, 2021),
        months(3),
        @inflation.Linear,
      )
    }
    @testkit.assert_close_percent(
      fixing(10, 2),
      293.5 * (19.0 / 28.0) + 295.4 * (9.0 / 28.0),
      1.0e-8,
    )
    @testkit.assert_close_percent(
      fixing(12, 5),
      296.0 * (20.0 / 31.0) + 296.9 * (11.0 / 31.0),
      1.0e-8,
    )
    assert_inflation_error(() => fixing(25, 6), "")
    @testkit.assert_close_percent(fixing(1, 6), 296.9, 1.0e-8)
  })
}

///|
fn check_yoy_cpi_rows(
  index : @inflation.YoYInflationIndex,
  interpolation : @inflation.InterpolationType,
  rows : ArrayView[(Int32, Int32, Double)],
  missing_fixing? : String,
) -> Unit raise {
  let fixing = (day, month) => {
    @inflation.CPI::lagged_yoy_rate(
      index,
      date(day, month, 2021),
      months(3),
      interpolation,
    )
  }
  for (day, month, expected) in rows {
    @testkit.assert_close_percent(fixing(day, month), expected, 1.0e-8)
  }
  if missing_fixing is Some(message) {
    assert_inflation_error(() => fixing(25, 6), message)
  }
}

///|
fn quoted_cpi_rows(
  interpolation : @inflation.InterpolationType,
  rows : ArrayView[(Int32, Int32, Double)],
  missing_fixing? : String,
) -> Unit raise {
  with_inflation_test_settings(() => {
    ignore(set_date(10, 2, 2022))
    let index = @inflation_indexes.YYUKRPI::new().as_yoy_inflation_index()
    month_fixings(index, date(1, 11, 2020), [
      0.02935, 0.02954, 0.02946, 0.02960, 0.02969,
    ])
    check_yoy_cpi_rows(index, interpolation, rows, missing_fixing?)
  })
}

///|
test "inflation.cpp::testCpiYoYQuotedFlatInterpolation" {
  quoted_cpi_rows(@inflation.Flat, [(10, 2, 0.02935), (25, 6, 0.02969)])
}

///|
test "inflation.cpp::testCpiYoYQuotedLinearInterpolation" {
  quoted_cpi_rows(
    @inflation.Linear,
    [
      (10, 2, 0.02935 * (19.0 / 28.0) + 0.02954 * (9.0 / 28.0)),
      (12, 5, 0.02960 * (20.0 / 31.0) + 0.02969 * (11.0 / 31.0)),
      (1, 6, 0.02969),
    ],
    missing_fixing="Missing UK YY_RPI fixing",
  )
}

///|
fn ratio_cpi_rows(
  interpolation : @inflation.InterpolationType,
  rows : ArrayView[(Int32, Int32, Double)],
  missing_fixing? : String,
) -> Unit raise {
  with_inflation_test_settings(() => {
    ignore(set_date(10, 2, 2022))
    let underlying = @inflation_indexes.UKRPI::new().as_zero_inflation_index()
    let index = @inflation.YoYInflationIndex::from_underlying(underlying)
    month_fixings(underlying, date(1, 11, 2019), [
      291.0, 291.9, 290.6, 292.0, 292.6,
    ])
    month_fixings(underlying, date(1, 11, 2020), [
      293.5, 295.4, 294.6, 296.0, 296.9,
    ])
    check_yoy_cpi_rows(index, interpolation, rows, missing_fixing?)
  })
}

///|
test "inflation.cpp::testCpiYoYRatioFlatInterpolation" {
  ratio_cpi_rows(@inflation.Flat, [
    (10, 2, 293.5 / 291.0 - 1.0),
    (25, 6, 296.9 / 292.6 - 1.0),
  ])
}

///|
test "inflation.cpp::testCpiYoYRatioLinearInterpolation" {
  ratio_cpi_rows(
    @inflation.Linear,
    [
      (
        10,
        2,
        (293.5 * (19.0 / 28.0) + 295.4 * (9.0 / 28.0)) /
        (291.0 * (20.0 / 29.0) + 291.9 * (9.0 / 29.0)) -
        1.0,
      ),
      (
        12,
        5,
        (296.0 * (20.0 / 31.0) + 296.9 * (11.0 / 31.0)) /
        (292.0 * (20.0 / 31.0) + 292.6 * (11.0 / 31.0)) -
        1.0,
      ),
      (1, 6, 296.9 / 292.6 - 1.0),
    ],
    missing_fixing="Missing UK RPI fixing",
  )
}

///|
fn assert_monthly_index(
  index : &@inflation.InflationIndex,
  name : String,
) -> Unit raise {
  assert_eq(index.name(), name)
  assert_eq(index.frequency(), @time.Monthly)
  assert_false(index.revised())
  assert_true(index.availability_lag().equal_checked(months(1)))
}

///|
fn uk_rpi_fixings() -> Array[Double] {
  [
    189.9, 189.9, 189.6, 190.5, 191.6, 192.0, 192.2, 192.2, 192.6, 193.1, 193.3,
    193.6, 194.1, 193.4, 194.2, 195.0, 196.5, 197.7, 198.5, 198.5, 199.2, 200.1,
    200.4, 201.1, 202.7, 201.6, 203.1, 204.4, 205.4, 206.2, 207.3,
  ]
}

///|
test "inflation.cpp::testZeroIndex" {
  with_inflation_test_settings(() => {
    let rpi = @inflation_indexes.UKRPI::new().as_zero_inflation_index()
    assert_monthly_index(rpi, "UK RPI")
    assert_monthly_index(
      @inflation_indexes.EUHICP::new().as_zero_inflation_index(),
      "EU HICP",
    )
    assert_monthly_index(
      @inflation_indexes.UKHICP::new().as_zero_inflation_index(),
      "UK HICP",
    )
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.UnitedKingdom::new()),
    )
    let today = calendar.adjust(date(13, 8, 2007))
    @observe.Settings::set(evaluation_date=Some(today))
    let to = date(1, 8, 2007)
    let schedule = @schedules.MakeSchedule::new()
      .from(date(1, 1, 2005))
      .to(to)
      .with_frequency(@time.Monthly)
      .build()
    let fixings = uk_rpi_fixings()
    fixings.push(206.1)
    for i, value in fixings {
      @inflation.InflationIndex::add_fixing(rpi, schedule.at(i), value)
    }
    assert_eq(rpi.last_fixing_date(), to)
    let (lagged, _) = @inflation.inflation_period(
      today.sub_period(months(1)),
      @time.Monthly,
    )
    for i in 0..<(schedule.size() - 1) {
      let (first, last) = @inflation.inflation_period(
        schedule.at(i),
        @time.Monthly,
      )
      for offset in 0..<=last.days_since(first) {
        let d = first.add_days(offset)
        if d < lagged {
          assert_true(
            (@curvebase.Index::fixing(rpi, d) - fixings[i]).abs() <= 1.0e-8,
          )
        }
      }
    }
    let aucpi = @inflation_indexes.AUCPI::new(@time.Quarterly, false).as_zero_inflation_index()
    @inflation.InflationIndex::add_fixing(aucpi, date(15, 12, 2007), 100.0)
    assert_eq(aucpi.last_fixing_date(), date(1, 10, 2007))
  })
}

///|
test "inflation.cpp::testQuotedYYIndex" {
  let index = @inflation_indexes.YYUKRPI::new().as_yoy_inflation_index()
  assert_monthly_index(index, "UK YY_RPI")
  assert_false(index.interpolated())
  assert_false(index.ratio())
}

///|
test "inflation.cpp::testRatioYYIndex" {
  with_inflation_test_settings(() => {
    let underlying = @inflation_indexes.UKRPI::new().as_zero_inflation_index()
    let index = @inflation.YoYInflationIndex::from_underlying(underlying)
    assert_monthly_index(index, "UK YYR_RPI")
    assert_false(index.interpolated())
    assert_true(index.ratio())
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.UnitedKingdom::new()),
    )
    let today = calendar.adjust(date(13, 8, 2007))
    @observe.Settings::set(evaluation_date=Some(today))
    let schedule = @schedules.MakeSchedule::new()
      .from(date(1, 1, 2005))
      .to(date(13, 8, 2007))
      .with_tenor(months(1))
      .with_calendar(calendar)
      .with_convention(@time.ModifiedFollowing)
      .build()
    let fixings = uk_rpi_fixings()
    for i, value in fixings {
      @inflation.InflationIndex::add_fixing(underlying, schedule.at(i), value)
    }
    let (_, last) = @inflation.inflation_period(
      today.sub_period(months(1)),
      @time.Monthly,
    )
    let today_minus_lag = last.add_days(1).sub_period(months(2))
    for i in 13..<schedule.size() {
      let (first, last) = @inflation.inflation_period(
        schedule.at(i),
        @time.Monthly,
      )
      for offset in 0..<=last.days_since(first) {
        let d = first.add_days(offset)
        if d < today_minus_lag {
          let expected = fixings[i] / fixings[i - 12] - 1.0
          assert_true(
            (@curvebase.Index::fixing(index, d) - expected).abs() < 1.0e-8,
          )
        }
      }
    }
  })
}

///|
test "inflation.cpp::testZeroIndexFutureFixing" {
  with_inflation_test_settings(() => {
    ignore(set_date(10, 4, 2024))
    let index = @inflation_indexes.EUHICP::new().as_zero_inflation_index()
    month_fixings(index, date(1, 12, 2023), [100.0, 100.1, 100.2])
    let fixing = month => @curvebase.Index::fixing(index, date(1, month, 2024))
    assert_true((fixing(2) - 100.2).abs() <= 1.0e-12)
    assert_inflation_error(() => fixing(3), "empty handle")
    @inflation.InflationIndex::add_fixing(index, date(1, 3, 2024), 100.3)
    assert_true((fixing(3) - 100.3).abs() <= 1.0e-12)
    assert_inflation_error(() => fixing(4), "empty handle")
    @inflation.InflationIndex::add_fixing(index, date(1, 4, 2024), 100.4)
    assert_inflation_error(() => fixing(4), "empty handle")
  })
}

///|
fn check_yoy_future_fixings(
  index : @inflation.YoYInflationIndex,
  history : &@inflation.InflationIndex,
) -> Unit raise {
  month_fixings(history, date(1, 12, 2023), [100.0, 100.1, 100.2])
  assert_eq(index.last_fixing_date(), date(1, 2, 2024))
  ignore(@curvebase.Index::fixing(index, date(15, 1, 2024)))
  ignore(@curvebase.Index::fixing(index, date(15, 2, 2024)))
  history.add_fixing(date(1, 3, 2024), 100.3)
  assert_eq(index.last_fixing_date(), date(1, 3, 2024))
  ignore(@curvebase.Index::fixing(index, date(15, 2, 2024)))
  history.add_fixing(date(1, 4, 2024), 100.4)
  assert_inflation_error(
    () => @curvebase.Index::fixing(index, date(1, 4, 2024)),
    "empty handle",
  )
}

///|
test "inflation.cpp::testQuotedYYIndexFutureFixing" {
  with_inflation_test_settings(() => {
    ignore(set_date(10, 4, 2024))
    let index = @inflation_indexes.YYEUHICP::new().as_yoy_inflation_index()
    check_yoy_future_fixings(index, index)
  })
}

///|
test "inflation.cpp::testRatioYYIndexFutureFixing" {
  with_inflation_test_settings(() => {
    ignore(set_date(10, 4, 2024))
    let underlying = @inflation_indexes.EUHICP::new().as_zero_inflation_index()
    let index = @inflation.YoYInflationIndex::from_underlying(underlying)
    month_fixings(underlying, date(1, 12, 2022), [98.0, 98.1, 98.2, 98.3])
    check_yoy_future_fixings(index, underlying)
  })
}

///|
test "inflation.cpp::testInterpolatedZeroTermStructure" {
  with_inflation_test_settings(() => {
    let today = set_date(27, 1, 2022)
    let dates = [
      date(1, 12, 2021),
      today.add_days(7),
      today.add_days(14),
      today.add_period(months(1)),
      today.add_period(months(2)),
      today.add_period(months(3)),
      today.add_period(months(6)),
      today.add_period(years(1)),
      today.add_period(years(2)),
      today.add_period(years(5)),
      today.add_period(years(10)),
    ]
    let rates = [
      0.01, 0.01, 0.011, 0.012, 0.013, 0.015, 0.018, 0.02, 0.025, 0.03, 0.03,
    ]
    let curve = @curves.InterpolatedZeroInflationCurve::new(
      today,
      dates,
      rates,
      @time.Monthly,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let nodes = curve.nodes()
    assert_eq(nodes.length(), dates.length())
    for i, d in dates {
      assert_eq(nodes[i].0, d)
    }
  })
}

///|
test "inflation.cpp::testNotifications" {
  with_inflation_test_settings(() => {
    let today = @time.Date::todays_date()
    @observe.Settings::set(evaluation_date=Some(today))
    let dates = [today.sub_period(months(3)), today.add_period(years(5))]
    let rates = [0.02, 0.02]
    let dc = @daycounters.Actual360::new().to_day_counter()
    let handle : @observe.Handle[&@inflation.ZeroInflationTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    handle.link_to(
      Some(
        @curves.InterpolatedZeroInflationCurve::new(
          today,
          dates,
          rates,
          @time.Monthly,
          dc,
        ),
      ),
    )
    let index = @inflation_indexes.UKRPI::new(term_structure=handle).as_zero_inflation_index()
    let (fixing_date, _) = @inflation.inflation_period(dates[0], @time.Monthly)
    @inflation.InflationIndex::add_fixing(index, fixing_date, 100.0)
    let maturity = today.add_period(years(1))
    let cashflow = @inflation_cashflows.ZeroInflationCashFlow::new(
      10000.0,
      index,
      @inflation.Flat,
      today,
      maturity,
      months(3),
      maturity,
    )
    ignore(@core.CashFlow::amount(cashflow))
    let observer = @observe.Node::new()
    observer.register_with(@observe.Observable::node(cashflow))
    let before = observer.verify()
    handle.link_to(
      Some(
        @curves.InterpolatedZeroInflationCurve::new(
          today,
          dates,
          rates,
          @time.Monthly,
          dc,
        ),
      ),
    )
    assert_true(observer.verify() > before)
  })
}

///|
fn us_cpi_swap_rates() -> Array[(@time.Period, Double)] {
  [
    (months(3), 0.0285),
    (months(4), 0.0268),
    (months(5), 0.0252),
    (months(6), 0.0241),
    (months(7), 0.0237),
    (months(8), 0.0232),
    (months(9), 0.0229),
    (months(10), 0.0225),
    (months(11), 0.0223),
    (years(1), 0.0221),
    (months(18), 0.0230),
    (years(2), 0.0238),
    (years(5), 0.0245),
    (years(10), 0.0252),
    (years(30), 0.0260),
  ]
}

///|
fn us_cpi_fixings() -> Array[Double] {
  [
    309.685, 310.326, 311.054, 311.538, 311.862, 312.104, 312.332, 312.558, 312.816,
    313.025, 313.314, 313.580,
  ]
}

///|
struct MonthStartBootstrapFixture {
  end_date : @time.Date
  base_date : @time.Date
  index : @inflation.ZeroInflationIndex
  fixings : Array[Double]
  swap_rates : Array[(@time.Period, Double)]
  calendar : @time.Calendar
  settlement_days : Int32
  payment_convention : @time.BusinessDayConvention
  observation_lag : @time.Period
  interpolation : @inflation.InterpolationType
}

///|
fn check_month_start_bootstrap(
  fixture : MonthStartBootstrapFixture,
  iterative~ : Bool,
  global~ : Bool,
) -> Unit raise {
  with_inflation_test_settings(() => {
    let first = date(1, 2, 2026)
    let dc = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
    let iterative_failures : Array[(@time.Date, String)] = []
    let global_failures : Array[(@time.Date, String)] = []
    for offset in 0..<=fixture.end_date.days_since(first) {
      let today = first.add_days(offset)
      @observe.Settings::set(evaluation_date=Some(today))
      let index = fixture.index
      month_fixings(index, date(1, 1, 2025), fixture.fixings[:])
      let start = if fixture.settlement_days == 0 {
        today
      } else {
        fixture.calendar.advance(today, fixture.settlement_days, @time.Days)
      }
      let helpers : Array[&@termstructures.BootstrapHelper] = []
      for (tenor, rate) in fixture.swap_rates {
        helpers.push(
          @curves.ZeroCouponInflationSwapHelper::with_start_date(
            @quotes.handle_from_variant(Value(rate)),
            fixture.observation_lag,
            start,
            start.add_period(tenor),
            fixture.calendar,
            fixture.payment_convention,
            dc,
            index,
            fixture.interpolation,
          ),
        )
      }
      let query_date = today.add_period(years(1))
      if iterative {
        (fn() raise @base.QlError {
          let curve = @curves.PiecewiseZeroInflationCurve::new(
            today,
            fixture.base_date,
            @time.Monthly,
            dc,
            helpers,
          )
          ignore(
            @inflation.ZeroInflationTermStructure::zero_rate(curve, query_date),
          )
        })() catch {
          error => iterative_failures.push((today, error.message()))
        }
      }
      if global {
        (fn() raise @base.QlError {
          let curve = @curves.PiecewiseZeroInflationCurve::new(
            today,
            fixture.base_date,
            @time.Monthly,
            dc,
            helpers,
          )
          // Only the explicit global solver may populate this curve.
          @observe.LazyObjectBehavior::freeze(curve)
          let bootstrap = @piecewise.GlobalBootstrap::new()
          bootstrap.setup(curve)
          @base.ql_wrap(() => bootstrap.calculate())
          @base.ql_require(
            @observe.LazyObjectBehavior::is_calculated(curve) &&
            !@piecewise.BootstrapCurve::interpolation(curve).empty(),
            "global bootstrap did not produce a calculated interpolation",
          )
          ignore(
            @inflation.ZeroInflationTermStructure::zero_rate(curve, query_date),
          )
        })() catch {
          error => global_failures.push((today, error.message()))
        }
      }
      @curvebase.Index::clear_fixings(index)
    }
    if iterative {
      assert_true(
        iterative_failures.is_empty(),
        msg="iterative failures: \{iterative_failures}",
      )
    }
    if global {
      assert_true(
        global_failures.is_empty(),
        msg="global failures: \{global_failures}",
      )
    }
  })
}

///|
fn us_cpi_month_start_fixture() -> MonthStartBootstrapFixture raise @base.QlError {
  {
    end_date: date(28, 2, 2026),
    base_date: date(1, 11, 2025),
    index: @inflation_indexes.USCPI::new().as_zero_inflation_index(),
    fixings: us_cpi_fixings(),
    swap_rates: us_cpi_swap_rates(),
    calendar: @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(market=@calendars.GovernmentBond),
      ),
    ),
    settlement_days: 2,
    payment_convention: @time.ModifiedFollowing,
    observation_lag: months(3),
    interpolation: @inflation.Linear,
  }
}

///|
test "inflation.cpp::testUsCpiLinearBootstrapAtMonthStart" {
  check_month_start_bootstrap(
    us_cpi_month_start_fixture(),
    iterative=true,
    global=false,
  )
}

///|
test "inflation.cpp::testUsCpiLinearGlobalBootstrapAtMonthStart" {
  check_month_start_bootstrap(
    us_cpi_month_start_fixture(),
    iterative=false,
    global=true,
  )
}

///|
test "inflation.cpp::testEuHicpFlatBootstrapAtMonthStart" {
  check_month_start_bootstrap(
    {
      end_date: date(28, 2, 2026),
      base_date: date(1, 12, 2025),
      index: @inflation_indexes.EUHICPXT::new().as_zero_inflation_index(),
      fixings: [
        126.42, 126.81, 127.19, 127.51, 127.62, 127.85, 127.23, 127.58, 128.07, 128.41,
        128.62, 128.89,
      ],
      swap_rates: [
        (years(1), 0.0182),
        (years(2), 0.0178),
        (years(3), 0.0185),
        (years(4), 0.0188),
        (years(5), 0.0190),
        (years(7), 0.0195),
        (years(10), 0.0201),
        (years(15), 0.0210),
        (years(20), 0.0218),
        (years(30), 0.0229),
      ],
      calendar: @time.Calendar::new(
        implementation=Some(@calendars.TARGET::new()),
      ),
      settlement_days: 2,
      payment_convention: @time.ModifiedFollowing,
      observation_lag: months(3),
      interpolation: @inflation.Flat,
    },
    iterative=true,
    global=true,
  )
}

///|
test "inflation.cpp::testUkRpiFlatBootstrapAtMonthStart" {
  check_month_start_bootstrap(
    {
      end_date: date(28, 2, 2026),
      base_date: date(1, 12, 2025),
      index: @inflation_indexes.UKRPI::new().as_zero_inflation_index(),
      fixings: [
        378.2, 379.1, 380.3, 381.5, 382.0, 382.4, 381.8, 382.1, 383.0, 383.5, 383.9,
        384.2,
      ],
      swap_rates: [
        (years(1), 0.0335),
        (years(2), 0.0328),
        (years(3), 0.0322),
        (years(5), 0.0318),
        (years(7), 0.0316),
        (years(10), 0.0315),
        (years(15), 0.0320),
        (years(20), 0.0325),
        (years(30), 0.0330),
        (years(50), 0.0332),
      ],
      calendar: @time.Calendar::new(
        implementation=Some(@calendars.UnitedKingdom::new()),
      ),
      settlement_days: 0,
      payment_convention: @time.ModifiedFollowing,
      observation_lag: months(2),
      interpolation: @inflation.Flat,
    },
    iterative=true,
    global=true,
  )
}

///|
test "inflation.cpp::testPillarCollisionWithDifferentMonthLengths" {
  let fixings = us_cpi_fixings()
  fixings.push(314.012)
  fixings.push(314.382)
  fixings.push(314.715)
  let swap_rates = us_cpi_swap_rates()
  swap_rates.insert(10, (months(13), 0.0220))
  check_month_start_bootstrap(
    {
      end_date: date(31, 3, 2026),
      base_date: date(1, 11, 2025),
      index: @inflation_indexes.USCPI::new().as_zero_inflation_index(),
      fixings,
      swap_rates,
      calendar: @time.Calendar::new(
        implementation=Some(@time.NullCalendar::new()),
      ),
      settlement_days: 0,
      payment_convention: @time.Unadjusted,
      observation_lag: months(3),
      interpolation: @inflation.Linear,
    },
    iterative=true,
    global=false,
  )
}

///|
fn with_inflation_test_settings(action : () -> Unit raise) -> Unit raise {
  let index_manager = @curvebase.IndexManager::instance()
  defer index_manager.clear_histories()
  @observe.with_saved_settings(action)
}

///|
fn inflation_test_setup(
  yoy~ : Bool = false,
  fixing_schedule_end? : @time.Date,
) -> (
  @time.Date,
  @time.Calendar,
  @time.DayCounter,
  @inflation.ZeroInflationIndex,
) raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.UnitedKingdom::new()),
  )
  let today = calendar.adjust(date(13, 8, 2007))
  @observe.Settings::set(evaluation_date=Some(today))
  let dc = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
  let rpi = @inflation_indexes.UKRPI::new().as_zero_inflation_index()
  let values = uk_rpi_fixings()
  if yoy {
    let end = match fixing_schedule_end {
      Some(end) => end
      None => date(1, 7, 2007)
    }
    let schedule = @schedules.MakeSchedule::new()
      .from(date(1, 1, 2005))
      .to(end)
      .with_tenor(months(1))
      .with_calendar(calendar)
      .with_convention(@time.ModifiedFollowing)
      .build()
    for i, value in values {
      @inflation.InflationIndex::add_fixing(rpi, schedule.at(i), value)
    }
  } else {
    month_fixings(rpi, date(1, 1, 2005), values[:])
  }
  (today, calendar, dc, rpi)
}

///|
fn nominal_inflation_test_curve() -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  handle.link_to(
    Some(
      @yield.FlatForward::with_rate(
        date(13, 8, 2007),
        0.05,
        @daycounters.Actual360::new().to_day_counter(),
      ),
    ),
  )
  handle
}

///|
fn uk_zc_swap_quotes() -> Array[(Int32, Int32, Double)] {
  [
    (13, 2008, 2.93),
    (13, 2009, 2.95),
    (13, 2010, 2.965),
    (15, 2011, 2.98),
    (13, 2012, 3.0),
    (13, 2014, 3.06),
    (13, 2017, 3.175),
    (13, 2019, 3.243),
    (15, 2022, 3.293),
    (14, 2027, 3.338),
    (13, 2032, 3.348),
    (15, 2037, 3.348),
    (13, 2047, 3.308),
    (13, 2057, 3.228),
  ]
}

///|
fn uk_yoy_swap_quotes() -> Array[(Int32, Int32, Double)] {
  [
    (13, 2008, 2.95),
    (13, 2009, 2.95),
    (13, 2010, 2.93),
    (15, 2011, 2.955),
    (13, 2012, 2.945),
    (13, 2013, 2.985),
    (13, 2014, 3.01),
    (13, 2015, 3.035),
    (13, 2016, 3.055),
    (13, 2017, 3.075),
    (13, 2019, 3.105),
    (15, 2022, 3.135),
    (13, 2027, 3.155),
    (13, 2032, 3.145),
    (13, 2037, 3.145),
  ]
}

///|
fn uk_zc_helpers(
  index : @inflation.ZeroInflationIndex,
  calendar : @time.Calendar,
  dc : @time.DayCounter,
) -> Array[@curves.ZeroCouponInflationSwapHelper] raise @base.QlError {
  let helpers = []
  for (day, year, rate) in uk_zc_swap_quotes() {
    helpers.push(
      @curves.ZeroCouponInflationSwapHelper::new(
        @quotes.handle_from_variant(Value(rate / 100.0)),
        months(3),
        date(day, 8, year),
        calendar,
        @time.ModifiedFollowing,
        dc,
        index,
        @inflation.Flat,
      ),
    )
  }
  helpers
}

///|
fn uk_yoy_helpers(
  index : @inflation.YoYInflationIndex,
  calendar : @time.Calendar,
  dc : @time.DayCounter,
  nominal : @observe.Handle[&@yield.YieldTermStructure],
) -> Array[@curves.YearOnYearInflationSwapHelper] raise @base.QlError {
  let helpers = []
  for (day, year, rate) in uk_yoy_swap_quotes() {
    helpers.push(
      @curves.YearOnYearInflationSwapHelper::new(
        @quotes.handle_from_variant(Value(rate / 100.0)),
        months(2),
        date(day, 8, year),
        calendar,
        @time.ModifiedFollowing,
        dc,
        index,
        @inflation.Flat,
        nominal,
      ),
    )
  }
  helpers
}

///|
fn uk_seasonality_factors() -> Array[Double] {
  [
    1.003245, 1.0, 0.999715, 1.000495, 1.000929, 0.998687, 0.995949, 0.994682, 0.995949,
    1.000519, 1.003705, 1.004186,
  ]
}

///|
test "inflation.cpp::testZeroTermStructureLazyBaseDate" {
  with_inflation_test_settings(() => {
    let today = set_date(13, 8, 2007)
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.UnitedKingdom::new()),
    )
    let dc = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
    let index = @inflation_indexes.UKRPI::new().as_zero_inflation_index()
    let quotes : Array[(@quotes.SimpleQuote, Double)] = []
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    for (day, year, rate) in uk_zc_swap_quotes() {
      let quote = @quotes.SimpleQuote::new(None)
      let handle : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(
        @observe.Observable::node,
      )
      handle.link_to(Some(quote))
      quotes.push((quote, rate))
      helpers.push(
        @curves.ZeroCouponInflationSwapHelper::new(
          handle,
          months(3),
          date(day, 8, year),
          calendar,
          @time.ModifiedFollowing,
          dc,
          index,
          @inflation.Flat,
        ),
      )
    }
    let lazy_curve = @curves.PiecewiseZeroInflationCurve::with_base_date_function(
      today,
      () => index.last_fixing_date(),
      @time.Monthly,
      dc,
      helpers,
    )
    for (quote, rate) in quotes {
      quote.set_value(rate / 100.0)
    }
    month_fixings(index, date(1, 1, 2005), uk_rpi_fixings()[:])
    let curve = @curves.PiecewiseZeroInflationCurve::new(
      today,
      index.last_fixing_date(),
      @time.Monthly,
      dc,
      helpers,
    )
    assert_eq(lazy_curve.base_date(), curve.base_date())
    assert_eq(lazy_curve.nodes(), curve.nodes())
  })
}

///|
test "inflation.cpp::testExtrapolationRegression" {
  with_inflation_test_settings(() => {
    let (today, calendar, dc, rpi) = inflation_test_setup()
    let helpers : Array[&@termstructures.BootstrapHelper] = uk_zc_helpers(
      rpi, calendar, dc,
    ).map(helper => helper)
    let base_date = rpi.last_fixing_date()
    let zero_curve = @curves.PiecewiseZeroInflationCurve::new(
      today,
      base_date,
      @time.Monthly,
      dc,
      helpers,
    )
    @curvebase.TermStructure::base(zero_curve).enable_extrapolation()
    ignore(
      @inflation.ZeroInflationTermStructure::zero_rate_time(zero_curve, 10.0),
    )
    let yoy = @inflation.YoYInflationIndex::from_underlying(rpi)
    let helpers : Array[&@termstructures.BootstrapHelper] = uk_yoy_helpers(
      yoy,
      calendar,
      dc,
      nominal_inflation_test_curve(),
    ).map(helper => helper)
    let yoy_curve = @curves.PiecewiseYoYInflationCurve::new(
      today,
      base_date,
      2.95 / 100.0,
      @time.Monthly,
      dc,
      helpers,
    )
    @curvebase.TermStructure::base(yoy_curve).enable_extrapolation()
    ignore(@inflation.YoYInflationTermStructure::yoy_rate_time(yoy_curve, 10.0))
  })
}

///|
test "inflation.cpp::testSeasonalityCorrection" {
  with_inflation_test_settings(() => {
    let (today, _, dc, rpi) = inflation_test_setup(
      yoy=true,
      fixing_schedule_end=date(13, 8, 2007),
    )
    let dates : Array[@time.Date] = []
    for
      year in [
        2007, 2008, 2009, 2010, 2011, 2012, 2014, 2017, 2019, 2022, 2027, 2032, 2037,
        2047, 2057,
      ] {
      dates.push(date(1, 6, year))
    }
    let curve = @curves.InterpolatedZeroInflationCurve::new(
      today,
      dates,
      [
        0.0293, 0.0293, 0.0295, 0.02965, 0.0298, 0.03, 0.0306, 0.03175, 0.03243,
        0.03293, 0.03338, 0.03348, 0.03348, 0.03308, 0.03228,
      ],
      @time.Monthly,
      dc,
    )
    let handle : @observe.Handle[&@inflation.ZeroInflationTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    handle.link_to(Some(curve))
    let index = rpi.clone(handle)
    assert_false(@inflation.InflationTermStructure::has_seasonality(curve))
    let base = @inflation.InflationTermStructure::base_date(curve)
    let (_, end) = @inflation.inflation_period(base, @time.Monthly)
    let seasonality_date = date(31, 1, end.year())
    let factors = uk_seasonality_factors()
    let flat = @inflation.MultiplicativePriceSeasonalityBase::new(
      seasonality_date,
      @time.Monthly,
      Array::make(12, 1.0),
    )
    let seasonal = @inflation.MultiplicativePriceSeasonalityBase::new(
      seasonality_date,
      @time.Monthly,
      factors,
    )
    let anchor = date(14, 1, 2013)
    let fixing = i => {
      @curvebase.Index::fixing(
        index,
        anchor.add_period(months(i)),
        forecast_todays_fixing=true,
      )
    }
    let baseline = []
    for i in 0..<12 {
      baseline.push(fixing(i))
    }
    @inflation.InflationTermStructure::set_seasonality(curve, Some(flat))
    let expected_seasonal = []
    for i in 0..<12 {
      let value = fixing(i)
      assert_true((value - baseline[i]).abs() <= 1.0e-12)
      expected_seasonal.push(value * factors[i] / factors[base.month() - 1])
    }
    @inflation.InflationTermStructure::set_seasonality(curve, Some(seasonal))
    for i in 0..<12 {
      assert_true((fixing(i) - expected_seasonal[i]).abs() <= 1.0e-12)
    }
    @inflation.InflationTermStructure::set_seasonality(curve, None)
    for i in 0..<12 {
      assert_true((fixing(i) - baseline[i]).abs() <= 1.0e-12)
    }
  })
}

///|
fn inflation_yoy_schedule(
  start : @time.Date,
  end : @time.Date,
  calendar : @time.Calendar,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.MakeSchedule::new()
  .from(start)
  .to(end)
  .with_convention(@time.Unadjusted)
  .with_calendar(calendar)
  .with_tenor(years(1))
  .backwards()
  .build()
}

///|
fn check_yoy_fair_results(nominal : Double, expired : Bool) -> Unit raise {
  with_inflation_test_settings(() => {
    let (today, calendar, dc, rpi) = inflation_test_setup(yoy=true)
    let maturity = date(13, 8, 2012)
    let nominal_curve = nominal_inflation_test_curve()
    let yoy_curve = @curves.InterpolatedYoYInflationCurve::new(
      today,
      [today, maturity],
      [0.03, 0.03],
      @time.Monthly,
      dc,
    )
    @curvebase.TermStructure::base(yoy_curve).enable_extrapolation()
    let forward : @observe.Handle[&@inflation.YoYInflationTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    forward.link_to(Some(yoy_curve))
    let index = @inflation.YoYInflationIndex::from_underlying(
      rpi,
      term_structure=forward,
    )
    let schedule = inflation_yoy_schedule(
      @curvebase.TermStructure::reference_date(nominal_curve.get()),
      maturity,
      calendar,
    )
    let swap = @swaps.YearOnYearInflationSwap::new(
      @swapbase.Payer,
      nominal,
      schedule,
      0.03,
      dc,
      schedule,
      index,
      months(2),
      @inflation.Flat,
      0.0,
      dc,
      calendar,
    )
    @swapbase.set_swap_pricing_engine(
      swap,
      @swapbase.DiscountingSwapEngine::new(discount_curve=nominal_curve),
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
test "inflation.cpp::testZeroBpsYoYInflationSwapFairRateAndSpread" {
  check_yoy_fair_results(0.0, false)
}

///|
test "inflation.cpp::testExpiredYoYInflationSwapFairRateAndSpread" {
  check_yoy_fair_results(1000000.0, true)
}

///|
test "inflation.cpp::testYYTermStructure" {
  with_inflation_test_settings(() => {
    let (today, calendar, dc, rpi) = inflation_test_setup(yoy=true)
    let nominal = nominal_inflation_test_curve()
    let index = @inflation.YoYInflationIndex::from_underlying(rpi)
    let typed_helpers = uk_yoy_helpers(index, calendar, dc, nominal)
    let leg = typed_helpers[0].swap().yoyLeg()
    guard @inflation_cashflows.as_inflation_coupon(leg[0]) is Some(coupon) else {
      fail("expected a YoY inflation coupon")
    }
    assert_eq(coupon.fixingDate(), date(13, 6, 2008))
    let helpers : Array[&@termstructures.BootstrapHelper] = typed_helpers.map(helper =>
      helper)
    let curve = @curves.PiecewiseYoYInflationCurve::new(
      today,
      rpi.last_fixing_date(),
      2.95 / 100.0,
      @time.Monthly,
      dc,
      helpers,
    )
    let handle : @observe.Handle[&@inflation.YoYInflationTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    handle.link_to(Some(curve))
    let index = @inflation.YoYInflationIndex::from_underlying(
      rpi,
      term_structure=handle,
    )
    let engine = @swapbase.DiscountingSwapEngine::new(discount_curve=nominal)
    let swap_dates = uk_yoy_swap_quotes()
    let nominal_reference_date = @curvebase.TermStructure::reference_date(
      nominal.get(),
    )
    let make_swap = (start, end, rate) => {
      let schedule = inflation_yoy_schedule(start, end, calendar)
      let swap = @swaps.YearOnYearInflationSwap::new(
        @swapbase.Payer,
        1000000.0,
        schedule,
        rate,
        dc,
        schedule,
        index,
        months(2),
        @inflation.Flat,
        0.0,
        dc,
        calendar,
      )
      @swapbase.set_swap_pricing_engine(swap, engine)
      swap
    }
    for j in 1..<swap_dates.length() {
      let (day, year, rate) = swap_dates[j]
      let swap = make_swap(
        nominal_reference_date,
        date(day, 8, year),
        rate / 100.0,
      )
      assert_true(@valuation.Instrument::npv(swap).abs() < 0.000001)
    }
    let (day, year, rate) = swap_dates[3]
    for k in 0..<14 {
      let swap = make_swap(
        nominal_reference_date.sub_period(months(k)),
        date(day, 8, year).sub_period(months(k)),
        rate / 100.0,
      )
      assert_true(@valuation.Instrument::npv(swap).abs() < 20000.0)
    }
  })
}

///|
test "inflation.cpp::testZeroTermStructure" {
  with_inflation_test_settings(() => {
    let (today, calendar, dc, rpi) = inflation_test_setup()
    let typed_helpers = uk_zc_helpers(rpi, calendar, dc)
    let first_leg = typed_helpers[0].swap().inflation_leg()
    guard @inflation_cashflows.as_zero_inflation_cash_flow(first_leg[0])
      is Some(first_cashflow) else {
      fail("expected a zero inflation cash flow")
    }
    assert_eq(first_cashflow.fixing_date(), date(13, 5, 2008))
    let helpers : Array[&@termstructures.BootstrapHelper] = typed_helpers.map(helper =>
      helper)
    let base_date = rpi.last_fixing_date()
    let curve = @curves.PiecewiseZeroInflationCurve::new(
      today,
      base_date,
      @time.Monthly,
      dc,
      helpers,
    )
    let handle : @observe.Handle[&@inflation.ZeroInflationTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    handle.link_to(Some(curve))
    let index = rpi.clone(handle)
    let engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve=nominal_inflation_test_curve(),
    )
    let make_swap = (maturity, rate) => {
      let swap = @swaps.ZeroCouponInflationSwap::new(
        @swapbase.Payer,
        1000000.0,
        today,
        maturity,
        calendar,
        @time.ModifiedFollowing,
        dc,
        rate,
        index,
        months(3),
        @inflation.Flat,
      )
      @swapbase.set_swap_pricing_engine(swap, engine)
      swap
    }
    for (day, year, rate) in uk_zc_swap_quotes() {
      let maturity = date(day, 8, year)
      let swap = make_swap(maturity, rate / 100.0)
      assert_true(@valuation.Instrument::npv(swap).abs() < 1.0e-7)
      let bumped = make_swap(maturity, rate / 100.0 + 1.0e-4)
      let expected = @swapbase.Swap::leg_npv(bumped, 0) -
        @swapbase.Swap::leg_npv(swap, 0)
      assert_true((swap.fixed_leg_bps() - expected).abs() < 1.0e-7)
    }
    let schedule = @schedules.MakeSchedule::new()
      .from(@curvebase.TermStructure::reference_date(curve))
      .to(curve.max_date().sub_period(months(1)))
      .with_tenor(months(1))
      .with_calendar(calendar)
      .with_convention(@time.ModifiedFollowing)
      .build()
    let base_fixing = @curvebase.Index::fixing(index, base_date)
    for d in schedule.iter() {
      let z = @inflation.ZeroInflationTermStructure::zero_rate(curve, d)
      let (period_start, _) = @inflation.inflation_period(d, @time.Monthly)
      let t = dc.year_fraction(base_date, period_start)
      let expected = if t <= 0.0 {
        @curvebase.Index::fixing(index, d, forecast_todays_fixing=false)
      } else {
        base_fixing * @core_math.pow(1.0 + z, t)
      }
      let actual = @curvebase.Index::fixing(
        index,
        d,
        forecast_todays_fixing=true,
      )
      assert_true((actual - expected).abs() <= 1.0e-7)
    }
    let (_, end) = @inflation.inflation_period(base_date, @time.Monthly)
    let seasonality = @inflation.MultiplicativePriceSeasonalityBase::new(
      date(31, 1, end.year()),
      @time.Monthly,
      uk_seasonality_factors(),
    )
    @inflation.InflationTermStructure::set_seasonality(curve, Some(seasonality))
    for (day, year, rate) in uk_zc_swap_quotes() {
      let swap = make_swap(date(day, 8, year), rate / 100.0)
      assert_true(@valuation.Instrument::npv(swap).abs() < 1.0e-7)
    }
  })
}
