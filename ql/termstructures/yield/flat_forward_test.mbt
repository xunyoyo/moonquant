///|
test "continuous discounts can use negative rates" {
  let today = @time.Date::new(2026, 1, 1)
  let one_year = today.add_days(365)
  let quote = @quotes.SimpleQuote::new(Some(-0.04))
  let curve = @yield.FlatForward::new(today, @quotes.quote_handle(quote))
  assert_eq(curve.discount(today), 1.0)
  @testkit.assert_golden(
    curve.discount(one_year),
    1.0408107741923882,
    atol=0.0,
    rtol=1.0e-12,
  )
  assert_true(
    (Some(curve.discount(today.sub_days(1))) catch { _ => None }) is None,
  )
  assert_eq(curve.calculation_count(), 1UL)
}
