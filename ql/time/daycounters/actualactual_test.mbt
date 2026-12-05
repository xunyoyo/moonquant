///|
test "ActualActual ISMA handles long first and short last coupons" {
  let dates = [
    @time.Date::new(2024, 1, 15),
    @time.Date::new(2024, 10, 15),
    @time.Date::new(2025, 1, 15),
  ]
  let irregular = [false, false]
  let null_calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
  let calendar = @time.Calendar::new(implementation=Some(null_calendar_impl))
  let schedule = @schedules.Schedule::from_dates(
    dates,
    calendar~,
    convention=@time.Unadjusted,
    tenor=@time.Period::new(6, @time.Months),
    end_of_month=false,
    is_regular=irregular,
  )
  let counter = @daycounters.ActualActual::new(
    @daycounters.ActualActualConvention::ISMA,
    schedule~,
  )
  let first = @time.Date::new(2024, 10, 15)
  let second = @time.Date::new(2025, 4, 15)
  assert_eq(counter.year_fraction(first, second), 182.0 / 365.0)
}
