///|
test "ultimate forward rates smooth after the cutoff and round in the selected convention" {
  let today = @time.Date::new(2025, 1, 1)
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let base = relink_curve_handle()
  base.link_to(Some(FlatForward::with_rate(today, 0.04, counter)))
  let quote = @quotes.SimpleQuote::new(Some(0.06))
  let last_liquid = @quotes.make_quote_handle(0.03)
  let ultimate = @quotes.quote_handle(quote)
  let smoothing_point = @time.Period::new(1, @time.Years)
  let curve : &YieldTermStructure = UltimateForwardTermStructure::new(
    base, last_liquid, ultimate, smoothing_point, 0.1,
  )
  assert_true(
    @curvebase.TermStructure::max_date(curve) == @time.Date::max_date(),
  )
  assert_true((curve.discount_time(1.0) - @math.exp(-0.04)).abs() < 1.0e-12)
  let beta = (1.0 - @math.exp(-0.1)) / 0.1
  let expected = @math.exp(-(0.04 + 0.06 - 0.03 * beta))
  assert_true((curve.discount_time(2.0) - expected).abs() < 1.0e-12)
  quote.set_value(0.05)
  let expected = @math.exp(-(0.04 + 0.05 - 0.02 * beta))
  assert_true((curve.discount_time(2.0) - expected).abs() < 1.0e-12)
  let rounded : &YieldTermStructure = UltimateForwardTermStructure::new(
    base,
    last_liquid,
    ultimate,
    smoothing_point,
    0.1,
    rounding_digits=2,
  )
  assert_true((rounded.discount_time(1.0) - 1.0 / 1.04).abs() < 1.0e-12)
}
