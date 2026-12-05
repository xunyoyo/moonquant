///|
priv struct WeekendsOnlyForCalendarTest {
  base : @time.CalendarImplBase
}

///|
impl @time.CalendarImpl for WeekendsOnlyForCalendarTest with fn base(self) {
  self.base
}

///|
impl @time.CalendarImpl for WeekendsOnlyForCalendarTest with fn name(_) {
  "WeekendsOnly"
}

///|
impl @time.CalendarImpl for WeekendsOnlyForCalendarTest with fn is_business_day(
  _,
  date,
) {
  date.weekday() != @time.Saturday && date.weekday() != @time.Sunday
}

///|
impl @time.CalendarImpl for WeekendsOnlyForCalendarTest with fn is_weekend(
  _,
  weekday,
) {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
test "calendar holiday accessors retain shared live sets" {
  let implementation : &@time.CalendarImpl = WeekendsOnlyForCalendarTest::{
    base: @time.CalendarImplBase::new(),
  }
  let calendar = @time.Calendar::new(implementation=Some(implementation))
  let added = calendar.added_holidays()
  let removed = calendar.removed_holidays()
  let monday = @time.Date::new(2027, 1, 4)
  let saturday = @time.Date::new(2027, 1, 2)

  calendar.add_holiday(monday)
  calendar.remove_holiday(saturday)
  assert_true(added.contains(monday))
  assert_true(removed.contains(saturday))

  calendar.reset_added_and_removed_holidays()
  assert_false(added.contains(monday))
  assert_false(removed.contains(saturday))
}

///|
test "calendar equality compares names and handles empty values" {
  let empty_left = @time.Calendar::new()
  let empty_right = @time.Calendar::new()
  assert_true(empty_left.equal(empty_right))
  assert_false(empty_left.not_equal(empty_right))

  let left_impl : &@time.CalendarImpl = WeekendsOnlyForCalendarTest::{
    base: @time.CalendarImplBase::new(),
  }
  let right_impl : &@time.CalendarImpl = WeekendsOnlyForCalendarTest::{
    base: @time.CalendarImplBase::new(),
  }
  let left = @time.Calendar::new(implementation=Some(left_impl))
  let right = @time.Calendar::new(implementation=Some(right_impl))
  left.add_holiday(@time.Date::new(2027, 1, 4))
  assert_true(left.equal(right))
  assert_false(left.not_equal(right))
  assert_false(empty_left.equal(left))
  assert_true(empty_left.not_equal(left))
}
