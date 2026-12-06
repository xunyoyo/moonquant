///|
test "BlackVarianceSurface interpolates input variance and scales after the last date" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let strikes = [50.0, 100.0]
  let matrix = @linear_algebra.Matrix::new(2, 1)
  matrix.set((0, 0), 0.2)
  matrix.set((1, 0), 0.3)
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let surface = @equityfx.BlackVarianceSurface::new(
    reference_date,
    calendar,
    [reference_date.add_days(365)],
    strikes,
    matrix,
    day_counter,
  )
  let variance_surface : &@equityfx.BlackVolTermStructure = surface
  strikes[0] = 90.0

  assert_eq(surface.min_strike(), 50.0)
  assert_eq(surface.max_strike(), 100.0)
  assert_true(
    @math.close(variance_surface.black_variance_time(1.0, 85.0), 0.075),
  )
  assert_true(
    @math.close(variance_surface.black_variance_time(1.0, 50.0), 0.04),
  )
  assert_true(
    @math.close(
      variance_surface.black_variance_time(2.0, 50.0, extrapolate=true),
      0.08,
    ),
  )
}
