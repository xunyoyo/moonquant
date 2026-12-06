// Ported from QuantLib v1.44 ql/time/calendars/saudiarabia.cpp.

///|
test "Tadawul Eid al-Adha windows 2009-2011" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.SaudiArabia::new()),
  )
  for
    (year, month, day) in [
      (2009, 11, 29),
      (2009, 12, 1),
      (2010, 11, 15),
      (2011, 11, 6),
    ] {
    assert_true(calendar.is_holiday(@time.Date::new(year, month, day)))
  }
  for (year, month, day) in [(2009, 11, 15), (2010, 11, 7), (2011, 11, 27)] {
    assert_true(calendar.is_business_day(@time.Date::new(year, month, day)))
  }
}
