///|
test "linear zero curve extrapolates the last instantaneous forward" {
  let reference = @time.Date::new(2025, 1, 2)
  let one_year = reference.add_days(365)
  let two_years = reference.add_days(730)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @yield.ZeroCurve::new(
    [reference, one_year, two_years],
    [0.01, 0.03, 0.05],
    day_counter,
  )
  assert_eq(@curvebase.TermStructure::max_date(curve), two_years)
  @testkit.assert_close_fraction(
    @yield.YieldTermStructure::discount_time(curve, 1.5),
    @math.exp(-0.04 * 1.5),
    1.0e-12,
  )
  @testkit.assert_close_fraction(
    @yield.YieldTermStructure::discount_time(curve, 3.0, extrapolate=true),
    @math.exp(-0.19),
    1.0e-12,
  )
}

///|
test "zero curve converts simple rates using one day at the reference date" {
  let reference = @time.Date::new(2025, 1, 2)
  let one_year = reference.add_days(365)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let rates = [0.04, 0.05]
  let curve = @yield.ZeroCurve::new(
    [reference, one_year],
    rates,
    day_counter,
    compounding=Simple,
  )
  assert_eq(rates, [0.04, 0.05])
  let stored = curve.zero_rates()
  @testkit.assert_close_fraction(
    stored[0],
    365.0 * @math.ln(1.0 + 0.04 / 365.0),
    1.0e-12,
  )
  @testkit.assert_close_fraction(stored[1], @math.ln(1.05), 1.0e-12)
}
