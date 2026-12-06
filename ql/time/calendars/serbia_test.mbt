///|
test "Serbia: observed Statehood Day and Western Easter" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Serbia::new(market=@calendars.SerbiaMarket::BSE),
    ),
  )
  assert_eq(calendar.name(), "Belgrade stock exchange")
  for
    (year, month, day, expected) in [
      (2025, 2, 17, false),
      (2026, 2, 17, true),
      (2015, 4, 3, true),
      (2016, 3, 25, false),
      (2024, 4, 1, false),
      (2024, 5, 6, true),
    ] {
    let date = @time.Date::new(year, month, day)
    assert_eq(calendar.is_business_day(date), expected)
  }
}
