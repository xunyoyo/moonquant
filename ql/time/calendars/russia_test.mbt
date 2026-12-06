// Ported from QuantLib v1.44 ql/time/calendars/russia.cpp.

///|
test "MOEX calendar requires data from 2012 onward" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Russia::new(market=MOEX)),
  )
  let date = @time.Date::new(2011, 12, 30)
  let result = Ok(calendar.is_business_day(date)) catch { error => Err(error) }
  assert_true(
    result
    is Err(
      @base.QlError::Failure("MOEX calendar for the year 2011 does not exist."),
    ),
  )
  assert_true(calendar.is_business_day(@time.Date::new(2012, 3, 11)))
  assert_true(calendar.is_holiday(@time.Date::new(2012, 3, 9)))
  assert_true(calendar.is_business_day(@time.Date::new(2026, 12, 7)))
}

///|
test "Joint calendars propagate missing MOEX data" {
  let moex = @time.Calendar::new(
    implementation=Some(@calendars.Russia::new(market=MOEX)),
  )
  let weekends = @time.Calendar::new(
    implementation=Some(@calendars.WeekendsOnly::new()),
  )
  let date = @time.Date::new(2011, 12, 30)
  for rule in [@calendars.JointCalendarRule::JoinHolidays, JoinBusinessDays] {
    let joint = @time.Calendar::new(
      implementation=Some(
        @calendars.JointCalendar::from_two(moex, weekends, rule~),
      ),
    )
    let result = Ok(joint.is_business_day(date)) catch { error => Err(error) }
    assert_true(
      result
      is Err(
        @base.QlError::Failure(
          "MOEX calendar for the year 2011 does not exist.",
        ),
      ),
    )
  }
}
