///|
test "Croatia: Good Friday cutoff and Corpus Christi" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Croatia::new(market=@calendars.CroatiaMarket::ZSE),
    ),
  )
  assert_eq(calendar.name(), "Zagreb stock exchange")
  for
    (year, month, day, expected) in [
      (2015, 4, 3, true),
      (2016, 3, 25, false),
      (2025, 6, 19, false),
      (2025, 6, 20, true),
    ] {
    let date = @time.Date::new(year, month, day)
    assert_eq(calendar.is_business_day(date), expected)
  }
}

///|
test "Croatia instances share holiday overrides" {
  let first = @time.Calendar::new(
    implementation=Some(@calendars.Croatia::new()),
  )
  let second = @time.Calendar::new(
    implementation=Some(
      @calendars.Croatia::new(market=@calendars.CroatiaMarket::ZSE),
    ),
  )
  let date = @time.Date::new(2025, 1, 8)
  first.add_holiday(date)
  let shared = second.is_holiday(date)
  first.remove_holiday(date)
  assert_true(shared)
  assert_true(second.is_business_day(date))
}
