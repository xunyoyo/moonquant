///|
test "Montenegro: two-day holidays and regular trading days" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Montenegro::new(market=@calendars.MontenegroMarket::MNSE),
    ),
  )
  assert_eq(calendar.name(), "Montenegro Stock Exchange")
  for
    (year, month, day, expected) in [
      (2025, 5, 21, false),
      (2025, 5, 22, false),
      (2025, 5, 23, true),
      (2025, 11, 13, false),
      (2025, 11, 14, false),
      (2025, 11, 17, true),
      (2024, 5, 6, true),
    ] {
    let date = @time.Date::new(year, month, day)
    assert_eq(calendar.is_business_day(date), expected)
  }
}
