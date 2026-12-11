// Ported from QuantLib v1.44 test-suite/schedule.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 StatPro Italia srl

///|
fn cds_test_date(year : Int32, month : Int32, day : Int32) -> @time.Date raise {
  @time.Date::new(year, month, day)
}

///|
fn cds_test_calendar() -> @time.Calendar {
  @time.Calendar::new(implementation=Some(@calendars.WeekendsOnly::new()))
}

///|
fn make_cds_test_schedule(
  from : @time.Date,
  to : @time.Date,
  rule : @time.DateGeneration,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.Schedule::new(
    from,
    to,
    @time.Period::new(3, @time.Months),
    cds_test_calendar(),
    @time.Following,
    @time.Unadjusted,
    rule,
    false,
  )
}

///|
fn check_cds_grid_case(
  trade_date : @time.Date,
  tenor : @time.Period,
  rule : @time.DateGeneration,
  expected_start : @time.Date,
  expected_maturity : @time.Date,
) -> Unit raise {
  let maturity = cdsMaturity(trade_date, tenor, rule)
  assert_eq(maturity, expected_maturity)
  let schedule = make_cds_test_schedule(trade_date, maturity, rule)
  assert_eq(schedule.start_date(), expected_start)
  assert_eq(schedule.end_date(), expected_maturity)
}

///|
fn dates_from_ymd(
  date_parts : ArrayView[(Int32, Int32, Int32)],
) -> Array[@time.Date] raise {
  date_parts.map(fn(parts) raise {
    let (year, month, day) = parts
    cds_test_date(year, month, day)
  })
}

///|
fn check_cds_grid_rows(
  trade_dates : ArrayView[@time.Date],
  expected_starts : ArrayView[@time.Date],
  rule : @time.DateGeneration,
  tenor_cases : ArrayView[(Int32, @time.TimeUnit, Array[@time.Date])],
) -> Unit raise {
  assert_eq(trade_dates.length(), expected_starts.length())
  for (length, unit, expected_maturities) in tenor_cases {
    assert_eq(expected_maturities.length(), trade_dates.length())
    let tenor = @time.Period::new(length, unit)
    for i in 0..<trade_dates.length() {
      check_cds_grid_case(
        trade_dates[i],
        tenor,
        rule,
        expected_starts[i],
        expected_maturities[i],
      )
    }
  }
}

///|
fn check_cds_schedule_dates(
  schedule : @schedules.Schedule,
  expected : ArrayView[@time.Date],
) -> Unit raise {
  assert_eq(schedule.size(), expected.length())
  for i in 0..<expected.length() {
    assert_eq(schedule[i], expected[i])
  }
}

///|
test "schedule.cpp::testCDS2015Convention" {
  let rule = @time.CDS2015
  let tenor = @time.Period::new(5, @time.Years)
  let trade_date = cds_test_date(2016, 12, 12)
  let maturity = cdsMaturity(trade_date, tenor, rule)
  assert_eq(maturity, cds_test_date(2021, 12, 20))
  let schedule = make_cds_test_schedule(trade_date, maturity, rule)
  assert_eq(schedule.start_date(), cds_test_date(2016, 9, 20))
  assert_eq(schedule.end_date(), cds_test_date(2021, 12, 20))

  let raw_maturity = trade_date.add_period(tenor)
  let raw_schedule = make_cds_test_schedule(trade_date, raw_maturity, rule)
  assert_eq(raw_schedule.start_date(), cds_test_date(2016, 9, 20))
  assert_eq(raw_schedule.end_date(), cds_test_date(2021, 12, 20))

  let march_trade = cds_test_date(2017, 3, 1)
  let march_schedule = make_cds_test_schedule(
    march_trade,
    cdsMaturity(march_trade, tenor, rule),
    rule,
  )
  assert_eq(march_schedule.start_date(), cds_test_date(2016, 12, 20))
  assert_eq(march_schedule.end_date(), cds_test_date(2021, 12, 20))

  let march_raw = make_cds_test_schedule(
    march_trade,
    march_trade.add_period(tenor),
    rule,
  )
  assert_eq(march_raw.start_date(), cds_test_date(2016, 12, 20))
  assert_eq(march_raw.end_date(), cds_test_date(2022, 3, 20))

  let roll_date = cds_test_date(2017, 3, 20)
  assert_eq(cdsMaturity(roll_date, tenor, rule), cds_test_date(2022, 6, 20))
  let roll_schedule = make_cds_test_schedule(
    roll_date,
    cdsMaturity(roll_date, tenor, rule),
    rule,
  )
  assert_eq(roll_schedule.start_date(), roll_date)
  assert_eq(roll_schedule.end_date(), cds_test_date(2022, 6, 20))
}

///|
test "schedule.cpp::testCDS2015ConventionGrid" {
  let rule = @time.CDS2015
  let dates = [
    cds_test_date(2016, 3, 19),
    cds_test_date(2016, 3, 20),
    cds_test_date(2016, 3, 21),
    cds_test_date(2016, 6, 19),
    cds_test_date(2016, 6, 20),
    cds_test_date(2016, 6, 21),
    cds_test_date(2016, 9, 19),
    cds_test_date(2016, 9, 20),
    cds_test_date(2016, 9, 21),
    cds_test_date(2016, 12, 19),
    cds_test_date(2016, 12, 20),
    cds_test_date(2016, 12, 21),
  ]
  let cases : Array[(Int32, @time.Date, @time.Date, @time.Date)] = [
    (
      3,
      cds_test_date(2015, 12, 21),
      cds_test_date(2016, 3, 20),
      cds_test_date(2016, 3, 19),
    ),
    (
      3,
      cds_test_date(2015, 12, 21),
      cds_test_date(2016, 9, 20),
      cds_test_date(2016, 3, 20),
    ),
    (
      3,
      cds_test_date(2016, 3, 21),
      cds_test_date(2016, 9, 20),
      cds_test_date(2016, 3, 21),
    ),
    (
      3,
      cds_test_date(2016, 3, 21),
      cds_test_date(2016, 9, 20),
      cds_test_date(2016, 6, 19),
    ),
    (
      3,
      cds_test_date(2016, 6, 20),
      cds_test_date(2016, 9, 20),
      cds_test_date(2016, 6, 20),
    ),
    (
      3,
      cds_test_date(2016, 6, 20),
      cds_test_date(2016, 9, 20),
      cds_test_date(2016, 6, 21),
    ),
    (
      3,
      cds_test_date(2016, 6, 20),
      cds_test_date(2016, 9, 20),
      cds_test_date(2016, 9, 19),
    ),
    (
      3,
      cds_test_date(2016, 9, 20),
      cds_test_date(2017, 3, 20),
      cds_test_date(2016, 9, 20),
    ),
    (
      3,
      cds_test_date(2016, 9, 20),
      cds_test_date(2017, 3, 20),
      cds_test_date(2016, 9, 21),
    ),
    (
      3,
      cds_test_date(2016, 9, 20),
      cds_test_date(2017, 3, 20),
      cds_test_date(2016, 12, 19),
    ),
    (
      3,
      cds_test_date(2016, 12, 20),
      cds_test_date(2017, 3, 20),
      cds_test_date(2016, 12, 20),
    ),
    (
      3,
      cds_test_date(2016, 12, 20),
      cds_test_date(2017, 3, 20),
      cds_test_date(2016, 12, 21),
    ),
  ]
  for (months, expected_start, expected_end, trade_date) in cases {
    check_cds_grid_case(
      trade_date,
      @time.Period::new(months, @time.Months),
      rule,
      expected_start,
      expected_end,
    )
  }
  let expected_starts = [
    cds_test_date(2015, 12, 21),
    cds_test_date(2015, 12, 21),
    cds_test_date(2016, 3, 21),
    cds_test_date(2016, 3, 21),
    cds_test_date(2016, 6, 20),
    cds_test_date(2016, 6, 20),
    cds_test_date(2016, 6, 20),
    cds_test_date(2016, 9, 20),
    cds_test_date(2016, 9, 20),
    cds_test_date(2016, 9, 20),
    cds_test_date(2016, 12, 20),
    cds_test_date(2016, 12, 20),
  ]
  check_cds_grid_rows(dates, expected_starts, rule, [
    (
      6,
      @time.Months,
      [
        cds_test_date(2016, 6, 20),
        cds_test_date(2016, 12, 20),
        cds_test_date(2016, 12, 20),
        cds_test_date(2016, 12, 20),
        cds_test_date(2016, 12, 20),
        cds_test_date(2016, 12, 20),
        cds_test_date(2016, 12, 20),
        cds_test_date(2017, 6, 20),
        cds_test_date(2017, 6, 20),
        cds_test_date(2017, 6, 20),
        cds_test_date(2017, 6, 20),
        cds_test_date(2017, 6, 20),
      ],
    ),
    (
      9,
      @time.Months,
      [
        cds_test_date(2016, 9, 20),
        cds_test_date(2017, 3, 20),
        cds_test_date(2017, 3, 20),
        cds_test_date(2017, 3, 20),
        cds_test_date(2017, 3, 20),
        cds_test_date(2017, 3, 20),
        cds_test_date(2017, 3, 20),
        cds_test_date(2017, 9, 20),
        cds_test_date(2017, 9, 20),
        cds_test_date(2017, 9, 20),
        cds_test_date(2017, 9, 20),
        cds_test_date(2017, 9, 20),
      ],
    ),
    (
      1,
      @time.Years,
      [
        cds_test_date(2016, 12, 20),
        cds_test_date(2017, 6, 20),
        cds_test_date(2017, 6, 20),
        cds_test_date(2017, 6, 20),
        cds_test_date(2017, 6, 20),
        cds_test_date(2017, 6, 20),
        cds_test_date(2017, 6, 20),
        cds_test_date(2017, 12, 20),
        cds_test_date(2017, 12, 20),
        cds_test_date(2017, 12, 20),
        cds_test_date(2017, 12, 20),
        cds_test_date(2017, 12, 20),
      ],
    ),
    (
      5,
      @time.Years,
      [
        cds_test_date(2020, 12, 20),
        cds_test_date(2021, 6, 20),
        cds_test_date(2021, 6, 20),
        cds_test_date(2021, 6, 20),
        cds_test_date(2021, 6, 20),
        cds_test_date(2021, 6, 20),
        cds_test_date(2021, 6, 20),
        cds_test_date(2021, 12, 20),
        cds_test_date(2021, 12, 20),
        cds_test_date(2021, 12, 20),
        cds_test_date(2021, 12, 20),
        cds_test_date(2021, 12, 20),
      ],
    ),
  ])
  check_cds_grid_rows(
    [dates[1], dates[2], dates[3], dates[7], dates[8], dates[9]],
    [
      expected_starts[1],
      expected_starts[2],
      expected_starts[3],
      expected_starts[7],
      expected_starts[8],
      expected_starts[9],
    ],
    rule,
    [
      (
        0,
        @time.Months,
        [
          cds_test_date(2016, 6, 20),
          cds_test_date(2016, 6, 20),
          cds_test_date(2016, 6, 20),
          cds_test_date(2016, 12, 20),
          cds_test_date(2016, 12, 20),
          cds_test_date(2016, 12, 20),
        ],
      ),
    ],
  )
  assert_eq(dates.length(), 12)
}

///|
test "schedule.cpp::testCDS2015ConventionSampleDates" {
  let rule = @time.CDS2015
  let tenor = @time.Period::new(1, @time.Years)
  let expected = [
    cds_test_date(2015, 6, 22),
    cds_test_date(2015, 9, 21),
    cds_test_date(2015, 12, 21),
    cds_test_date(2016, 3, 21),
    cds_test_date(2016, 6, 20),
  ]
  let mut trade_date = cds_test_date(2015, 9, 18)
  let mut schedule = make_cds_test_schedule(
    trade_date,
    cdsMaturity(trade_date, tenor, rule),
    rule,
  )
  check_cds_schedule_dates(schedule, expected)
  trade_date = cds_test_date(2015, 9, 19)
  schedule = make_cds_test_schedule(
    trade_date,
    cdsMaturity(trade_date, tenor, rule),
    rule,
  )
  check_cds_schedule_dates(schedule, expected)

  trade_date = cds_test_date(2015, 9, 20)
  schedule = make_cds_test_schedule(
    trade_date,
    cdsMaturity(trade_date, tenor, rule),
    rule,
  )
  check_cds_schedule_dates(
    schedule,
    [..expected, cds_test_date(2016, 9, 20), cds_test_date(2016, 12, 20)],
  )
  trade_date = cds_test_date(2015, 9, 21)
  schedule = make_cds_test_schedule(
    trade_date,
    cdsMaturity(trade_date, tenor, rule),
    rule,
  )
  check_cds_schedule_dates(schedule, [
    cds_test_date(2015, 9, 21),
    cds_test_date(2015, 12, 21),
    cds_test_date(2016, 3, 21),
    cds_test_date(2016, 6, 20),
    cds_test_date(2016, 9, 20),
    cds_test_date(2016, 12, 20),
  ])

  let trade_2009 = cds_test_date(2009, 6, 20)
  let maturity_2009 = cds_test_date(2009, 12, 20)
  let expected_2009 = [
    cds_test_date(2009, 3, 20),
    cds_test_date(2009, 6, 22),
    cds_test_date(2009, 9, 21),
    cds_test_date(2009, 12, 20),
  ]
  check_cds_schedule_dates(
    make_cds_test_schedule(trade_2009, maturity_2009, rule),
    expected_2009,
  )
  check_cds_schedule_dates(
    make_cds_test_schedule(cds_test_date(2009, 6, 21), maturity_2009, rule),
    expected_2009,
  )
  check_cds_schedule_dates(
    make_cds_test_schedule(cds_test_date(2009, 6, 22), maturity_2009, rule),
    [
      cds_test_date(2009, 6, 22),
      cds_test_date(2009, 9, 21),
      cds_test_date(2009, 12, 20),
    ],
  )
}

///|
test "schedule.cpp::testCDS2015ZeroMonthsMatured" {
  let rule = @time.CDS2015
  let zero_months = @time.Period::new(0, @time.Months)
  for
    trade_date in [
      cds_test_date(2015, 12, 20),
      cds_test_date(2016, 2, 15),
      cds_test_date(2016, 3, 19),
      cds_test_date(2016, 6, 20),
      cds_test_date(2016, 8, 15),
      cds_test_date(2016, 9, 19),
      cds_test_date(2016, 12, 20),
    ] {
    assert_eq(cdsMaturity(trade_date, zero_months, rule), Default::default())
  }
}

///|
test "schedule.cpp::testCDSConventionGrid" {
  let rule = @time.CDS
  let dates = dates_from_ymd([
    (2016, 3, 19),
    (2016, 3, 20),
    (2016, 3, 21),
    (2016, 6, 19),
    (2016, 6, 20),
    (2016, 6, 21),
    (2016, 9, 19),
    (2016, 9, 20),
    (2016, 9, 21),
    (2016, 12, 19),
    (2016, 12, 20),
    (2016, 12, 21),
  ])
  let starts = dates_from_ymd([
    (2015, 12, 21),
    (2015, 12, 21),
    (2016, 3, 21),
    (2016, 3, 21),
    (2016, 6, 20),
    (2016, 6, 20),
    (2016, 6, 20),
    (2016, 9, 20),
    (2016, 9, 20),
    (2016, 9, 20),
    (2016, 12, 20),
    (2016, 12, 20),
  ])
  check_cds_grid_rows(dates, starts, rule, [
    (
      3,
      @time.Months,
      dates_from_ymd([
        (2016, 6, 20),
        (2016, 9, 20),
        (2016, 9, 20),
        (2016, 9, 20),
        (2016, 12, 20),
        (2016, 12, 20),
        (2016, 12, 20),
        (2017, 3, 20),
        (2017, 3, 20),
        (2017, 3, 20),
        (2017, 6, 20),
        (2017, 6, 20),
      ]),
    ),
    (
      6,
      @time.Months,
      dates_from_ymd([
        (2016, 9, 20),
        (2016, 12, 20),
        (2016, 12, 20),
        (2016, 12, 20),
        (2017, 3, 20),
        (2017, 3, 20),
        (2017, 3, 20),
        (2017, 6, 20),
        (2017, 6, 20),
        (2017, 6, 20),
        (2017, 9, 20),
        (2017, 9, 20),
      ]),
    ),
    (
      9,
      @time.Months,
      dates_from_ymd([
        (2016, 12, 20),
        (2017, 3, 20),
        (2017, 3, 20),
        (2017, 3, 20),
        (2017, 6, 20),
        (2017, 6, 20),
        (2017, 6, 20),
        (2017, 9, 20),
        (2017, 9, 20),
        (2017, 9, 20),
        (2017, 12, 20),
        (2017, 12, 20),
      ]),
    ),
    (
      1,
      @time.Years,
      dates_from_ymd([
        (2017, 3, 20),
        (2017, 6, 20),
        (2017, 6, 20),
        (2017, 6, 20),
        (2017, 9, 20),
        (2017, 9, 20),
        (2017, 9, 20),
        (2017, 12, 20),
        (2017, 12, 20),
        (2017, 12, 20),
        (2018, 3, 20),
        (2018, 3, 20),
      ]),
    ),
    (
      5,
      @time.Years,
      dates_from_ymd([
        (2021, 3, 20),
        (2021, 6, 20),
        (2021, 6, 20),
        (2021, 6, 20),
        (2021, 9, 20),
        (2021, 9, 20),
        (2021, 9, 20),
        (2021, 12, 20),
        (2021, 12, 20),
        (2021, 12, 20),
        (2022, 3, 20),
        (2022, 3, 20),
      ]),
    ),
    (
      0,
      @time.Months,
      dates_from_ymd([
        (2016, 3, 20),
        (2016, 6, 20),
        (2016, 6, 20),
        (2016, 6, 20),
        (2016, 9, 20),
        (2016, 9, 20),
        (2016, 9, 20),
        (2016, 12, 20),
        (2016, 12, 20),
        (2016, 12, 20),
        (2017, 3, 20),
        (2017, 3, 20),
      ]),
    ),
  ])
  check_cds_grid_case(
    cds_test_date(2016, 3, 19),
    @time.Period::new(3, @time.Months),
    rule,
    cds_test_date(2015, 12, 21),
    cds_test_date(2016, 6, 20),
  )
  check_cds_grid_case(
    cds_test_date(2016, 3, 20),
    @time.Period::new(3, @time.Months),
    rule,
    cds_test_date(2015, 12, 21),
    cds_test_date(2016, 9, 20),
  )
  check_cds_grid_case(
    cds_test_date(2016, 12, 20),
    @time.Period::new(5, @time.Years),
    rule,
    cds_test_date(2016, 12, 20),
    cds_test_date(2022, 3, 20),
  )
}

///|
test "schedule.cpp::testCDSConventionSampleDates" {
  let rule = @time.CDS
  let tenor = @time.Period::new(1, @time.Years)
  let expected = [
    cds_test_date(2015, 6, 22),
    cds_test_date(2015, 9, 21),
    cds_test_date(2015, 12, 21),
    cds_test_date(2016, 3, 21),
    cds_test_date(2016, 6, 20),
    cds_test_date(2016, 9, 20),
  ]
  for trade_date in [cds_test_date(2015, 9, 18), cds_test_date(2015, 9, 19)] {
    check_cds_schedule_dates(
      make_cds_test_schedule(
        trade_date,
        cdsMaturity(trade_date, tenor, rule),
        rule,
      ),
      expected,
    )
  }
  check_cds_schedule_dates(
    make_cds_test_schedule(
      cds_test_date(2015, 9, 20),
      cdsMaturity(cds_test_date(2015, 9, 20), tenor, rule),
      rule,
    ),
    [..expected, cds_test_date(2016, 12, 20)],
  )
  let maturity_2009 = cds_test_date(2009, 12, 20)
  check_cds_schedule_dates(
    make_cds_test_schedule(cds_test_date(2009, 6, 20), maturity_2009, rule),
    [
      cds_test_date(2009, 3, 20),
      cds_test_date(2009, 6, 22),
      cds_test_date(2009, 9, 21),
      cds_test_date(2009, 12, 20),
    ],
  )
  check_cds_schedule_dates(
    make_cds_test_schedule(cds_test_date(2009, 6, 21), maturity_2009, rule),
    [
      cds_test_date(2009, 3, 20),
      cds_test_date(2009, 6, 22),
      cds_test_date(2009, 9, 21),
      cds_test_date(2009, 12, 20),
    ],
  )
  check_cds_schedule_dates(
    make_cds_test_schedule(cds_test_date(2009, 6, 22), maturity_2009, rule),
    [
      cds_test_date(2009, 6, 22),
      cds_test_date(2009, 9, 21),
      cds_test_date(2009, 12, 20),
    ],
  )
}

///|
test "schedule.cpp::testOldCDSConventionGrid" {
  let rule = @time.OldCDS
  let dates = dates_from_ymd([
    (2016, 3, 19),
    (2016, 3, 20),
    (2016, 3, 21),
    (2016, 6, 19),
    (2016, 6, 20),
    (2016, 6, 21),
    (2016, 9, 19),
    (2016, 9, 20),
    (2016, 9, 21),
    (2016, 12, 19),
    (2016, 12, 20),
    (2016, 12, 21),
  ])
  let starts = dates.copy()
  check_cds_grid_rows(dates, starts, rule, [
    (
      3,
      @time.Months,
      dates_from_ymd([
        (2016, 6, 20),
        (2016, 9, 20),
        (2016, 9, 20),
        (2016, 9, 20),
        (2016, 12, 20),
        (2016, 12, 20),
        (2016, 12, 20),
        (2017, 3, 20),
        (2017, 3, 20),
        (2017, 3, 20),
        (2017, 6, 20),
        (2017, 6, 20),
      ]),
    ),
    (
      6,
      @time.Months,
      dates_from_ymd([
        (2016, 9, 20),
        (2016, 12, 20),
        (2016, 12, 20),
        (2016, 12, 20),
        (2017, 3, 20),
        (2017, 3, 20),
        (2017, 3, 20),
        (2017, 6, 20),
        (2017, 6, 20),
        (2017, 6, 20),
        (2017, 9, 20),
        (2017, 9, 20),
      ]),
    ),
    (
      9,
      @time.Months,
      dates_from_ymd([
        (2016, 12, 20),
        (2017, 3, 20),
        (2017, 3, 20),
        (2017, 3, 20),
        (2017, 6, 20),
        (2017, 6, 20),
        (2017, 6, 20),
        (2017, 9, 20),
        (2017, 9, 20),
        (2017, 9, 20),
        (2017, 12, 20),
        (2017, 12, 20),
      ]),
    ),
    (
      1,
      @time.Years,
      dates_from_ymd([
        (2017, 3, 20),
        (2017, 6, 20),
        (2017, 6, 20),
        (2017, 6, 20),
        (2017, 9, 20),
        (2017, 9, 20),
        (2017, 9, 20),
        (2017, 12, 20),
        (2017, 12, 20),
        (2017, 12, 20),
        (2018, 3, 20),
        (2018, 3, 20),
      ]),
    ),
    (
      5,
      @time.Years,
      dates_from_ymd([
        (2021, 3, 20),
        (2021, 6, 20),
        (2021, 6, 20),
        (2021, 6, 20),
        (2021, 9, 20),
        (2021, 9, 20),
        (2021, 9, 20),
        (2021, 12, 20),
        (2021, 12, 20),
        (2021, 12, 20),
        (2022, 3, 20),
        (2022, 3, 20),
      ]),
    ),
  ])
  check_cds_grid_case(
    cds_test_date(2016, 3, 19),
    @time.Period::new(3, @time.Months),
    rule,
    cds_test_date(2016, 3, 19),
    cds_test_date(2016, 6, 20),
  )
  check_cds_grid_case(
    cds_test_date(2016, 3, 20),
    @time.Period::new(3, @time.Months),
    rule,
    cds_test_date(2016, 3, 20),
    cds_test_date(2016, 9, 20),
  )
  check_cds_grid_case(
    cds_test_date(2016, 12, 20),
    @time.Period::new(5, @time.Years),
    rule,
    cds_test_date(2016, 12, 20),
    cds_test_date(2022, 3, 20),
  )
}

///|
test "schedule.cpp::testOldCDSConventionSampleDates" {
  let rule = @time.OldCDS
  let tenor = @time.Period::new(1, @time.Years)
  let maturity = cdsMaturity(cds_test_date(2015, 9, 18), tenor, rule)
  let expected = [
    cds_test_date(2015, 9, 18),
    cds_test_date(2015, 12, 21),
    cds_test_date(2016, 3, 21),
    cds_test_date(2016, 6, 20),
    cds_test_date(2016, 9, 20),
  ]
  for trade_date in [cds_test_date(2015, 9, 18), cds_test_date(2015, 9, 19)] {
    check_cds_schedule_dates(
      make_cds_test_schedule(trade_date, maturity, rule),
      [trade_date, ..expected[1:]],
    )
  }
  let rolled_trade_date = cds_test_date(2015, 9, 20)
  check_cds_schedule_dates(
    make_cds_test_schedule(
      rolled_trade_date,
      cdsMaturity(rolled_trade_date, tenor, rule),
      rule,
    ),
    [rolled_trade_date, ..expected[1:], cds_test_date(2016, 12, 20)],
  )
  let monday_trade_date = cds_test_date(2015, 9, 21)
  let monday_maturity = cdsMaturity(monday_trade_date, tenor, rule)
  assert_eq(monday_maturity, cds_test_date(2016, 12, 20))
  check_cds_schedule_dates(
    make_cds_test_schedule(monday_trade_date, monday_maturity, rule),
    [
      monday_trade_date,
      cds_test_date(2015, 12, 21),
      cds_test_date(2016, 3, 21),
      cds_test_date(2016, 6, 20),
      cds_test_date(2016, 9, 20),
      cds_test_date(2016, 12, 20),
    ],
  )
  for trade_date in [cds_test_date(2015, 11, 19), cds_test_date(2015, 11, 20)] {
    check_cds_schedule_dates(
      make_cds_test_schedule(trade_date, monday_maturity, rule),
      [trade_date, ..expected[1:], cds_test_date(2016, 12, 20)],
    )
  }
  check_cds_schedule_dates(
    make_cds_test_schedule(cds_test_date(2015, 11, 21), monday_maturity, rule),
    [
      cds_test_date(2015, 11, 21),
      cds_test_date(2016, 3, 21),
      cds_test_date(2016, 6, 20),
      cds_test_date(2016, 9, 20),
      cds_test_date(2016, 12, 20),
    ],
  )
}
