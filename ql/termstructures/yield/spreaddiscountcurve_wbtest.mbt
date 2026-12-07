///|
test "spread discounts relink with the underlying day count and extrapolate at the last forward" {
  let today = @time.Date::new(2025, 1, 1)
  let year = today.add_days(365)
  let base = relink_curve_handle()
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  base.link_to(Some(FlatForward::with_rate(today, 0.04, counter)))
  let discounts = [1.0, 0.95]
  let spread = SpreadDiscountCurve::new(base, [today, year], discounts)
  discounts[1] = 0.7
  let snapshot = spread.data()
  snapshot[1] = 0.8
  assert_true(spread.max_date_checked() == year)
  assert_eq(spread.times()[1], 1.0)
  assert_eq(spread.nodes()[1].1, 0.95)
  let curve : &YieldTermStructure = spread
  assert_true(
    (curve.discount_time(0.5) - @math.exp(-0.02) * 0.95.sqrt()).abs() < 1.0e-12,
  )
  assert_true(
    (curve.discount_time(2.0, extrapolate=true) - @math.exp(-0.08) * 0.95 * 0.95).abs() <
    1.0e-12,
  )
  let next_counter = @daycounters.Actual360::new().to_day_counter()
  base.link_to(Some(FlatForward::with_rate(today, 0.04, next_counter)))
  assert_eq(spread.times()[1], 365.0 / 360.0)
  base.link_to(Some(FlatForward::with_rate(today.add_days(1), 0.04, counter)))
  assert_true(
    (Ok(spread.times()) catch { error => Err(error) })
    is Err(
      Requirement("the first date should be the same as in the original curve"),
    ),
  )
  base.link_to(Some(FlatForward::with_rate(today, 0.04, counter)))
  assert_eq(spread.times()[1], 1.0)
}
