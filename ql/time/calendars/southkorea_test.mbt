///|
test "South Korea markets keep holiday overrides separate" {
  let settlement = @time.Calendar::new(
    implementation=Some(
      @calendars.SouthKorea::new(market=@calendars.SouthKoreaMarket::Settlement),
    ),
  )
  let krx = @time.Calendar::new(
    implementation=Some(
      @calendars.SouthKorea::new(market=@calendars.SouthKoreaMarket::KRX),
    ),
  )
  let date = @time.Date::new(2026, 1, 6)
  assert_true(settlement.is_business_day(date))
  assert_true(krx.is_business_day(date))
  settlement.add_holiday(date)
  assert_false(settlement.is_business_day(date))
  assert_true(krx.is_business_day(date))
  settlement.reset_added_and_removed_holidays()
}
