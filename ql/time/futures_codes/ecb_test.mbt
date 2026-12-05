// Ported from QuantLib v1.44 test-suite/dates.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "dates.cpp::ecbIsECBcode" {
  assert_true(ECB::is_ecb_code("JAN00"))
  assert_true(ECB::is_ecb_code("FEB78"))
  assert_true(ECB::is_ecb_code("mar58"))
  assert_true(ECB::is_ecb_code("aPr99"))
  assert_false(ECB::is_ecb_code(""))
  assert_false(ECB::is_ecb_code("JUNE99"))
  assert_false(ECB::is_ecb_code("JUN1999"))
  assert_false(ECB::is_ecb_code("JUNE"))
  assert_false(ECB::is_ecb_code("JUNE1999"))
  assert_false(ECB::is_ecb_code("1999"))
}

///|
test "dates.cpp::ecbGetDateFromCode" {
  let reference = @time.Date::new(2000, 1, 1)
  assert_eq(
    ECB::date("JAN05", reference_date=reference),
    @time.Date::new(2005, 1, 19),
  )
  assert_eq(
    ECB::date("FEB06", reference_date=reference),
    @time.Date::new(2006, 2, 8),
  )
  assert_eq(
    ECB::date("MAR07", reference_date=reference),
    @time.Date::new(2007, 3, 14),
  )
  assert_eq(
    ECB::date("APR08", reference_date=reference),
    @time.Date::new(2008, 4, 16),
  )
  assert_eq(
    ECB::date("JUN09", reference_date=reference),
    @time.Date::new(2009, 6, 10),
  )
  assert_eq(
    ECB::date("JUL10", reference_date=reference),
    @time.Date::new(2010, 7, 14),
  )
  assert_eq(
    ECB::date("AUG11", reference_date=reference),
    @time.Date::new(2011, 8, 10),
  )
  assert_eq(
    ECB::date("SEP12", reference_date=reference),
    @time.Date::new(2012, 9, 12),
  )
  assert_eq(
    ECB::date("OCT13", reference_date=reference),
    @time.Date::new(2013, 10, 9),
  )
  assert_eq(
    ECB::date("NOV14", reference_date=reference),
    @time.Date::new(2014, 11, 12),
  )
  assert_eq(
    ECB::date("DEC15", reference_date=reference),
    @time.Date::new(2015, 12, 9),
  )
}

///|
test "dates.cpp::ecbGetCodeFromDate" {
  assert_eq(ECB::code(@time.Date::new(2006, 1, 18)), "JAN06")
  assert_eq(ECB::code(@time.Date::new(2010, 3, 10)), "MAR10")
  assert_eq(ECB::code(@time.Date::new(2017, 11, 1)), "NOV17")
}

///|
test "dates.cpp::ecbNextCode" {
  assert_eq(ECB::next_code_from_code("JAN06"), "FEB06")
  assert_eq(ECB::next_code_from_code("FeB10"), "MAR10")
  assert_eq(ECB::next_code_from_code("OCT17"), "NOV17")
  assert_eq(ECB::next_code_from_code("dEC17"), "JAN18")
  assert_eq(ECB::next_code_from_code("dec99"), "JAN00")
}

///|
test "dates.cpp::ecbDates" {
  let dates = ECB::known_dates()
  assert_true(dates.length() > 0)
  assert_eq(
    ECB::next_dates(date=@time.Date::min_date()).length(),
    dates.length(),
  )
  let mut previous = @time.Date::min_date()
  for current in dates {
    assert_true(ECB::is_ecb_date(current))
    assert_false(ECB::is_ecb_date(current.sub_days(1)))
    assert_eq(ECB::next_date(date=current.sub_days(1)), current)
    assert_eq(ECB::next_date(date=previous), current)
    previous = current
  }
  let first = @time.Date::from_serial(38371)
  ECB::remove_date(first)
  assert_false(ECB::is_ecb_date(first))
  ECB::add_date(first)
  assert_true(ECB::is_ecb_date(first))
}
