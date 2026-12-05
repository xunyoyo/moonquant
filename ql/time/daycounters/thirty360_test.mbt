///|
fn day_counter_accepting_function(
  counter : @time.DayCounter,
  first : @time.Date,
  second : @time.Date,
) -> Int32 raise @base.QlError {
  counter.day_count(first, second)
}

///|
test "Thirty360 ISDA can be passed as a DayCounter" {
  let termination_date = @time.Date::new(2024, 2, 29)
  let counter = @daycounters.Thirty360::new(
    @daycounters.Thirty360Convention::ISDA,
    termination_date~,
  ).to_day_counter()
  let first = @time.Date::new(2024, 1, 31)
  let second = @time.Date::new(2024, 2, 29)
  assert_eq(day_counter_accepting_function(counter, first, second), 29)
}
