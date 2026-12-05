///|
test "joint calendar snapshots the input member array" {
  let target_impl : &@time.CalendarImpl = TARGET::new()
  let weekends_impl : &@time.CalendarImpl = WeekendsOnly::new()
  let target = @time.Calendar::new(implementation=Some(target_impl))
  let weekends = @time.Calendar::new(implementation=Some(weekends_impl))
  let members = [target, weekends]
  let joint_impl : &@time.CalendarImpl = JointCalendar::new(members)
  let joint = @time.Calendar::new(implementation=Some(joint_impl))
  members[0] = weekends
  assert_true(joint.is_holiday(@time.Date::new(2024, 1, 1)))
}
