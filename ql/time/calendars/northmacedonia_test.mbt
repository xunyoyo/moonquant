///|
test "NorthMacedonia: Orthodox Easter and both Eid holidays" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.NorthMacedonia::new(
        market=@calendars.NorthMacedoniaMarket::MSE,
      ),
    ),
  )
  assert_eq(calendar.name(), "Macedonian Stock Exchange")
  for
    (year, month, day, expected) in [
      (2024, 4, 1, true),
      (2024, 5, 6, false),
      (2026, 3, 19, true),
      (2026, 3, 20, false),
      (2026, 5, 27, false),
      (2026, 5, 28, true),
    ] {
    let date = @time.Date::new(year, month, day)
    assert_eq(calendar.is_business_day(date), expected)
  }
}
