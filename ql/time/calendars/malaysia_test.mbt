///|
test "Malaysia fixed federal holidays and Malaysia Day cutoff" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Malaysia::new(market=@calendars.MalaysiaMarket::KLSE),
    ),
  )
  assert_eq(calendar.name(), "Kuala Lumpur stock exchange")
  for
    (year, month, day, expected) in [
      (2024, 1, 1, false),
      (2024, 2, 1, false),
      (2024, 5, 1, false),
      (2023, 8, 31, false),
      (2009, 9, 16, true),
      (2010, 9, 16, false),
      (2024, 12, 25, false),
    ] {
    assert_eq(
      calendar.is_business_day(@time.Date::new(year, month, day)),
      expected,
    )
  }
}

///|
test "Malaysia tabulated festival and substitute holidays" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Malaysia::new()),
  )
  for
    (year, month, day, expected) in [
      (2015, 2, 2, false),
      (2024, 1, 25, false),
      (2024, 2, 12, false),
      (2024, 5, 22, false),
      (2024, 10, 31, false),
      (2024, 3, 29, true),
    ] {
    assert_eq(
      calendar.is_business_day(@time.Date::new(year, month, day)),
      expected,
    )
  }
}

///|
test "Malaysia weekend and holidays outside the tabulated range" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Malaysia::new()),
  )
  for
    (year, month, day, expected) in [
      (2024, 4, 6, false),
      (2024, 4, 7, false),
      (2024, 4, 8, true),
      (2028, 1, 26, true),
      (2030, 9, 16, false),
    ] {
    assert_eq(
      calendar.is_business_day(@time.Date::new(year, month, day)),
      expected,
    )
  }
}
