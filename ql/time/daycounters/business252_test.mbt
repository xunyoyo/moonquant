// Ported from QuantLib v1.44 test-suite/daycounters.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2006 Piter Dias
// Copyright (C) 2012 Simon Shakeshaft
// Copyright (c) 2015 Klaus Spanderen

///|
test "Business252 propagates the empty calendar error through DayCounter" {
  let business = @daycounters.Business252::new(calendar=@time.Calendar::new())
  let counter = business.to_day_counter()
  let valid = @daycounters.Business252::new().to_day_counter()
  assert_false(counter.empty())
  assert_eq(valid.name(), "Business/252(Brazil)")
  let name = Ok(counter.name()) catch { error => Err(error) }
  let equal = Ok(valid.equal(counter)) catch { error => Err(error) }
  let not_equal = Ok(counter.not_equal(valid)) catch { error => Err(error) }
  assert_true(
    name is Err(@base.QlError::Failure("no calendar implementation provided")),
  )
  assert_true(
    equal is Err(@base.QlError::Failure("no calendar implementation provided")),
  )
  assert_true(
    not_equal
    is Err(@base.QlError::Failure("no calendar implementation provided")),
  )
}

///|
test "daycounters.cpp::testBusiness252" {
  let expected = [
    0.0039682539683, 1.2738095238095, 0.6031746031746, 0.9960317460317, 1.0, 0.0396825396825,
    0.1904761904762, 0.1666666666667, -0.1507936507937, 0.1507936507937, 0.2023809523810,
    0.912698412698, 2.214285714286, 6.84126984127,
  ]
  let implementation : &@time.CalendarImpl = @calendars.Brazil::new()
  let brazil = @time.Calendar::new(implementation=Some(implementation))
  check_consecutive_year_fractions(
    @daycounters.Business252::new(calendar=brazil).to_day_counter(),
    expected,
  )
  check_consecutive_year_fractions(
    @daycounters.Business252::new().to_day_counter(),
    expected,
  )
}
