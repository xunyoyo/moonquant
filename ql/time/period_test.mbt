// Ported from QuantLib v1.44 period.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2014 Ferdinando Ametrano
// QuantLib test source is test-suite/period.cpp.

///|
test "period.cpp::testConvertToMonths" {
  assert_eq(@time.months(@time.Period::new(0, @time.Months)), 0.0)
  assert_eq(@time.months(@time.Period::new(1, @time.Months)), 1.0)
  assert_eq(@time.months(@time.Period::new(5, @time.Months)), 5.0)
  assert_eq(@time.months(@time.Period::new(1, @time.Years)), 12.0)
  assert_eq(@time.months(@time.Period::new(3, @time.Years)), 36.0)
}

///|
test "period.cpp::testConvertToWeeks" {
  assert_eq(@time.weeks(@time.Period::new(0, @time.Weeks)), 0.0)
  assert_eq(@time.weeks(@time.Period::new(1, @time.Weeks)), 1.0)
  assert_eq(@time.weeks(@time.Period::new(5, @time.Weeks)), 5.0)
  let tolerance = 1.0e-15
  @testkit.assert_close_fraction(
    @time.weeks(@time.Period::new(1, @time.Days)),
    1.0 / 7.0,
    tolerance,
  )
  @testkit.assert_close_fraction(
    @time.weeks(@time.Period::new(3, @time.Days)),
    3.0 / 7.0,
    tolerance,
  )
  @testkit.assert_close_fraction(
    @time.weeks(@time.Period::new(11, @time.Days)),
    11.0 / 7.0,
    tolerance,
  )
}

///|
test "period.cpp::testConvertToYears" {
  assert_eq(@time.years(@time.Period::new(0, @time.Years)), 0.0)
  assert_eq(@time.years(@time.Period::new(1, @time.Years)), 1.0)
  assert_eq(@time.years(@time.Period::new(5, @time.Years)), 5.0)
  let tolerance = 1.0e-15
  @testkit.assert_close_fraction(
    @time.years(@time.Period::new(1, @time.Months)),
    1.0 / 12.0,
    tolerance,
  )
  @testkit.assert_close_fraction(
    @time.years(@time.Period::new(8, @time.Months)),
    8.0 / 12.0,
    tolerance,
  )
  assert_eq(@time.years(@time.Period::new(12, @time.Months)), 1.0)
  @testkit.assert_close_fraction(
    @time.years(@time.Period::new(18, @time.Months)),
    1.5,
    tolerance,
  )
}

///|
test "period.cpp::testFrequencyComputation" {
  let frequencies = [
    @time.NoFrequency,
    @time.Once,
    @time.Annual,
    @time.Semiannual,
    @time.EveryFourthMonth,
    @time.Quarterly,
    @time.Bimonthly,
    @time.Monthly,
    @time.EveryFourthWeek,
    @time.Biweekly,
    @time.Weekly,
    @time.Daily,
  ]
  for frequency in frequencies {
    assert_eq(@time.Period::from_frequency(frequency).frequency(), frequency)
  }
  let other_frequency = Ok(
    @time.Period::from_frequency(@time.OtherFrequency).frequency(),
  ) catch {
    error => Err(error)
  }
  assert_true(
    other_frequency is Err(@base.QlError::Failure("unknown frequency")),
  )
  assert_eq(@time.Period::new(1, @time.Years).frequency(), @time.Annual)
  assert_eq(@time.Period::new(6, @time.Months).frequency(), @time.Semiannual)
  assert_eq(
    @time.Period::new(4, @time.Months).frequency(),
    @time.EveryFourthMonth,
  )
  assert_eq(@time.Period::new(3, @time.Months).frequency(), @time.Quarterly)
  assert_eq(@time.Period::new(2, @time.Months).frequency(), @time.Bimonthly)
  assert_eq(@time.Period::new(1, @time.Months).frequency(), @time.Monthly)
  assert_eq(
    @time.Period::new(4, @time.Weeks).frequency(),
    @time.EveryFourthWeek,
  )
  assert_eq(@time.Period::new(2, @time.Weeks).frequency(), @time.Biweekly)
  assert_eq(@time.Period::new(1, @time.Weeks).frequency(), @time.Weekly)
  assert_eq(@time.Period::new(1, @time.Days).frequency(), @time.Daily)
}

///|
test "period.cpp::testNegativePeriodComparison" {
  let values = [
    @time.Period::new(1, @time.Days),
    @time.Period::new(27, @time.Days),
    @time.Period::new(28, @time.Days),
    @time.Period::new(30, @time.Days),
    @time.Period::new(31, @time.Days),
    @time.Period::new(32, @time.Days),
    @time.Period::new(365, @time.Days),
    @time.Period::new(366, @time.Days),
    @time.Period::new(367, @time.Days),
    @time.Period::new(1, @time.Weeks),
    @time.Period::new(4, @time.Weeks),
    @time.Period::new(5, @time.Weeks),
    @time.Period::new(52, @time.Weeks),
    @time.Period::new(53, @time.Weeks),
    @time.Period::new(1, @time.Months),
    @time.Period::new(2, @time.Months),
    @time.Period::new(12, @time.Months),
    @time.Period::new(1, @time.Years),
    @time.Period::new(2, @time.Years),
  ]
  for left in values {
    for right in values {
      let positive = Some(@time.Period::less_than(left, right)) catch {
        _ => None
      }
      let negative = Some(@time.Period::less_than(-right, -left)) catch {
        _ => None
      }
      assert_eq(positive, negative)
    }
  }
}

///|
test "period.cpp::testNormalization" {
  let values = [
    @time.Period::new(0, @time.Days),
    @time.Period::new(0, @time.Weeks),
    @time.Period::new(0, @time.Months),
    @time.Period::new(0, @time.Years),
    @time.Period::new(3, @time.Days),
    @time.Period::new(7, @time.Days),
    @time.Period::new(14, @time.Days),
    @time.Period::new(30, @time.Days),
    @time.Period::new(60, @time.Days),
    @time.Period::new(365, @time.Days),
    @time.Period::new(1, @time.Weeks),
    @time.Period::new(2, @time.Weeks),
    @time.Period::new(4, @time.Weeks),
    @time.Period::new(8, @time.Weeks),
    @time.Period::new(52, @time.Weeks),
    @time.Period::new(1, @time.Months),
    @time.Period::new(2, @time.Months),
    @time.Period::new(6, @time.Months),
    @time.Period::new(12, @time.Months),
    @time.Period::new(18, @time.Months),
    @time.Period::new(24, @time.Months),
    @time.Period::new(1, @time.Years),
    @time.Period::new(2, @time.Years),
  ]
  for first in values {
    let normalized_first = first.normalized()
    assert_true(normalized_first.equal_checked(first))
    for second in values {
      let normalized_second = second.normalized()
      let comparison = Some(first.equal_checked(second)) catch { _ => None }
      if comparison is Some(true) {
        assert_eq(
          (normalized_first.units(), normalized_first.length()),
          (normalized_second.units(), normalized_second.length()),
        )
      }
      if normalized_first.units() == normalized_second.units() &&
        normalized_first.length() == normalized_second.length() {
        assert_true(first.equal_checked(second))
      }
    }
  }
}

///|
test "period.cpp::testOperators" {
  let period = @time.Period::new(3, @time.Days)
  period.mul_assign(2)
  assert_true(period.equal_checked(@time.Period::new(6, @time.Days)))
  period.sub_assign(@time.Period::new(2, @time.Days))
  assert_true(period.equal_checked(@time.Period::new(4, @time.Days)))
}

///|
test "period.cpp::testWeeksDaysAlgebra" {
  let two_weeks = @time.Period::new(2, @time.Weeks)
  let one_week = @time.Period::new(1, @time.Weeks)
  let three_days = @time.Period::new(3, @time.Days)
  let one_day = @time.Period::new(1, @time.Days)
  let zero_days = @time.Period::new(0, @time.Days)
  assert_true(two_weeks.divide(2).equal_checked(one_week))
  assert_true(one_week.divide(7).equal_checked(one_day))
  let sum = three_days.copy()
  sum.add_assign(one_day)
  assert_true(sum.equal_checked(@time.Period::new(4, @time.Days)))
  sum.add_assign(one_week)
  assert_true(sum.equal_checked(@time.Period::new(11, @time.Days)))
  assert_true(one_week.add_checked(zero_days).equal_checked(one_week))
  assert_true(
    one_week
    .add_checked(one_day.multiply(3))
    .equal_checked(@time.Period::new(10, @time.Days)),
  )
  assert_true(
    one_week.add_checked(one_day.multiply(7)).equal_checked(two_weeks),
  )
  let seven_days = @time.Period::new(7, @time.Days)
  assert_eq(seven_days.length(), 7)
  assert_eq(seven_days.units(), @time.Days)
}

///|
test "period.cpp::testYearsMonthsAlgebra" {
  let one_year = @time.Period::new(1, @time.Years)
  let six_months = @time.Period::new(6, @time.Months)
  let three_months = @time.Period::new(3, @time.Months)
  assert_true(one_year.divide(4).equal_checked(three_months))
  assert_true(one_year.divide(2).equal_checked(six_months))
  let sum = three_months.copy()
  sum.add_assign(six_months)
  assert_true(sum.equal_checked(@time.Period::new(9, @time.Months)))
  sum.add_assign(one_year)
  assert_true(sum.equal_checked(@time.Period::new(21, @time.Months)))
  let twelve_months = @time.Period::new(12, @time.Months)
  assert_eq(twelve_months.length(), 12)
  assert_eq(twelve_months.units(), @time.Months)
  let normalized_twelve_months = @time.Period::new(12, @time.Months)
  normalized_twelve_months.normalize()
  assert_eq(normalized_twelve_months.length(), 1)
  assert_eq(normalized_twelve_months.units(), @time.Years)
}

///|
test "period arithmetic preserves units and the receiver on failure" {
  let period = @time.Period::new(1, @time.Weeks)
  let month = @time.Period::new(1, @time.Months)
  let invalid_sum = Ok(period.add_assign(month)) catch { error => Err(error) }
  assert_true(
    invalid_sum
    is Err(@base.QlError::Requirement("impossible addition between 1W and 1M")),
  )
  let unsupported = Ok(period.add_checked(@time.Period::new(0, @time.Hours))) catch {
    error => Err(error)
  }
  assert_true(
    unsupported is Err(@base.QlError::Failure("unknown time unit (4)")),
  )
  let invalid_division = Ok(period.div_assign(2)) catch { error => Err(error) }
  assert_true(
    invalid_division
    is Err(@base.QlError::Requirement("1W cannot be divided by 2")),
  )
  let zero_division = Ok(period.div_assign(0)) catch { error => Err(error) }
  assert_true(
    zero_division
    is Err(@base.QlError::Requirement("cannot be divided by zero")),
  )
  assert_eq((period.length(), period.units()), (1, @time.Weeks))
  period.div_assign(7)
  assert_eq((period.length(), period.units()), (1, @time.Days))
}

///|
test "period format holders copy their inputs and preserve formatting errors" {
  let period = @time.Period::new(7, @time.Days)
  let long = @time.long_period(period)
  let short = @time.short_period(period)
  period.normalize()
  assert_eq(long.format(), "7 days")
  assert_eq(short.format(), "7D")
  assert_eq(period.format_short(), "1W")
  assert_eq(@time.long_period(period).format(), "1 week")
  let hours = @time.Period::new(2, @time.Hours)
  assert_eq(@time.short_period(hours).format(), "2h")
  let unsupported_long = Ok(@time.long_period(hours).format()) catch {
    error => Err(error)
  }
  assert_true(
    unsupported_long is Err(@base.QlError::Failure("unknown time unit (4)")),
  )
  let milliseconds = @time.Period::new(1, @time.Milliseconds)
  let unsupported_short = Ok(@time.short_period(milliseconds).format()) catch {
    error => Err(error)
  }
  assert_true(
    unsupported_short is Err(@base.QlError::Failure("unknown time unit (7)")),
  )
}
