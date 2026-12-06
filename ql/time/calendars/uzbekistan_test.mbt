///|
test "Uzbekistan: Navruz and both Eid holidays" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Uzbekistan::new(market=@calendars.UzbekistanMarket::UZSE),
    ),
  )
  assert_eq(calendar.name(), "Uzbekistan Stock Exchange")
  for
    (year, month, day, expected) in [
      (2025, 3, 21, false),
      (2025, 3, 24, true),
      (2026, 3, 19, true),
      (2026, 3, 20, false),
      (2026, 5, 27, false),
      (2026, 5, 28, true),
    ] {
    let date = @time.Date::new(year, month, day)
    assert_eq(calendar.is_business_day(date), expected)
  }
}
