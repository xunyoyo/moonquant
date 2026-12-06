// Ported from QuantLib v1.44 test-suite/daycounters.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2006 Piter Dias
// Copyright (C) 2012 Simon Shakeshaft
// Copyright (c) 2015 Klaus Spanderen

///|
test "ActualActual ISMA handles long first and short last coupons" {
  let dates = [
    @time.Date::new(2024, 1, 15),
    @time.Date::new(2024, 10, 15),
    @time.Date::new(2025, 1, 15),
  ]
  let irregular = [false, false]
  let null_calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
  let calendar = @time.Calendar::new(implementation=Some(null_calendar_impl))
  let schedule = @schedules.Schedule::from_dates(
    dates,
    calendar~,
    convention=@time.Unadjusted,
    tenor=@time.Period::new(6, @time.Months),
    end_of_month=false,
    is_regular=irregular,
  )
  let counter = @daycounters.ActualActual::new(
    @daycounters.ActualActualConvention::ISMA,
    schedule~,
  )
  let first = @time.Date::new(2024, 10, 15)
  let second = @time.Date::new(2025, 4, 15)
  assert_eq(counter.year_fraction(first, second), 182.0 / 365.0)
}

///|
test "daycounters.cpp::testActualActual" {
  let cases = [
    (
      @daycounters.ActualActualConvention::ISDA,
      (2003, 11, 1),
      (2004, 5, 1),
      None,
      0.497724380567,
    ),
    (
      @daycounters.ActualActualConvention::ISMA,
      (2003, 11, 1),
      (2004, 5, 1),
      Some(((2003, 11, 1), (2004, 5, 1))),
      0.500000000000,
    ),
    (
      @daycounters.ActualActualConvention::AFB,
      (2003, 11, 1),
      (2004, 5, 1),
      None,
      0.497267759563,
    ),
    (
      @daycounters.ActualActualConvention::ISDA,
      (1999, 2, 1),
      (1999, 7, 1),
      None,
      0.410958904110,
    ),
    (
      @daycounters.ActualActualConvention::ISMA,
      (1999, 2, 1),
      (1999, 7, 1),
      Some(((1998, 7, 1), (1999, 7, 1))),
      0.410958904110,
    ),
    (
      @daycounters.ActualActualConvention::AFB,
      (1999, 2, 1),
      (1999, 7, 1),
      None,
      0.410958904110,
    ),
    (
      @daycounters.ActualActualConvention::ISDA,
      (1999, 7, 1),
      (2000, 7, 1),
      None,
      1.001377348600,
    ),
    (
      @daycounters.ActualActualConvention::ISMA,
      (1999, 7, 1),
      (2000, 7, 1),
      Some(((1999, 7, 1), (2000, 7, 1))),
      1.000000000000,
    ),
    (
      @daycounters.ActualActualConvention::AFB,
      (1999, 7, 1),
      (2000, 7, 1),
      None,
      1.000000000000,
    ),
    (
      @daycounters.ActualActualConvention::ISDA,
      (2002, 8, 15),
      (2003, 7, 15),
      None,
      0.915068493151,
    ),
    (
      @daycounters.ActualActualConvention::ISMA,
      (2002, 8, 15),
      (2003, 7, 15),
      Some(((2003, 1, 15), (2003, 7, 15))),
      0.915760869565,
    ),
    (
      @daycounters.ActualActualConvention::AFB,
      (2002, 8, 15),
      (2003, 7, 15),
      None,
      0.915068493151,
    ),
    (
      @daycounters.ActualActualConvention::ISDA,
      (2003, 7, 15),
      (2004, 1, 15),
      None,
      0.504004790778,
    ),
    (
      @daycounters.ActualActualConvention::ISMA,
      (2003, 7, 15),
      (2004, 1, 15),
      Some(((2003, 7, 15), (2004, 1, 15))),
      0.500000000000,
    ),
    (
      @daycounters.ActualActualConvention::AFB,
      (2003, 7, 15),
      (2004, 1, 15),
      None,
      0.504109589041,
    ),
    (
      @daycounters.ActualActualConvention::ISDA,
      (1999, 7, 30),
      (2000, 1, 30),
      None,
      0.503892506924,
    ),
    (
      @daycounters.ActualActualConvention::ISMA,
      (1999, 7, 30),
      (2000, 1, 30),
      Some(((1999, 7, 30), (2000, 1, 30))),
      0.500000000000,
    ),
    (
      @daycounters.ActualActualConvention::AFB,
      (1999, 7, 30),
      (2000, 1, 30),
      None,
      0.504109589041,
    ),
    (
      @daycounters.ActualActualConvention::ISDA,
      (2000, 1, 30),
      (2000, 6, 30),
      None,
      0.415300546448,
    ),
    (
      @daycounters.ActualActualConvention::ISMA,
      (2000, 1, 30),
      (2000, 6, 30),
      Some(((2000, 1, 30), (2000, 7, 30))),
      0.417582417582,
    ),
    (
      @daycounters.ActualActualConvention::AFB,
      (2000, 1, 30),
      (2000, 6, 30),
      None,
      0.41530054644,
    ),
  ]
  for (convention, start, end, reference, expected) in cases {
    let counter = @daycounters.ActualActual::new(convention)
    let start = day_counter_test_date(start)
    let end = day_counter_test_date(end)
    let calculated = match reference {
      None => counter.year_fraction(start, end)
      Some((ref_start, ref_end)) =>
        counter.year_fraction(
          start,
          end,
          reference_period_start=day_counter_test_date(ref_start),
          reference_period_end=day_counter_test_date(ref_end),
        )
    }
    @testkit.assert_golden(calculated, expected, atol=1.0e-10, rtol=0.0)
  }
}

///|
fn isma_year_fraction_with_reference_dates(
  day_counter : @time.DayCounter,
  start : @time.Date,
  end : @time.Date,
  ref_start : @time.Date,
  ref_end : @time.Date,
) -> Double raise @base.QlError {
  let reference_days = day_counter.day_count(ref_start, ref_end).to_double()
  let coupons_per_year = @core_math.round(365.0 / reference_days)
  day_counter.day_count(start, end).to_double() /
  (reference_days * coupons_per_year)
}

///|
fn actual_actual_day_count_computation(
  schedule : @schedules.Schedule,
  start : @time.Date,
  end : @time.Date,
) -> Double raise @base.QlError {
  let counter = @daycounters.ActualActual::new(ISMA, schedule~).to_day_counter()
  let mut result = 0.0
  for i = 1; i < schedule.size() - 1; i = i + 1 {
    let ref_start = schedule.date(i)
    let ref_end = schedule.date(i + 1)
    if start < ref_end && end > ref_start {
      result += isma_year_fraction_with_reference_dates(
        counter,
        if start > ref_start {
          start
        } else {
          ref_start
        },
        if end < ref_end {
          end
        } else {
          ref_end
        },
        ref_start,
        ref_end,
      )
    }
  }
  result
}

///|
test "daycounters.cpp::testActualActualIsma" {
  let cases = [
    (
      @time.Semiannual,
      false,
      (1999, 1, 30),
      (2000, 6, 30),
      (1999, 7, 30),
      (2000, 1, 30),
      152.0 / (182.0 * 2.0),
    ),
    (
      @time.Quarterly,
      true,
      (1999, 5, 31),
      (2000, 4, 30),
      (1999, 8, 31),
      (1999, 11, 30),
      91.0 / (91.0 * 4.0) + 61.0 / (92.0 * 4.0),
    ),
    (
      @time.Quarterly,
      false,
      (1999, 5, 31),
      (2000, 4, 30),
      (1999, 8, 31),
      (1999, 11, 30),
      91.0 / (91.0 * 4.0) + 61.0 / (90.0 * 4.0),
    ),
  ]
  for
    (
      frequency,
      end_of_month,
      issue,
      maturity,
      first_coupon,
      penultimate,
      expected,
    ) in cases {
    let maturity = day_counter_test_date(maturity)
    let penultimate = day_counter_test_date(penultimate)
    let schedule = @schedules.MakeSchedule::new()
      .from(day_counter_test_date(issue))
      .to(maturity)
      .with_frequency(frequency)
      .with_first_date(day_counter_test_date(first_coupon))
      .with_next_to_last_date(penultimate)
      .end_of_month(flag=end_of_month)
      .build()
    let counter = @daycounters.ActualActual::new(ISMA, schedule~)
    @testkit.assert_golden(
      counter.year_fraction(penultimate, maturity),
      expected,
      atol=1.0e-10,
      rtol=0.0,
    )
  }
}

///|
fn actual_actual_government_bond_calendar() -> @time.Calendar {
  let implementation : &@time.CalendarImpl = @calendars.UnitedStates::new(
    market=GovernmentBond,
  )
  @time.Calendar::new(implementation=Some(implementation))
}

///|
test "daycounters.cpp::testActualActualWithSemiannualSchedule" {
  let calendar = actual_actual_government_bond_calendar()
  let from_date = @time.Date::new(2017, 1, 10)
  let first_coupon = @time.Date::new(2017, 8, 31)
  let quasi_coupon = @time.Date::new(2017, 2, 28)
  let earlier_quasi_coupon = @time.Date::new(2016, 8, 31)
  let maturity = @time.Date::new(2026, 2, 28)
  let schedule = @schedules.MakeSchedule::new()
    .from(from_date)
    .with_first_date(first_coupon)
    .to(maturity)
    .with_frequency(Semiannual)
    .with_calendar(calendar)
    .with_convention(Unadjusted)
    .backwards()
    .end_of_month(flag=true)
    .build()
  let counter = @daycounters.ActualActual::new(ISMA, schedule~)
  let no_schedule = @daycounters.ActualActual::new(ISMA)
  let ref_start = schedule.date(1)
  let ref_end = schedule.date(2)
  assert_eq(counter.year_fraction(ref_start, ref_start), 0.0)
  assert_eq(no_schedule.year_fraction(ref_start, ref_start), 0.0)
  assert_eq(
    no_schedule.year_fraction(
      ref_start,
      ref_start,
      reference_period_start=ref_start,
      reference_period_end=ref_start,
    ),
    0.0,
  )
  assert_eq(counter.year_fraction(ref_start, ref_end), 0.5)
  assert_eq(
    no_schedule.year_fraction(
      ref_start,
      ref_end,
      reference_period_start=ref_start,
      reference_period_end=ref_end,
    ),
    0.5,
  )

  let mut test_date = ref_start
  while test_date < ref_end {
    let explicit = counter.year_fraction(
      test_date,
      ref_end,
      reference_period_start=ref_start,
      reference_period_end=ref_end,
    )
    @testkit.assert_golden(
      explicit,
      counter.year_fraction(test_date, ref_end),
      atol=1.0e-10,
      rtol=0.0,
    )
    test_date = calendar.advance(test_date, 1, Days)
  }

  let calculated = counter.year_fraction(from_date, first_coupon)
  let expected = 0.5 +
    counter.day_count(from_date, quasi_coupon).to_double() /
    (2 * counter.day_count(earlier_quasi_coupon, quasi_coupon)).to_double()
  assert_true((calculated - expected).abs() < 1.0e-10)

  let schedule = @schedules.MakeSchedule::new()
    .from(from_date)
    .with_first_date(first_coupon)
    .to(maturity)
    .with_frequency(Semiannual)
    .with_calendar(calendar)
    .with_convention(Unadjusted)
    .backwards()
    .end_of_month(flag=false)
    .build()
  let start = schedule.date(1)
  let mut end = schedule.date(2)
  let last = schedule.date(schedule.size() - 2)
  let counter = @daycounters.ActualActual::new(ISMA, schedule~)
  while end < last {
    let expected = actual_actual_day_count_computation(schedule, start, end)
    @testkit.assert_golden(
      counter.year_fraction(start, end),
      expected,
      atol=1.0e-8,
      rtol=0.0,
    )
    end = calendar.advance(end, 1, Days)
  }
}

///|
test "daycounters.cpp::testActualActualWithAnnualSchedule" {
  let calendar = actual_actual_government_bond_calendar()
  let schedule = @schedules.MakeSchedule::new()
    .from(@time.Date::new(2017, 1, 10))
    .with_first_date(@time.Date::new(2017, 8, 31))
    .to(@time.Date::new(2026, 2, 28))
    .with_frequency(Annual)
    .with_calendar(calendar)
    .with_convention(Unadjusted)
    .backwards()
    .end_of_month(flag=false)
    .build()
  let ref_start = schedule.date(1)
  let ref_end = schedule.date(2)
  let counter = @daycounters.ActualActual::new(ISMA, schedule~).to_day_counter()
  let mut test_date = ref_start
  while test_date < ref_end {
    let expected = isma_year_fraction_with_reference_dates(
      counter, test_date, ref_end, ref_start, ref_end,
    )
    @testkit.assert_golden(
      counter.year_fraction(test_date, ref_end),
      expected,
      atol=1.0e-10,
      rtol=0.0,
    )
    test_date = calendar.advance(test_date, 1, Days)
  }
}

///|
test "daycounters.cpp::testActualActualWithSchedule" {
  let issue_expected = @time.Date::new(2017, 1, 17)
  let first_coupon_expected = @time.Date::new(2017, 8, 31)
  let implementation : &@time.CalendarImpl = @calendars.Canada::new()
  let schedule = @schedules.MakeSchedule::new()
    .from(issue_expected)
    .with_first_date(first_coupon_expected)
    .to(@time.Date::new(2026, 2, 28))
    .with_frequency(Semiannual)
    .with_calendar(@time.Calendar::new(implementation=Some(implementation)))
    .with_convention(Unadjusted)
    .backwards()
    .end_of_month()
    .build()
  let issue = schedule.date(0)
  let first_coupon = schedule.date(1)
  assert_eq(issue, issue_expected)
  assert_eq(first_coupon, first_coupon_expected)

  let calendar = schedule.calendar()
  let tenor = -schedule.tenor()
  let convention = schedule.business_day_convention()
  let end_of_month = schedule.end_of_month()
  let quasi_coupon_2 = calendar.advance_period(
    first_coupon,
    tenor,
    convention~,
    end_of_month~,
  )
  let quasi_coupon_1 = calendar.advance_period(
    quasi_coupon_2,
    tenor,
    convention~,
    end_of_month~,
  )
  assert_eq(quasi_coupon_2, @time.Date::new(2017, 2, 28))
  assert_eq(quasi_coupon_1, @time.Date::new(2016, 8, 31))
  let counter = @daycounters.ActualActual::new(ISMA, schedule~).to_day_counter()

  let with_reference = counter.year_fraction(
    issue,
    first_coupon,
    reference_period_start=quasi_coupon_2,
    reference_period_end=first_coupon,
  )
  let no_reference = counter.year_fraction(issue, first_coupon)
  let total = isma_year_fraction_with_reference_dates(
      counter, issue, quasi_coupon_2, quasi_coupon_1, quasi_coupon_2,
    ) +
    0.5
  let expected = 0.6160220994
  @testkit.assert_golden(total, expected, atol=1.0e-10, rtol=0.0)
  @testkit.assert_golden(with_reference, expected, atol=1.0e-10, rtol=0.0)
  @testkit.assert_golden(no_reference, with_reference, atol=1.0e-10, rtol=0.0)

  let settlement = @time.Date::new(2017, 1, 29)
  let with_reference = isma_year_fraction_with_reference_dates(
    counter, issue, settlement, quasi_coupon_1, quasi_coupon_2,
  )
  let no_reference = counter.year_fraction(issue, settlement)
  let expected_first_quasi_period = 0.03314917127071823
  @testkit.assert_golden(
    with_reference,
    expected_first_quasi_period,
    atol=1.0e-10,
    rtol=0.0,
  )
  @testkit.assert_golden(no_reference, with_reference, atol=1.0e-10, rtol=0.0)
  let remainder = counter.year_fraction(settlement, first_coupon)
  @testkit.assert_golden(
    expected_first_quasi_period + remainder,
    expected,
    atol=1.0e-10,
    rtol=0.0,
  )

  let settlement = @time.Date::new(2017, 7, 29)
  let no_reference = counter.year_fraction(issue, settlement)
  let with_reference = isma_year_fraction_with_reference_dates(
      counter, issue, quasi_coupon_2, quasi_coupon_1, quasi_coupon_2,
    ) +
    isma_year_fraction_with_reference_dates(
      counter, quasi_coupon_2, settlement, quasi_coupon_2, first_coupon,
    )
  @testkit.assert_golden(no_reference, with_reference, atol=1.0e-10, rtol=0.0)
  let remainder = counter.year_fraction(settlement, first_coupon)
  @testkit.assert_golden(
    total,
    no_reference + remainder,
    atol=1.0e-10,
    rtol=0.0,
  )
}

///|
test "daycounters.cpp::testActualActualOutOfScheduleRange" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2020, 11, 10)
    @observe.Settings::set(evaluation_date=Some(today))
    let implementation : &@time.CalendarImpl = @calendars.China::new(market=IB)
    let schedule = @schedules.Schedule::new(
      @time.Date::new(2019, 5, 21),
      @time.Date::new(2029, 5, 21),
      @time.Period::new(1, Years),
      @time.Calendar::new(implementation=Some(implementation)),
      Unadjusted,
      Unadjusted,
      Backward,
      false,
    )
    let counter = @daycounters.ActualActual::new(Bond, schedule~)
    let end = today.add_period(@time.Period::new(9, Years))
    let result = Ok(counter.year_fraction(today, end)) catch {
      error => Err(error)
    }
    assert_true(
      result
      is Err(@base.QlError::Requirement("Dates out of range of schedule")),
    )
  })
}
