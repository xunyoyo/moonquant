// Ported from QuantLib v1.44 ql/time/date.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2004, 2005, 2006 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2006 Toyin Akin
// Copyright (C) 2015 Klaus Spanderen
// Copyright (C) 2020 Leonardo Arcari
// Copyright (C) 2020 Kline s.r.l.

///|
test "Excel endpoints and round trips" {
  assert_eq(@time.Date::new(1901, 1, 1).serial_number(), 367)
  assert_eq(@time.Date::new(2199, 12, 31).serial_number(), 109574)
  for serial in 367..<=109574 {
    let date = @time.Date::from_serial(serial)
    let (year, month, day) = date.year_month_day()
    assert_eq(@time.Date::new(year, month, day).serial_number(), serial)
  }
}

///|
test "calendar boundaries and checked shifts" {
  let leap = @time.Date::new(2000, 2, 29)
  let march = leap.add_days(1)
  assert_eq(march.year_month_day(), (2000, 3, 1))
  assert_eq(march.sub_days(1).serial_number(), leap.serial_number())
  assert_eq(march.days_since(leap), 1)
  assert_true(leap < march)
  assert_eq(@time.Date::new(2100, 2, 28).add_days(1).day(), 1)
  assert_true((Some(@time.Date::new(2100, 2, 29)) catch { _ => None }) is None)
  assert_true((Some(@time.Date::from_serial(366)) catch { _ => None }) is None)
  assert_true(
    (Some(@time.Date::from_serial(109575)) catch { _ => None }) is None,
  )
  assert_true((Some(leap.sub_days(-2147483648)) catch { _ => None }) is None)
}

///|
test "date period arithmetic clips to the target month and checks the range" {
  let january = @time.Date::new(2020, 1, 31)
  let february = @time.Date::new(2020, 2, 29)
  assert_eq(january.add_period(@time.Period::new(1, @time.Months)), february)
  assert_eq(
    february.add_period(@time.Period::new(1, @time.Years)).year_month_day(),
    (2021, 2, 28),
  )
  assert_eq(
    january.sub_period(@time.Period::new(2, @time.Months)).year_month_day(),
    (2019, 11, 30),
  )
  assert_eq(
    january.add_period(@time.Period::new(1, @time.Weeks)),
    january.add_days(7),
  )
  assert_eq(@time.days_between(january, february), 29.0)
  assert_eq(@time.days_between(february, january), -29.0)
  let unsupported = Ok(january.add_period(@time.Period::new(1, @time.Hours))) catch {
    error => Err(error)
  }
  assert_true(unsupported is Err(@base.QlError::Failure(_)))
  let overflow = Ok(
    january.sub_period(@time.Period::new(-2147483648, @time.Weeks)),
  ) catch {
    error => Err(error)
  }
  assert_true(overflow is Err(@base.QlError::Requirement(_)))
  let before_1900 = Ok(
    @time.Date::min_date().sub_period(@time.Period::new(2, @time.Years)),
  ) catch {
    error => Err(error)
  }
  assert_true(before_1900 is Err(@base.QlError::Postcondition(_)))
  let in_1900 = Ok(
    @time.Date::min_date().sub_period(@time.Period::new(1, @time.Years)),
  ) catch {
    error => Err(error)
  }
  assert_true(in_1900 is Err(@base.QlError::Requirement(_)))
}

///|
test "month boundaries and weekday navigation" {
  let date = @time.Date::from_month(2002, @time.jan, 15)
  assert_eq(date.calendar_month(), @time.January)
  assert_eq(date.day_of_year(), 15)
  assert_eq(date.weekday(), @time.Tuesday)
  assert_eq(date.next_weekday(@time.tue), date)
  assert_eq(date.next_weekday(@time.fri).day(), 18)
  assert_eq(date.next_weekday(@time.mon).day(), 21)
  assert_eq(date.start_of_month().day(), 1)
  assert_true(date.start_of_month().is_start_of_month())
  assert_eq(date.end_of_month().day(), 31)
  assert_true(date.end_of_month().is_end_of_month())
  assert_eq(@time.Date::nth_weekday(4, @time.thu, @time.mar, 1998).day(), 26)
  let missing = Ok(@time.Date::nth_weekday(5, @time.thu, @time.feb, 2021)) catch {
    error => Err(error)
  }
  assert_true(missing is Err(@base.QlError::Requirement(_)))
  assert_eq(@time.Date::max_date().serial_number(), 109574)
  assert_true(@time.Date::is_leap(1900))
  assert_true(@time.Date::is_leap(2000))
  assert_false(@time.Date::is_leap(2100))
  assert_false(@time.Date::is_leap(2200))
}

///|
test "date formatting holders and null date" {
  let date = @time.Date::new(2020, 2, 29)
  assert_eq(Show::to_string(@time.short_date(date)), "02/29/2020")
  assert_eq(Show::to_string(@time.long_date(date)), "February 29th, 2020")
  assert_eq(Show::to_string(@time.iso_date(date)), "2020-02-29")
  assert_eq(Show::to_string(date), "February 29th, 2020")
  assert_eq(
    Show::to_string(@time.formatted_date(date, "%a %b %d %Y (%j) %%")),
    "Sat Feb 29 2020 (060) %",
  )
  let null_date : @time.Date = Default::default()
  assert_true(@base.is_null(null_date))
  assert_eq(null_date.serial_number(), 0)
  assert_eq(Show::to_string(null_date), "null date")
  assert_eq(Show::to_string(@time.short_date(null_date)), "null date")
  assert_eq(Show::to_string(@time.iso_date(null_date)), "null date")
  assert_eq(Show::to_string(@time.formatted_date(null_date, "%Y")), "null date")
  assert_eq(@time.hash_value(date), date.serial_number())
}

///|
test "formatted date starts Sunday and Monday weeks on the right days" {
  for
    sample in [
      (2020, 1, 4, "00 00 2020-01"),
      (2020, 1, 5, "01 00 2020-01"),
      (2020, 1, 6, "01 01 2020-02"),
      (2024, 1, 1, "00 01 2024-01"),
      (2021, 1, 1, "00 00 2020-53"),
      (2018, 12, 31, "52 53 2019-01"),
    ] {
    let (year, month, day, expected) = sample
    let date = @time.Date::new(year, month, day)
    assert_eq(
      Show::to_string(@time.formatted_date(date, "%U %W %G-%V")),
      expected,
    )
  }
}

///|
test "signed period length and unit" {
  let period = @time.Period::new(-3, @time.Months)
  assert_eq(period.length(), -3)
  assert_true(period.units() == @time.Months)
}

///|
test "period equality uses exact unit conversions" {
  let year = @time.Period::new(1, @time.Years)
  let months = @time.Period::new(12, @time.Months)
  assert_eq(year, months)
  assert_eq(months, year)
  assert_eq(
    @time.Period::new(-2, @time.Weeks),
    @time.Period::new(-14, @time.Days),
  )
  assert_eq(@time.Period::new(0, @time.Years), @time.Period::new(0, @time.Days))
  assert_false(
    @time.Period::new(1, @time.Months).equal_checked(
      @time.Period::new(32, @time.Days),
    ),
  )
  assert_false(
    @time.Period::new(2147483647, @time.Years) ==
    @time.Period::new(-12, @time.Months),
  )
}

///|
test "checked period equality raises for overlapping day ranges" {
  let month = @time.Period::new(1, @time.Months)
  assert_true(month.equal_checked(@time.Period::new(1, @time.Months)))
  assert_true(
    @time.Period::new(1, @time.Years).equal_checked(
      @time.Period::new(12, @time.Months),
    ),
  )
  assert_false(month.equal_checked(@time.Period::new(27, @time.Days)))
  for length in [28, 30, 31] {
    let days = @time.Period::new(length, @time.Days)
    let forward = Ok(month.equal_checked(days)) catch { error => Err(error) }
    let reverse = Ok(days.equal_checked(month)) catch { error => Err(error) }
    assert_true(forward is Err(@base.QlError::Failure(_)))
    assert_true(reverse is Err(@base.QlError::Failure(_)))
  }
  let negative = Ok(
    @time.Period::new(-1, @time.Months).equal_checked(
      @time.Period::new(-30, @time.Days),
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(negative is Err(@base.QlError::Failure(_)))
}
