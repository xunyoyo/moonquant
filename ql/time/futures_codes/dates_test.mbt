// Ported from QuantLib v1.44 test-suite/dates.cpp.

///|
test "dates.cpp::canHash" {
  let start = @time.Date::new(2020, 1, 1)
  for i in 0..<500 {
    for j in 0..<500 {
      let left = start.add_days(i)
      let right = start.add_days(j)
      if left == right {
        assert_eq(@time.hash_value(left), @time.hash_value(right))
      } else {
        assert_true(@time.hash_value(left) != @time.hash_value(right))
      }
    }
  }
  assert_eq(@time.hash_value(start), start.serial_number())
}

///|
test "dates.cpp::immDates" {
  let month_codes = ["F", "G", "H", "J", "K", "M", "N", "Q", "U", "V", "X", "Z"]
  let mut counter = @time.Date::new(2000, 1, 1)
  let last = @time.Date::new(2040, 1, 1)
  while counter <= last {
    let imm = IMM::next_date(date=counter, main_cycle=false)
    assert_true(imm > counter)
    assert_true(IMM::is_imm_date(imm, main_cycle=false))
    assert_true(imm <= IMM::next_date(date=counter, main_cycle=true))
    assert_eq(IMM::date(IMM::code(imm), reference_date=counter), imm)
    for year_digit in 0..<10 {
      for month_code in month_codes {
        let code = month_code + year_digit.to_string()
        assert_true(IMM::date(code, reference_date=counter) >= counter)
      }
    }
    counter = counter.add_days(1)
  }
}

///|
test "dates.cpp::isoDates" {
  let input = "2006-01-15"
  let date = @utilities.DateParser::parseISO(input)
  assert_eq(date.year_month_day(), (2006, 1, 15))
}

///|
test "dates.cpp::parseDates" {
  assert_eq(
    @utilities.DateParser::parseFormatted("2006-01-15", "%Y-%m-%d"),
    @time.Date::new(2006, 1, 15),
  )
  assert_eq(
    @utilities.DateParser::parseFormatted("12/02/2012", "%m/%d/%Y"),
    @time.Date::new(2012, 12, 2),
  )
  assert_eq(
    @utilities.DateParser::parseFormatted("12/02/2012", "%d/%m/%Y"),
    @time.Date::new(2012, 2, 12),
  )
  assert_eq(
    @utilities.DateParser::parseFormatted("20011002", "%Y%m%d"),
    @time.Date::new(2001, 10, 2),
  )
}

///|
test "dates.cpp::nullDate" {
  let null_date : @time.Date = Default::default()
  assert_eq(null_date.serial_number(), 0)
  assert_eq(@time.hash_value(null_date), 0)
}

///|
test "dates.cpp::testConsistency" {
  let min_serial = @time.Date::min_date().serial_number() + 1
  let max_serial = @time.Date::max_date().serial_number()
  let mut previous = @time.Date::from_serial(min_serial - 1)
  for serial in min_serial..<=max_serial {
    let current = @time.Date::from_serial(serial)
    assert_eq(current.serial_number(), serial)
    assert_eq(current.days_since(previous), 1)
    let current_day_of_year = current.day_of_year()
    let previous_day_of_year = previous.day_of_year()
    assert_true(
      current_day_of_year == previous_day_of_year + 1 ||
      (
        current_day_of_year == 1 &&
        (
          (previous_day_of_year == 365 && !@time.Date::is_leap(previous.year())) ||
          (previous_day_of_year == 366 && @time.Date::is_leap(previous.year()))
        )
      ),
    )
    let (current_year, current_month, current_day) = current.year_month_day()
    let (previous_year, previous_month, previous_day) = previous.year_month_day()
    assert_true(
      (
        current_day == previous_day + 1 &&
        current_month == previous_month &&
        current_year == previous_year
      ) ||
      (
        current_day == 1 &&
        current_month == previous_month + 1 &&
        current_year == previous_year
      ) ||
      (
        current_day == 1 &&
        current_month == 1 &&
        current_year == previous_year + 1
      ),
    )
    assert_eq(current.weekday().to_int(), previous.weekday().to_int() % 7 + 1)
    assert_eq(
      @time.Date::new(current_year, current_month, current_day),
      current,
    )
    assert_true(current_month >= 1 && current_month <= 12)
    assert_true(current_day >= 1)
    assert_true(current_day <= current.end_of_month().day())
    previous = current
  }
}

///|
test "dates.cpp::todaysDate" {
  let before = today_test_utc_date(@env.now().reinterpret_as_int64())
  let today = @time.Date::todays_date()
  let after = today_test_utc_date(@env.now().reinterpret_as_int64())
  assert_true(today != Default::default())
  assert_true(today == before || today == after)
}

///|
fn today_test_utc_date(millis : Int64) -> @time.Date raise @base.QlError {
  let serial = 25569L + millis / 86400000L
  @time.Date::from_serial(serial.to_int())
}
