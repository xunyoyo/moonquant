///|
test "Iceland: first day of summer and Commerce Day" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Iceland::new(market=@calendars.IcelandMarket::ICEX),
    ),
  )
  assert_eq(calendar.name(), "Iceland stock exchange")
  for
    (year, month, day, expected) in [
      (2024, 4, 18, true),
      (2024, 4, 25, false),
      (2023, 8, 7, false),
      (2023, 8, 14, true),
    ] {
    let date = @time.Date::new(year, month, day)
    assert_eq(calendar.is_business_day(date), expected)
  }
}
