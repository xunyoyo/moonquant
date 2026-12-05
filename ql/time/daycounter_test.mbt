///|
priv struct NamedDayCounterForTest {
  label : String
}

///|
impl @time.DayCounterImpl for NamedDayCounterForTest with fn name(self) raise @base.QlError {
  self.label
}

///|
impl @time.DayCounterImpl for NamedDayCounterForTest with fn year_fraction(
  _,
  _,
  _,
  _,
  _,
) {
  0.0
}

///|
priv struct CalendarDayCounterForTest {
  calendar : @time.Calendar
}

///|
impl @time.DayCounterImpl for CalendarDayCounterForTest with fn name(_) raise @base.QlError {
  "Business/252"
}

///|
impl @time.DayCounterImpl for CalendarDayCounterForTest with fn day_count(
  self,
  first,
  second,
) raise @base.QlError {
  self.calendar.business_days_between(first, second)
}

///|
impl @time.DayCounterImpl for CalendarDayCounterForTest with fn year_fraction(
  _,
  _,
  _,
  _,
  _,
) {
  0.0
}

///|
test "day counter equality compares names and handles empty values" {
  let empty_left = @time.DayCounter::new()
  let empty_right = @time.DayCounter::new()
  assert_true(empty_left.equal(empty_right))
  assert_false(empty_left.not_equal(empty_right))

  let left_impl : &@time.DayCounterImpl = NamedDayCounterForTest::{
    label: "Actual/360",
  }
  let right_impl : &@time.DayCounterImpl = NamedDayCounterForTest::{
    label: "Actual/360",
  }
  let left = @time.DayCounter::new(implementation=Some(left_impl))
  let right = @time.DayCounter::new(implementation=Some(right_impl))
  assert_true(left.equal(right))
  assert_false(left.not_equal(right))
  assert_false(empty_left.equal(left))
  assert_true(empty_left.not_equal(left))
}

///|
test "day count forwards calendar results and errors" {
  let calendar_impl : &@time.CalendarImpl = WeekendsOnlyForCalendarTest::{
    base: @time.CalendarImplBase::new(),
  }
  let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
  let day_counter_impl : &@time.DayCounterImpl = CalendarDayCounterForTest::{
    calendar,
  }
  let day_counter = @time.DayCounter::new(implementation=Some(day_counter_impl))
  let first = @time.Date::new(2027, 1, 4)
  let second = @time.Date::new(2027, 1, 5)
  assert_eq(day_counter.day_count(first, second), 1)

  let invalid_calendar_counter_impl : &@time.DayCounterImpl = CalendarDayCounterForTest::{
    calendar: @time.Calendar::new(),
  }
  let invalid_calendar_counter = @time.DayCounter::new(
    implementation=Some(invalid_calendar_counter_impl),
  )
  let result = Ok(invalid_calendar_counter.day_count(first, second)) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Failure(_)))
}
