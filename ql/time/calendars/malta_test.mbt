///|
test "Malta: Friday and Saturday weekends and exchange holidays" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Malta::new(market=@calendars.MaltaMarket::MSE),
    ),
  )
  assert_eq(calendar.name(), "Malta Stock Exchange")
  for
    (year, month, day, expected) in [
      (2025, 1, 10, false),
      (2025, 1, 11, false),
      (2025, 1, 12, true),
      (2025, 4, 21, false),
      (2024, 12, 26, false),
    ] {
    let date = @time.Date::new(year, month, day)
    assert_eq(calendar.is_business_day(date), expected)
  }
}
