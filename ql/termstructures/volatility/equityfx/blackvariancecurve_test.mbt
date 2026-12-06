///|
test "BlackVarianceCurve interpolates variance and flat-vol extrapolates" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @equityfx.BlackVarianceCurve::new(
    reference_date,
    [reference_date.add_days(365)],
    [0.2],
    day_counter,
  )
  let variance_curve : &@equityfx.BlackVolTermStructure = curve
  let volatility_curve : &@volatility.VolatilityTermStructure = curve

  assert_eq(curve.max_date(), reference_date.add_days(365))
  assert_true(@math.close(variance_curve.black_variance_time(1.0, 100.0), 0.04))
  assert_true(
    @math.close(
      variance_curve.black_variance_time(2.0, 100.0, extrapolate=true),
      0.08,
    ),
  )
  assert_eq(
    @volatility.VolatilityTermStructure::min_strike(volatility_curve),
    @base.QL_MIN_REAL,
  )
  assert_eq(
    @volatility.VolatilityTermStructure::max_strike(volatility_curve),
    @base.QL_MAX_REAL,
  )
}

///|
test "BlackVarianceCurve updates a replacement interpolation before querying" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @equityfx.BlackVarianceCurve::new(
    reference_date,
    [reference_date.add_days(365)],
    [0.2],
    day_counter,
  )
  let variance_curve : &@equityfx.BlackVolTermStructure = curve
  curve.set_interpolation(
    @interpolations.InterpolationFactory::with_update_flag(fn(x, y, update) {
      @interpolations.LinearInterpolation::new(x, y, update~)
    }),
  )

  assert_true(@math.close(variance_curve.black_variance_time(0.5, 100.0), 0.02))
}
