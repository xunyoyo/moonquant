///|
test "Slovakia: 2004 and 2005 year-end exchange closures" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Slovakia::new(market=@calendars.SlovakiaMarket::BSSE),
    ),
  )
  assert_eq(calendar.name(), "Bratislava stock exchange")
  for
    (year, month, day, expected) in [
      (2004, 12, 23, true),
      (2004, 12, 31, false),
      (2005, 12, 30, false),
      (2024, 12, 31, true),
    ] {
    let date = @time.Date::new(year, month, day)
    assert_eq(calendar.is_business_day(date), expected)
  }
}
