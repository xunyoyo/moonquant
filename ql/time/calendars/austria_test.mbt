///|
test "Austria market constructor and holiday rules" {
  let settlement = @time.Calendar::new(
    implementation=Some(@calendars.Austria::new()),
  )
  let exchange = @time.Calendar::new(
    implementation=Some(
      @calendars.Austria::new(market=@calendars.AustriaMarket::Exchange),
    ),
  )
  assert_eq(settlement.name(), "Austrian settlement")
  assert_eq(exchange.name(), "Vienna stock exchange")
  let epiphany = @time.Date::new(2025, 1, 6)
  assert_true(settlement.is_holiday(epiphany))
  assert_true(exchange.is_business_day(epiphany))
  let good_friday = @time.Date::new(2025, 4, 18)
  assert_true(settlement.is_business_day(good_friday))
  assert_true(exchange.is_holiday(good_friday))
}
