///|
test "Indonesia markets share the IDX calendar" {
  let markets = [
    @calendars.IndonesiaMarket::BEJ,
    @calendars.IndonesiaMarket::JSX,
    @calendars.IndonesiaMarket::IDX,
  ]
  for market in markets {
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.Indonesia::new(market~)),
    )
    assert_eq(calendar.name(), "Jakarta stock exchange")
    assert_true(calendar.is_holiday(@time.Date::new(2024, 8, 17)))
    assert_true(calendar.is_business_day(@time.Date::new(2024, 8, 19)))
  }
}

///|
test "Indonesia recurring holidays and introduction dates" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Indonesia::new()),
  )
  for
    (year, month, day, expected) in [
      (2024, 1, 1, false),
      (2024, 3, 29, false),
      (2024, 5, 9, false),
      (2013, 5, 1, true),
      (2014, 5, 1, false),
      (2016, 6, 1, true),
      (2017, 6, 1, false),
      (2024, 12, 25, false),
    ] {
    assert_eq(
      calendar.is_business_day(@time.Date::new(year, month, day)),
      expected,
    )
  }
}

///|
test "Indonesia dated holidays include ranges and year boundaries" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Indonesia::new()),
  )
  for
    (year, month, day, expected) in [
      (2005, 2, 9, false),
      (2005, 2, 11, true),
      (2009, 9, 17, true),
      (2009, 9, 18, false),
      (2009, 9, 23, false),
      (2009, 9, 24, true),
      (2011, 8, 26, true),
      (2011, 8, 29, false),
      (2011, 9, 2, false),
      (2011, 9, 5, true),
      (2026, 3, 23, false),
      (2026, 3, 25, true),
    ] {
    assert_eq(
      calendar.is_business_day(@time.Date::new(year, month, day)),
      expected,
    )
  }
}
