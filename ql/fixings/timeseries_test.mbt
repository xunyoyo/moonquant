///|
test "time series keeps dates ordered in both iterator directions" {
  let later = @time.Date::new(2024, 1, 3)
  let earlier = @time.Date::new(2024, 1, 1)
  let middle = @time.Date::new(2024, 1, 2)
  let series = @fixings.TimeSeries::from_dates([later, earlier, middle], [
    30.0, 10.0, 20.0,
  ])

  let ascending = series.iter().collect()
  let descending = series.rev_iter().collect()
  assert_eq(ascending, [(earlier, 10.0), (middle, 20.0), (later, 30.0)])
  assert_eq(descending, [(later, 30.0), (middle, 20.0), (earlier, 10.0)])
  assert_eq(series.dates(), [earlier, middle, later])

  let found = series.find(middle)
  assert_eq(found.next(), Some((middle, 20.0)))
  series.set(later, 35.0)
  assert_eq(found.next(), Some((later, 35.0)))
}

///|
test "time series lookup returns the null sentinel for missing dates" {
  let present = @time.Date::new(2024, 1, 2)
  let missing = @time.Date::new(2024, 1, 3)
  let series = @fixings.TimeSeries::from_dates([present], [12.5])

  assert_eq(series.get(present), 12.5)
  assert_true(@base.is_null(series.get(missing)))
  let not_found = series.find(missing)
  assert_eq(not_found.next(), None)
  assert_eq(series.size(), 1)
}
