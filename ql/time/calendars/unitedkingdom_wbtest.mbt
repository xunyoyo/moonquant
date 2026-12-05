///|
test "United Kingdom instances share overrides within a market" {
  let first_impl : &@time.CalendarImpl = UnitedKingdom::new()
  let second_impl : &@time.CalendarImpl = UnitedKingdom::new()
  let first = @time.Calendar::new(implementation=Some(first_impl))
  let second = @time.Calendar::new(implementation=Some(second_impl))
  let holiday = @time.Date::new(2024, 1, 2)
  first.reset_added_and_removed_holidays()
  first.add_holiday(holiday)
  assert_true(second.is_holiday(holiday))
  first.reset_added_and_removed_holidays()
}
