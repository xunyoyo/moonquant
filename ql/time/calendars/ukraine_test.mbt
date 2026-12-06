///|
test "Ukraine: Monday observance, Orthodox holidays and Defender Day cutoff" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Ukraine::new(market=@calendars.UkraineMarket::USE),
    ),
  )
  assert_eq(calendar.name(), "Ukrainian stock exchange")
  for
    (year, month, day, expected) in [
      (2023, 1, 9, false),
      (2023, 1, 10, true),
      (2020, 3, 9, false),
      (2024, 4, 1, true),
      (2024, 5, 6, false),
      (2024, 6, 24, false),
      (2014, 10, 14, true),
      (2015, 10, 14, false),
    ] {
    let date = @time.Date::new(year, month, day)
    assert_eq(calendar.is_business_day(date), expected)
  }
}
