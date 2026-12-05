///|
test "default schedules have an empty calendar" {
  let explicit = @schedules.Schedule::empty_schedule()
  let implicit : @schedules.Schedule = Default::default()
  let supplied = @schedules.Schedule::from_dates([])
  assert_true(explicit.empty())
  assert_true(explicit.calendar().empty())
  assert_true(implicit.empty())
  assert_true(implicit.calendar().empty())
  assert_true(supplied.empty())
  assert_false(supplied.calendar().empty())
  assert_eq(supplied.calendar().name(), "Null")
  assert_eq(supplied.business_day_convention(), @time.Unadjusted)
}

///|
test "forward month-end schedule and truncation preserve dates and flags" {
  let jan31 = @time.Date::new(2024, 1, 31)
  let feb29 = @time.Date::new(2024, 2, 29)
  let mar15 = @time.Date::new(2024, 3, 15)
  let mar31 = @time.Date::new(2024, 3, 31)
  let apr15 = @time.Date::new(2024, 4, 15)
  let schedule = @schedules.MakeSchedule::new()
    .from(jan31)
    .to(apr15)
    .with_frequency(Monthly)
    .forwards()
    .end_of_month()
    .build()
  assert_eq(schedule.dates(), [jan31, feb29, mar31, apr15])
  assert_eq(schedule.regularity(), [true, true, false])
  assert_eq(schedule[1], feb29)
  assert_true(schedule.is_regular(1))
  assert_eq(schedule.lower_bound(ref_date=mar15), 2)
  assert_eq(schedule.previous_date(mar31), feb29)
  assert_eq(schedule.next_date(mar31), mar31)
  assert_eq(schedule.after(mar15).dates(), [mar15, mar31, apr15])
  assert_eq(schedule.after(mar15).regularity(), [false, false])
  assert_eq(schedule.until(mar15).dates(), [jan31, feb29, mar15])
  assert_eq(schedule.until(mar15).regularity(), [true, false])
  assert_eq(schedule.after(feb29).regularity(), [true, false])
  assert_eq(schedule.until(mar31).regularity(), [true, true])
  assert_eq(schedule.dates(), [jan31, feb29, mar31, apr15])
}

///|
test "date-list schedule owns its inputs and returns copies" {
  let first = @time.Date::new(2024, 1, 31)
  let last = @time.Date::new(2024, 2, 29)
  let dates = [first, last]
  let flags = [true]
  let tenor = @time.Period::new(1, Months)
  let schedule = @schedules.Schedule::from_dates(
    dates,
    tenor~,
    is_regular=flags,
  )
  dates[0] = last
  flags[0] = false
  tenor.mul_assign(2)
  let dates_out = schedule.dates()
  dates_out[1] = first
  let flags_out = schedule.regularity()
  flags_out[0] = false
  let tenor_out = schedule.tenor()
  tenor_out.mul_assign(2)
  assert_eq(schedule.dates(), [first, last])
  assert_eq(schedule.regularity(), [true])
  assert_eq(schedule.tenor().length(), 1)
}

///|
test "quarterly twentieth uses the previous IMM month" {
  let may = @time.Date::new(2024, 5, 21)
  assert_eq(
    @schedules.previous_twentieth(may, Twentieth),
    @time.Date::new(2024, 5, 20),
  )
  assert_eq(
    @schedules.previous_twentieth(may, TwentiethIMM),
    @time.Date::new(2024, 3, 20),
  )
}
