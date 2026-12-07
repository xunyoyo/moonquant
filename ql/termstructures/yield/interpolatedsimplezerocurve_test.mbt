///|
test "simple zero curve interpolates rates and extrapolates the last forward" {
  let reference = @time.Date::new(2025, 1, 2)
  let last = reference.add_days(365)
  let dates = [reference, last]
  let rates = [0.02, 0.04]
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let simple = @yield.InterpolatedSimpleZeroCurve::new(dates, rates, counter)
  let curve : &@yield.YieldTermStructure = simple
  assert_eq(simple.times(), [0.0, 1.0])
  assert_eq(simple.zero_rates(), [0.02, 0.04])
  let exposed = simple.data()
  exposed[1] = 1.0
  rates[0] = 1.0
  dates[1] = reference
  assert_true(simple.nodes()[1].0 == last)
  assert_true(@curvebase.TermStructure::max_date(curve) == last)
  @testkit.assert_close_fraction(curve.discount_time(0.5), 1.0 / 1.015, 1.0e-14)
  @testkit.assert_close_fraction(
    curve.discount_time(2.0, extrapolate=true),
    1.0 / 1.1,
    1.0e-14,
  )
  assert_true(
    (Ok(curve.discount_time(2.0)) catch { error => Err(error) })
    is Err(@base.QlError::Requirement(_)),
  )
}
