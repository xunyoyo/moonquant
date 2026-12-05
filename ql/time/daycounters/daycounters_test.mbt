// Ported from QuantLib v1.44 test-suite/daycounters.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2006 Piter Dias
// Copyright (C) 2012 Simon Shakeshaft
// Copyright (c) 2015 Klaus Spanderen

///|
fn day_counter_test_date(
  parts : (Int32, Int32, Int32),
) -> @time.Date raise @base.QlError {
  let (year, month, day) = parts
  @time.Date::new(year, month, day)
}

///|
fn day_counter_test_dates() -> Array[@time.Date] raise @base.QlError {
  [
    @time.Date::new(2002, 2, 1),
    @time.Date::new(2002, 2, 4),
    @time.Date::new(2003, 5, 16),
    @time.Date::new(2003, 12, 17),
    @time.Date::new(2004, 12, 17),
    @time.Date::new(2005, 12, 19),
    @time.Date::new(2006, 1, 2),
    @time.Date::new(2006, 3, 13),
    @time.Date::new(2006, 5, 15),
    @time.Date::new(2006, 3, 17),
    @time.Date::new(2006, 5, 15),
    @time.Date::new(2006, 7, 26),
    @time.Date::new(2007, 6, 28),
    @time.Date::new(2009, 9, 16),
    @time.Date::new(2016, 7, 26),
  ]
}

///|
fn check_consecutive_year_fractions(
  counter : @time.DayCounter,
  expected : ArrayView[Double],
) -> Unit raise {
  let dates = day_counter_test_dates()
  for i = 1; i < dates.length(); i = i + 1 {
    @testkit.assert_golden(
      counter.year_fraction(dates[i - 1], dates[i]),
      expected[i - 1],
      atol=1.0e-12,
      rtol=0.0,
    )
  }
}

///|
test "daycounters.cpp::testAct36525" {
  let expected = [
    0.0082135523613963, 1.27583846680356, 0.588637919233402, 1.00205338809035, 1.00479123887748,
    0.0383299110198494, 0.191649555099247, 0.172484599589322, -0.161533196440794,
    0.161533196440794, 0.197125256673511, 0.922655715263518, 2.22039698836413, 6.85831622176591,
  ]
  check_consecutive_year_fractions(
    @daycounters.Actual36525::new().to_day_counter(),
    expected,
  )
}

///|
test "daycounters.cpp::testAct366" {
  let expected = [
    0.00819672131147541, 1.27322404371585, 0.587431693989071, 1.0, 1.00273224043716,
    0.0382513661202186, 0.191256830601093, 0.172131147540984, -0.16120218579235,
    0.16120218579235, 0.19672131147541, 0.920765027322404, 2.21584699453552, 6.84426229508197,
  ]
  check_consecutive_year_fractions(
    @daycounters.Actual366::new().to_day_counter(),
    expected,
  )
}

///|
test "daycounters.cpp::testActual365_Canadian" {
  let counter = @daycounters.Actual365Fixed::new(convention=Canadian)
  let no_reference = Ok(
    counter.year_fraction(
      @time.Date::new(2018, 9, 10),
      @time.Date::new(2019, 9, 10),
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(
    no_reference is Err(@base.QlError::Requirement("invalid refPeriodStart")),
  )
  let short_reference = Ok(
    counter.year_fraction(
      @time.Date::new(2018, 9, 10),
      @time.Date::new(2018, 9, 12),
      reference_period_start=@time.Date::new(2018, 9, 10),
      reference_period_end=@time.Date::new(2018, 9, 15),
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(
    short_reference
    is Err(
      @base.QlError::Requirement(
        "invalid reference period for Act/365 Canadian; must be longer than a month",
      ),
    ),
  )
  let long_reference = Ok(
    counter.year_fraction(
      @time.Date::new(2025, 1, 8),
      @time.Date::new(2027, 1, 8),
      reference_period_start=@time.Date::new(2025, 1, 8),
      reference_period_end=@time.Date::new(2027, 1, 8),
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(
    long_reference
    is Err(
      @base.QlError::Requirement(
        "invalid reference period for Act/365 Canadian; must not be longer than a year",
      ),
    ),
  )
}

///|
test "daycounters.cpp::testSimple" {
  let periods = [
    (@time.Period::new(3, Months), 0.25),
    (@time.Period::new(6, Months), 0.5),
    (@time.Period::new(1, Years), 1.0),
  ]
  let counter = @daycounters.SimpleDayCounter::new()
  let mut start = @time.Date::new(2002, 1, 1)
  let last = @time.Date::new(2005, 12, 31)
  while start <= last {
    for (period, expected) in periods {
      @testkit.assert_golden(
        counter.year_fraction(start, start.add_period(period)),
        expected,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
    start = start.add_days(1)
  }
}

///|
test "daycounters.cpp::testOne" {
  let periods = [
    @time.Period::new(3, Months),
    @time.Period::new(6, Months),
    @time.Period::new(1, Years),
  ]
  let counter = @daycounters.OneDayCounter::new()
  let mut start = @time.Date::new(2004, 1, 1)
  let last = @time.Date::new(2004, 12, 31)
  while start <= last {
    for period in periods {
      @testkit.assert_golden(
        counter.year_fraction(start, start.add_period(period)),
        1.0,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
    start = start.add_days(1)
  }
}

///|
test "daycounters.cpp::testThirty365" {
  let cases = [
    (@time.Date::new(2011, 6, 17), @time.Date::new(2012, 12, 30), 553),
    (@time.Date::new(2025, 3, 31), @time.Date::new(2025, 4, 30), 30),
    (@time.Date::new(2024, 9, 30), @time.Date::new(2025, 3, 31), 180),
    (@time.Date::new(2025, 3, 30), @time.Date::new(2025, 3, 31), 0),
  ]
  let counter = @daycounters.Thirty365::new()
  for (first, second, expected_days) in cases {
    assert_eq(counter.day_count(first, second), expected_days)
    @testkit.assert_golden(
      counter.year_fraction(first, second),
      expected_days.to_double() / 365.0,
      atol=1.0e-12,
      rtol=0.0,
    )
  }
}

///|
test "daycounters.cpp::testActualConsistency" {
  let today_dates = [@time.Date::new(2022, 1, 12)]
  let test_dates = [
    @time.Date::new(2023, 2, 1),
    @time.Date::new(2023, 2, 4),
    @time.Date::new(2024, 5, 16),
    @time.Date::new(2024, 12, 17),
    @time.Date::new(2025, 12, 17),
    @time.Date::new(2026, 12, 19),
    @time.Date::new(2027, 1, 2),
    @time.Date::new(2028, 3, 13),
    @time.Date::new(2028, 5, 15),
    @time.Date::new(2036, 7, 26),
  ]
  let actual365 = @daycounters.Actual365Fixed::new()
  let actual366 = @daycounters.Actual366::new()
  let actual364 = @daycounters.Actual364::new()
  let actual36525 = @daycounters.Actual36525::new()
  let actual360 = @daycounters.Actual360::new()
  let actual360_inclusive = @daycounters.Actual360::new(include_last_day=true)
  for today in today_dates {
    for date in test_dates {
      let t365 = actual365.year_fraction(today, date)
      let t366 = actual366.year_fraction(today, date)
      let t364 = actual364.year_fraction(today, date)
      let t360 = actual360.year_fraction(today, date)
      let t360_inclusive = actual360_inclusive.year_fraction(today, date)
      let t36525 = actual36525.year_fraction(today, date)
      @testkit.assert_golden(t365 * 365.0 / 366.0, t366, atol=1.0e-14, rtol=0.0)
      @testkit.assert_golden(t365 * 365.0 / 364.0, t364, atol=1.0e-14, rtol=0.0)
      @testkit.assert_golden(t365 * 365.0 / 360.0, t360, atol=1.0e-14, rtol=0.0)
      @testkit.assert_golden(t365 * 365.0 / 364.0, t364, atol=1.0e-14, rtol=0.0)
      @testkit.assert_golden(
        t365 * 365.0 / 365.25,
        t36525,
        atol=1.0e-14,
        rtol=0.0,
      )
      @testkit.assert_golden(
        t365 * 365.0 / 360.0,
        (t360_inclusive * 360.0 - 1.0) / 360.0,
        atol=1.0e-14,
        rtol=0.0,
      )
    }
  }
}
