///|
test "backward-flat forward curve integrates its nodes and extrapolates the last forward" {
  let reference = @time.Date::new(2025, 1, 2)
  let one_year = reference.add_days(365)
  let two_years = reference.add_days(730)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let rates = [0.01, 0.02, 0.04]
  let curve = @yield.ForwardCurve::new(
    [reference, one_year, two_years],
    rates,
    day_counter,
  )
  assert_eq(@curvebase.TermStructure::max_date(curve), two_years)
  assert_eq(curve.times(), [0.0, 1.0, 2.0])
  assert_eq(curve.nodes(), [
    (reference, 0.01),
    (one_year, 0.02),
    (two_years, 0.04),
  ])
  rates[1] = 0.9
  curve.forwards()[2] = 0.9
  assert_eq(curve.data(), [0.01, 0.02, 0.04])
  assert_eq(@yield.YieldTermStructure::zero_yield_impl(curve, 0.0), 0.01)
  @testkit.assert_close_fraction(
    @yield.YieldTermStructure::discount_time(curve, 1.5),
    @math.exp(-0.04),
    1.0e-12,
  )
  @testkit.assert_close_fraction(
    @yield.YieldTermStructure::discount_time(curve, 3.0, extrapolate=true),
    @math.exp(-0.10),
    1.0e-12,
  )
}

///|
test "backward-flat forward curve accepts one node" {
  let reference = @time.Date::new(2025, 1, 2)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @yield.ForwardCurve::new([reference], [0.03], day_counter)
  let discount = @yield.YieldTermStructure::discount_time(
    curve,
    1.0,
    extrapolate=true,
  )
  @testkit.assert_close_fraction(discount, @math.exp(-0.03), 1.0e-12)
}
