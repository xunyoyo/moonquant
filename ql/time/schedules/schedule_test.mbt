// Ported from QuantLib v1.44 test-suite/schedule.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 StatPro Italia srl

///|
test "default schedules have an empty calendar" {
  let explicit = @schedules.Schedule::empty_schedule()
  let implicit : @schedules.Schedule = Default::default()
  let supplied = @schedules.Schedule::from_dates([])
  assert_true(explicit.empty())
  assert_true(explicit.calendar().empty())
  assert_true(implicit.empty())
  assert_true(implicit.calendar().empty())
  assert_true(supplied.empty())
  assert_false(supplied.calendar().empty())
  assert_eq(supplied.calendar().name(), "Null")
  assert_eq(supplied.business_day_convention(), @time.Unadjusted)
}

///|
test "forward month-end schedule and truncation preserve dates and flags" {
  let jan31 = @time.Date::new(2024, 1, 31)
  let feb29 = @time.Date::new(2024, 2, 29)
  let mar15 = @time.Date::new(2024, 3, 15)
  let mar31 = @time.Date::new(2024, 3, 31)
  let apr15 = @time.Date::new(2024, 4, 15)
  let schedule = @schedules.MakeSchedule::new()
    .from(jan31)
    .to(apr15)
    .with_frequency(Monthly)
    .forwards()
    .end_of_month()
    .build()
  assert_eq(schedule.dates(), [jan31, feb29, mar31, apr15])
  assert_eq(schedule.regularity(), [true, true, false])
  assert_eq(schedule[1], feb29)
  assert_true(schedule.is_regular(1))
  assert_eq(schedule.lower_bound(ref_date=mar15), 2)
  assert_eq(schedule.previous_date(mar31), feb29)
  assert_eq(schedule.next_date(mar31), mar31)
  assert_eq(schedule.after(mar15).dates(), [mar15, mar31, apr15])
  assert_eq(schedule.after(mar15).regularity(), [false, false])
  assert_eq(schedule.until(mar15).dates(), [jan31, feb29, mar15])
  assert_eq(schedule.until(mar15).regularity(), [true, false])
  assert_eq(schedule.after(feb29).regularity(), [true, false])
  assert_eq(schedule.until(mar31).regularity(), [true, true])
  assert_eq(schedule.dates(), [jan31, feb29, mar31, apr15])
}

///|
test "date-list schedule owns its inputs and returns copies" {
  let first = @time.Date::new(2024, 1, 31)
  let last = @time.Date::new(2024, 2, 29)
  let dates = [first, last]
  let flags = [true]
  let tenor = @time.Period::new(1, Months)
  let schedule = @schedules.Schedule::from_dates(
    dates,
    tenor~,
    is_regular=flags,
  )
  dates[0] = last
  flags[0] = false
  tenor.mul_assign(2)
  let dates_out = schedule.dates()
  dates_out[1] = first
  let flags_out = schedule.regularity()
  flags_out[0] = false
  let tenor_out = schedule.tenor()
  tenor_out.mul_assign(2)
  assert_eq(schedule.dates(), [first, last])
  assert_eq(schedule.regularity(), [true])
  assert_eq(schedule.tenor().length(), 1)
}

///|
test "quarterly twentieth uses the previous IMM month" {
  let may = @time.Date::new(2024, 5, 21)
  assert_eq(
    @schedules.previous_twentieth(may, Twentieth),
    @time.Date::new(2024, 5, 20),
  )
  assert_eq(
    @schedules.previous_twentieth(may, TwentiethIMM),
    @time.Date::new(2024, 3, 20),
  )
}

///|
#callsite(autofill(loc))
fn check_schedule_dates(
  schedule : @schedules.Schedule,
  expected : ArrayView[(Int32, Int32, Int32)],
  loc~ : SourceLoc,
) -> Unit raise {
  assert_eq(schedule.size(), expected.length(), loc~)
  for i in 0..<expected.length() {
    let (year, month, day) = expected[i]
    assert_eq(schedule[i], @time.Date::new(year, month, day), loc~)
  }
}

///|
fn target_calendar() -> @time.Calendar {
  @time.Calendar::new(implementation=Some(@calendars.TARGET::new()))
}

///|
fn japan_calendar() -> @time.Calendar {
  @time.Calendar::new(implementation=Some(@calendars.Japan::new()))
}

///|
fn us_government_bond_calendar() -> @time.Calendar {
  @time.Calendar::new(
    implementation=Some(@calendars.UnitedStates::new(market=GovernmentBond)),
  )
}

///|
fn null_test_calendar() -> @time.Calendar {
  @time.Calendar::new(implementation=Some(@time.NullCalendar::new()))
}

///|
test "schedule.cpp::testDailySchedule" {
  let start = @time.Date::new(2012, 1, 17)
  let schedule = @schedules.MakeSchedule::new()
    .from(start)
    .to(start.add_days(7))
    .with_calendar(target_calendar())
    .with_frequency(Daily)
    .with_convention(Preceding)
    .build()

  // Weekend dates would both adjust to Friday and must be skipped.
  check_schedule_dates(schedule, [
    (2012, 1, 17),
    (2012, 1, 18),
    (2012, 1, 19),
    (2012, 1, 20),
    (2012, 1, 23),
    (2012, 1, 24),
  ])
}

///|
test "schedule.cpp::testEomAdjustment" {
  let start = @time.Date::new(2024, 2, 29)
  let end = start.add_period(@time.Period::new(1, Years))
  let cases : Array[(@time.BusinessDayConvention, Array[(Int32, Int32, Int32)])] = [
    (
      Unadjusted,
      [
        (2024, 2, 29),
        (2024, 3, 31),
        (2024, 4, 30),
        (2024, 5, 31),
        (2024, 6, 30),
        (2024, 7, 31),
        (2024, 8, 31),
        (2024, 9, 30),
        (2024, 10, 31),
        (2024, 11, 30),
        (2024, 12, 31),
        (2025, 1, 31),
        (2025, 2, 28),
      ],
    ),
    (
      Following,
      [
        (2024, 2, 29),
        (2024, 4, 2),
        (2024, 4, 30),
        (2024, 5, 31),
        (2024, 7, 1),
        (2024, 7, 31),
        (2024, 9, 2),
        (2024, 9, 30),
        (2024, 10, 31),
        (2024, 12, 2),
        (2024, 12, 31),
        (2025, 1, 31),
        (2025, 2, 28),
      ],
    ),
    (
      ModifiedPreceding,
      [
        (2024, 2, 29),
        (2024, 3, 28),
        (2024, 4, 30),
        (2024, 5, 31),
        (2024, 6, 28),
        (2024, 7, 31),
        (2024, 8, 30),
        (2024, 9, 30),
        (2024, 10, 31),
        (2024, 11, 29),
        (2024, 12, 31),
        (2025, 1, 31),
        (2025, 2, 28),
      ],
    ),
  ]
  for row in cases {
    let (convention, expected) = row
    let schedule = @schedules.MakeSchedule::new()
      .from(start)
      .to(end)
      .with_calendar(target_calendar())
      .with_frequency(Monthly)
      .with_convention(convention)
      .end_of_month()
      .build()
    check_schedule_dates(schedule, expected)
  }
}

///|
test "schedule.cpp::testEndDateWithEomAdjustment" {
  let schedule = @schedules.MakeSchedule::new()
    .from(@time.Date::new(2009, 9, 30))
    .to(@time.Date::new(2012, 6, 15))
    .with_calendar(japan_calendar())
    .with_tenor(@time.Period::new(6, Months))
    .with_convention(ModifiedFollowing)
    .with_termination_date_convention(ModifiedFollowing)
    .forwards()
    .end_of_month()
    .build()
  check_schedule_dates(schedule, [
    (2009, 9, 30),
    (2010, 3, 31),
    (2010, 9, 30),
    (2011, 3, 31),
    (2011, 9, 30),
    (2012, 3, 30),
    (2012, 6, 15),
  ])
}

///|
test "schedule.cpp::testDatesPastEndDateWithEomAdjustment" {
  let schedule = @schedules.MakeSchedule::new()
    .from(@time.Date::new(2013, 3, 28))
    .to(@time.Date::new(2015, 3, 30))
    .with_calendar(target_calendar())
    .with_tenor(@time.Period::new(1, Years))
    .with_convention(Unadjusted)
    .with_termination_date_convention(Unadjusted)
    .forwards()
    .end_of_month()
    .build()
  // The March 31 month-end adjustment lies past the schedule end.
  check_schedule_dates(schedule, [(2013, 3, 28), (2014, 3, 31), (2015, 3, 30)])
  assert_false(schedule.is_regular(2))
}

///|
test "schedule.cpp::testDatesSameAsEndDateWithEomAdjustment" {
  let schedule = @schedules.MakeSchedule::new()
    .from(@time.Date::new(2013, 3, 28))
    .to(@time.Date::new(2015, 3, 31))
    .with_calendar(target_calendar())
    .with_tenor(@time.Period::new(1, Years))
    .with_convention(Unadjusted)
    .with_termination_date_convention(Unadjusted)
    .forwards()
    .end_of_month()
    .build()
  // The March 31 month-end adjustment coincides with the schedule end.
  check_schedule_dates(schedule, [(2013, 3, 28), (2014, 3, 31), (2015, 3, 31)])
  assert_true(schedule.is_regular(2))
}

///|
test "schedule.cpp::testForwardDatesWithEomAdjustment" {
  let schedule = @schedules.MakeSchedule::new()
    .from(@time.Date::new(1996, 8, 31))
    .to(@time.Date::new(1997, 9, 15))
    .with_calendar(us_government_bond_calendar())
    .with_tenor(@time.Period::new(6, Months))
    .with_convention(Unadjusted)
    .with_termination_date_convention(Unadjusted)
    .forwards()
    .end_of_month()
    .build()
  check_schedule_dates(schedule, [
    (1996, 8, 31),
    (1997, 2, 28),
    (1997, 8, 31),
    (1997, 9, 15),
  ])
}

///|
test "schedule.cpp::testBackwardDatesWithEomAdjustment" {
  let schedule = @schedules.MakeSchedule::new()
    .from(@time.Date::new(1996, 8, 22))
    .to(@time.Date::new(1997, 8, 31))
    .with_calendar(us_government_bond_calendar())
    .with_tenor(@time.Period::new(6, Months))
    .with_convention(Unadjusted)
    .with_termination_date_convention(Unadjusted)
    .backwards()
    .end_of_month()
    .build()
  check_schedule_dates(schedule, [
    (1996, 8, 22),
    (1996, 8, 31),
    (1997, 2, 28),
    (1997, 8, 31),
  ])
}

///|
test "schedule.cpp::testDoubleFirstDateWithEomAdjustment" {
  let schedule = @schedules.MakeSchedule::new()
    .from(@time.Date::new(1996, 8, 22))
    .to(@time.Date::new(1997, 8, 31))
    .with_calendar(us_government_bond_calendar())
    .with_tenor(@time.Period::new(6, Months))
    .with_convention(ModifiedFollowing)
    .with_termination_date_convention(Following)
    .backwards()
    .end_of_month()
    .build()
  check_schedule_dates(schedule, [
    (1996, 8, 22),
    (1996, 8, 30),
    (1997, 2, 28),
    (1997, 9, 2),
  ])
}

///|
test "schedule.cpp::testFirstDateWithEomAdjustment" {
  let schedule = @schedules.MakeSchedule::new()
    .from(@time.Date::new(1996, 8, 10))
    .to(@time.Date::new(1998, 8, 10))
    .with_first_date(@time.Date::new(1997, 2, 28))
    .with_calendar(us_government_bond_calendar())
    .with_tenor(@time.Period::new(6, Months))
    .with_convention(ModifiedFollowing)
    .with_termination_date_convention(ModifiedFollowing)
    .forwards()
    .end_of_month()
    .build()
  check_schedule_dates(schedule, [
    (1996, 8, 12),
    (1997, 2, 28),
    (1997, 8, 29),
    (1998, 2, 27),
    (1998, 8, 10),
  ])
}

///|
test "schedule.cpp::testNextToLastWithEomAdjustment" {
  let schedule = @schedules.MakeSchedule::new()
    .from(@time.Date::new(1996, 8, 10))
    .to(@time.Date::new(1998, 8, 10))
    .with_next_to_last_date(@time.Date::new(1998, 2, 28))
    .with_calendar(us_government_bond_calendar())
    .with_tenor(@time.Period::new(6, Months))
    .with_convention(ModifiedFollowing)
    .with_termination_date_convention(ModifiedFollowing)
    .backwards()
    .end_of_month()
    .build()
  check_schedule_dates(schedule, [
    (1996, 8, 12),
    (1996, 8, 30),
    (1997, 2, 28),
    (1997, 8, 29),
    (1998, 2, 27),
    (1998, 8, 10),
  ])
}

///|
test "schedule.cpp::testEffectiveDateWithEomAdjustment" {
  let schedule = @schedules.MakeSchedule::new()
    .from(@time.Date::new(2023, 1, 16))
    .to(@time.Date::new(2023, 3, 16))
    .with_first_date(@time.Date::new(2023, 1, 31))
    .with_calendar(null_test_calendar())
    .with_tenor(@time.Period::new(1, Months))
    .with_convention(Unadjusted)
    .with_termination_date_convention(Unadjusted)
    .forwards()
    .end_of_month()
    .build()
  check_schedule_dates(schedule, [
    (2023, 1, 16),
    (2023, 1, 31),
    (2023, 2, 28),
    (2023, 3, 16),
  ])
}

///|
test "schedule.cpp::testDateConstructor" {
  let dates = [
    @time.Date::new(2015, 5, 16),
    @time.Date::new(2015, 5, 18),
    @time.Date::new(2016, 5, 18),
    @time.Date::new(2017, 12, 31),
  ]
  let schedule1 = @schedules.Schedule::from_dates(dates)
  assert_eq(schedule1.size(), dates.length())
  for i in 0..<dates.length() {
    assert_eq(schedule1[i], dates[i])
  }
  assert_true(schedule1.calendar().equal(null_test_calendar()))
  assert_eq(schedule1.business_day_convention(), @time.Unadjusted)

  let regular = [false, true, false]
  let tenor = @time.Period::new(1, Years)
  let schedule2 = @schedules.Schedule::from_dates(
    dates,
    calendar=target_calendar(),
    convention=Following,
    termination_date_convention=ModifiedPreceding,
    tenor~,
    rule=Backward,
    end_of_month=true,
    is_regular=regular,
  )
  for i in 1..<dates.length() {
    assert_eq(schedule2.is_regular(i), regular[i - 1])
  }
  assert_true(schedule2.calendar().equal(target_calendar()))
  assert_eq(schedule2.business_day_convention(), @time.Following)
  assert_eq(
    schedule2.termination_date_business_day_convention(),
    @time.ModifiedPreceding,
  )
  assert_true(schedule2.tenor().equal_checked(@time.Period::new(1, Years)))
  assert_eq(schedule2.rule(), @time.Backward)
  assert_true(schedule2.end_of_month())
}

///|
test "schedule.cpp::testFourWeeksTenor" {
  ignore(
    @schedules.MakeSchedule::new()
    .from(@time.Date::new(2016, 1, 13))
    .to(@time.Date::new(2016, 5, 4))
    .with_calendar(target_calendar())
    .with_tenor(@time.Period::new(4, Weeks))
    .with_convention(Following)
    .forwards()
    .build(),
  )
}

///|
test "schedule.cpp::testOnceFrequency" {
  let start = @time.Date::new(2016, 1, 13)
  let end = @time.Date::new(2019, 1, 13)
  let schedule = @schedules.MakeSchedule::new()
    .from(start)
    .to(end)
    .with_frequency(Once)
    .forwards()
    .build()
  assert_eq(schedule.size(), 2)
  assert_eq(schedule[0], start)
  assert_eq(schedule[1], end)
}

///|
test "schedule.cpp::testScheduleAlwaysHasAStartDate" {
  let calendar = us_government_bond_calendar()
  let january = @time.Date::new(2017, 1, 10)
  let august = @time.Date::new(2017, 8, 31)
  let end = @time.Date::new(2026, 2, 28)
  let with_first_date = @schedules.MakeSchedule::new()
    .from(january)
    .with_first_date(august)
    .to(end)
    .with_frequency(Semiannual)
    .with_calendar(calendar)
    .with_convention(Unadjusted)
    .backwards()
    .end_of_month(flag=false)
    .build()
  assert_eq(with_first_date.date(0), january)

  let january_start = @schedules.MakeSchedule::new()
    .from(january)
    .to(end)
    .with_frequency(Semiannual)
    .with_calendar(calendar)
    .with_convention(Unadjusted)
    .backwards()
    .end_of_month(flag=false)
    .build()
  assert_eq(january_start.date(0), january)

  let august_start = @schedules.MakeSchedule::new()
    .from(august)
    .to(end)
    .with_frequency(Semiannual)
    .with_calendar(calendar)
    .with_convention(Unadjusted)
    .backwards()
    .end_of_month(flag=false)
    .build()
  assert_eq(august_start.date(0), august)
}

///|
test "schedule.cpp::testShortEomSchedule" {
  let start = @time.Date::new(2019, 2, 21)
  let end = @time.Date::new(2019, 2, 28)
  let schedule = @schedules.MakeSchedule::new()
    .from(start)
    .to(end)
    .with_calendar(target_calendar())
    .with_tenor(@time.Period::new(1, Years))
    .with_convention(ModifiedFollowing)
    .with_termination_date_convention(ModifiedFollowing)
    .backwards()
    .end_of_month(flag=true)
    .build()
  assert_eq(schedule.size(), 2)
  assert_eq(schedule[0], start)
  assert_eq(schedule[1], end)
}

///|
test "schedule.cpp::testFirstDateOnMaturity" {
  let start = @time.Date::new(2016, 9, 20)
  let end = @time.Date::new(2016, 12, 20)
  for rule in [@time.Backward, @time.Forward] {
    let schedule = @schedules.MakeSchedule::new()
      .from(start)
      .to(end)
      .with_first_date(end)
      .with_frequency(Quarterly)
      .with_calendar(us_government_bond_calendar())
      .with_convention(Unadjusted)
      .with_rule(rule)
      .build()
    check_schedule_dates(schedule, [(2016, 9, 20), (2016, 12, 20)])
  }
}

///|
test "schedule.cpp::testNextToLastDateOnStart" {
  let start = @time.Date::new(2016, 9, 20)
  let end = @time.Date::new(2016, 12, 20)
  // The upstream test builds the same backward schedule twice.
  for _ in 0..<2 {
    let schedule = @schedules.MakeSchedule::new()
      .from(start)
      .to(end)
      .with_next_to_last_date(start)
      .with_frequency(Quarterly)
      .with_calendar(us_government_bond_calendar())
      .with_convention(Unadjusted)
      .backwards()
      .build()
    check_schedule_dates(schedule, [(2016, 9, 20), (2016, 12, 20)])
  }
}

///|
test "schedule.cpp::testTruncation" {
  let schedule = @schedules.MakeSchedule::new()
    .from(@time.Date::new(2009, 9, 30))
    .to(@time.Date::new(2020, 6, 15))
    .with_calendar(japan_calendar())
    .with_tenor(@time.Period::new(6, Months))
    .with_convention(ModifiedFollowing)
    .with_termination_date_convention(ModifiedFollowing)
    .forwards()
    .end_of_month()
    .build()

  let until_off_schedule = schedule.until(@time.Date::new(2014, 1, 1))
  check_schedule_dates(until_off_schedule, [
    (2009, 9, 30),
    (2010, 3, 31),
    (2010, 9, 30),
    (2011, 3, 31),
    (2011, 9, 30),
    (2012, 3, 30),
    (2012, 9, 28),
    (2013, 3, 29),
    (2013, 9, 30),
    (2014, 1, 1),
  ])
  assert_eq(until_off_schedule.regularity().last(), Some(false))

  let until_on_schedule = schedule.until(@time.Date::new(2013, 9, 30))
  check_schedule_dates(until_on_schedule, [
    (2009, 9, 30),
    (2010, 3, 31),
    (2010, 9, 30),
    (2011, 3, 31),
    (2011, 9, 30),
    (2012, 3, 30),
    (2012, 9, 28),
    (2013, 3, 29),
    (2013, 9, 30),
  ])
  assert_eq(until_on_schedule.regularity().last(), Some(true))

  let after_off_schedule = schedule.after(@time.Date::new(2014, 1, 1))
  check_schedule_dates(after_off_schedule, [
    (2014, 1, 1),
    (2014, 3, 31),
    (2014, 9, 30),
    (2015, 3, 31),
    (2015, 9, 30),
    (2016, 3, 31),
    (2016, 9, 30),
    (2017, 3, 31),
    (2017, 9, 29),
    (2018, 3, 30),
    (2018, 9, 28),
    (2019, 3, 29),
    (2019, 9, 30),
    (2020, 3, 31),
    (2020, 6, 15),
  ])
  assert_eq(after_off_schedule.regularity().get(0), Some(false))

  let after_on_schedule = schedule.after(@time.Date::new(2018, 9, 28))
  check_schedule_dates(after_on_schedule, [
    (2018, 9, 28),
    (2019, 3, 29),
    (2019, 9, 30),
    (2020, 3, 31),
    (2020, 6, 15),
  ])
  assert_eq(after_on_schedule.regularity().get(0), Some(true))
}

///|
test "schedule.cpp::testBackwardRegularFirstPeriodWithFirstDate" {
  // Issue #405: a supplied first date exactly one EOM tenor from the
  // effective date defines a regular first period.
  let calendar = null_test_calendar()
  let effective = @time.Date::new(2017, 9, 30)
  let termination = @time.Date::new(2024, 9, 30)
  let first_date = @time.Date::new(2018, 3, 31)
  let tenor = @time.Period::from_frequency(Semiannual)
  let backward = @schedules.Schedule::new(
    effective,
    termination,
    tenor,
    calendar,
    Unadjusted,
    Unadjusted,
    Backward,
    true,
    first_date~,
  )
  assert_true(backward.is_regular(1))

  let forward = @schedules.Schedule::new(
    effective,
    termination,
    tenor,
    calendar,
    Unadjusted,
    Unadjusted,
    Forward,
    true,
    first_date~,
  )
  assert_true(forward.is_regular(1))

  let irregular = @schedules.Schedule::new(
    @time.Date::new(2017, 9, 3),
    termination,
    tenor,
    calendar,
    Unadjusted,
    Unadjusted,
    Backward,
    true,
    first_date~,
  )
  assert_false(irregular.is_regular(1))

  let forward_irregular_next_to_last = @schedules.Schedule::new(
    effective,
    termination,
    tenor,
    calendar,
    Unadjusted,
    Unadjusted,
    Forward,
    true,
    next_to_last_date=@time.Date::new(2024, 3, 15),
  )
  let n = forward_irregular_next_to_last.size()
  assert_false(forward_irregular_next_to_last.is_regular(n - 2))
}
