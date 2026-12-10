///|
test "date intervals render long dates and null endpoints" {
  let start = @time.Date::new(2026, 2, 10)
  let end = @time.Date::new(2026, 2, 11)
  let interval = @commodities.DateInterval::new(start_date=start, end_date=end)
  assert_eq(
    Show::to_string(interval),
    "February 10th, 2026 to February 11th, 2026",
  )
  assert_eq(
    Show::to_string(@commodities.DateInterval::empty()),
    "Null<DateInterval>()",
  )
  let null_start = @commodities.DateInterval::new(
    start_date=@base.null(),
    end_date=end,
  )
  assert_eq(Show::to_string(null_start), "Null<DateInterval>()")
}
