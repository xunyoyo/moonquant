///|
test "weekday numbering, aliases, and stream labels" {
  let cases : Array[(@time.Weekday, @time.Weekday, String, String, String)] = [
    (Sunday, @time.sun, "Sunday", "Sun", "Su"),
    (Monday, @time.mon, "Monday", "Mon", "Mo"),
    (Tuesday, @time.tue, "Tuesday", "Tue", "Tu"),
    (Wednesday, @time.wed, "Wednesday", "Wed", "We"),
    (Thursday, @time.thu, "Thursday", "Thu", "Th"),
    (Friday, @time.fri, "Friday", "Fri", "Fr"),
    (Saturday, @time.sat, "Saturday", "Sat", "Sa"),
  ]
  for index, (day, abbreviated_day, full, short, shortest) in cases {
    assert_eq(abbreviated_day, day)
    assert_eq(day.to_int(), index + 1)
    assert_eq(@time.Weekday::from_int(index + 1), day)
    assert_eq(Show::to_string(day), full)
    assert_eq(Show::to_string(@time.long_weekday(day)), full)
    assert_eq(Show::to_string(@time.short_weekday(day)), short)
    assert_eq(Show::to_string(@time.shortest_weekday(day)), shortest)
  }
  for code in [0, 8] {
    let unknown = Ok(@time.Weekday::from_int(code)) catch {
      error => Err(error)
    }
    assert_true(unknown is Err(@base.QlError::Failure("unknown weekday")))
  }
}

///|
test "weekday holders use their current weekday" {
  let long : @time.LongWeekdayHolder = { d: Sunday, }
  let short : @time.ShortWeekdayHolder = { d: Sunday, }
  let shortest : @time.ShortestWeekdayHolder = { d: Sunday, }
  long.d = Saturday
  short.d = Saturday
  shortest.d = Saturday
  assert_eq(Show::to_string(long), "Saturday")
  assert_eq(Show::to_string(short), "Sat")
  assert_eq(Show::to_string(shortest), "Sa")
}
