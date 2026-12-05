///|
test "formatted dates follow Boost two digit year mapping" {
  assert_eq(
    @utilities.DateParser::parseFormatted("31/01/99", "%d/%m/%y"),
    @time.Date::new(2099, 1, 31),
  )
}

///|
test "formatted dates leave trailing input unread" {
  assert_eq(
    @utilities.DateParser::parseFormatted("2024-01-31 12:30:00", "%Y-%m-%d"),
    @time.Date::new(2024, 1, 31),
  )
}

///|
test "formatted dates default an omitted day to the first" {
  assert_eq(
    @utilities.DateParser::parseFormatted("2024-02", "%Y-%m"),
    @time.Date::new(2024, 2, 1),
  )
}
