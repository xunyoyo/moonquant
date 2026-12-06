///|
test "Slovenia: Easter and year-end trading calendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Slovenia::new(market=@calendars.SloveniaMarket::LSE),
    ),
  )
  assert_eq(calendar.name(), "Ljubljana stock exchange")
  for
    (year, month, day, expected) in [
      (2025, 4, 18, false),
      (2025, 4, 21, false),
      (2025, 6, 25, false),
      (2025, 6, 26, true),
      (2025, 12, 31, false),
    ] {
    let date = @time.Date::new(year, month, day)
    assert_eq(calendar.is_business_day(date), expected)
  }
}
