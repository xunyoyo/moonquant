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
