// Ported from QuantLib v1.44 test-suite/dates.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "dates.cpp::asxDatesSpecific" {
  let january = @time.Date::new(2024, 1, 12)
  assert_true(ASX::is_asx_date(january, main_cycle=false))
  assert_false(ASX::is_asx_date(january, main_cycle=true))
  assert_eq(
    ASX::next_date_from_code(
      "F2",
      main_cycle=false,
      reference_date=@time.Date::new(2000, 1, 1),
    ),
    @time.Date::new(2002, 2, 8),
  )
  assert_eq(
    ASX::next_date_from_code(
      "K3",
      main_cycle=true,
      reference_date=@time.Date::new(2014, 1, 1),
    ),
    @time.Date::new(2023, 6, 9),
  )
  assert_eq(
    ASX::next_code(date=@time.Date::new(2024, 1, 1), main_cycle=false),
    "F4",
  )
  assert_eq(
    ASX::next_code(date=@time.Date::new(2024, 1, 15), main_cycle=false),
    "G4",
  )
  assert_eq(
    ASX::next_code(date=@time.Date::new(2024, 1, 15), main_cycle=true),
    "H4",
  )
  assert_eq(
    ASX::next_code_from_code(
      "F4",
      main_cycle=false,
      reference_date=@time.Date::new(2020, 1, 1),
    ),
    "G4",
  )
  assert_eq(
    ASX::next_code_from_code(
      "Z4",
      main_cycle=true,
      reference_date=@time.Date::new(2020, 1, 1),
    ),
    "H5",
  )
}

///|
test "dates.cpp::asxDates" {
  let mut counter = @time.Date::new(2000, 1, 1)
  let end = @time.Date::new(2040, 1, 1)
  while counter <= end {
    let asx = ASX::next_date(date=counter, main_cycle=false)
    assert_true(asx > counter)
    assert_true(ASX::is_asx_date(asx, main_cycle=false))
    assert_true(asx <= ASX::next_date(date=counter, main_cycle=true))
    assert_eq(ASX::date(ASX::code(asx), reference_date=counter), asx)
    let month_codes = [
      "F", "G", "H", "J", "K", "M", "N", "Q", "U", "V", "X", "Z",
    ]
    for year_digit in 0..<10 {
      for month_code in month_codes {
        assert_true(
          ASX::date(month_code + year_digit.to_string(), reference_date=counter) >=
          counter,
        )
      }
    }
    counter = counter.add_days(1)
  }
}
