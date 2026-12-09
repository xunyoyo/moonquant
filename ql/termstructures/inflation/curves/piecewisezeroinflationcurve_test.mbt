///|
test "piecewise zero inflation curve lazily obtains its base date and calibrates" {
  let reference = @time.Date::new(2021, 2, 1)
  let base_date = @time.Date::new(2021, 1, 1)
  let pillar = @time.Date::new(2022, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let quote = @quotes.SimpleQuote::new(Some(0.03))
  let helper = inflation_node_helper(pillar, quote, (structure, time) => {
    guard @inflation.as_zero_inflation_term_structure(structure) is Some(curve) else {
      @base.ql_fail("missing zero inflation curve")
    }
    @inflation.ZeroInflationTermStructure::zero_rate_time(curve, time)
  })
  let calls = Ref(0)
  let curve = @curves.PiecewiseZeroInflationCurve::with_base_date_function(
    reference,
    () => {
      calls.val += 1
      base_date
    },
    @time.Monthly,
    day_counter,
    [helper],
  )
  let fixed = @curves.PiecewiseZeroInflationCurve::new(
    reference,
    base_date,
    @time.Monthly,
    day_counter,
    [helper],
  )
  assert_eq(calls.val, 0)
  assert_eq(curve.rates().length(), 0)
  assert_eq(fixed.base_date(), base_date)
  assert_eq(fixed.rates().length(), 0)
  assert_eq(@inflation.InflationTermStructure::base_date(curve), base_date)
  assert_eq(calls.val, 1)
  assert_eq(curve.dates(), [base_date, pillar])
  assert_eq(curve.max_date(), pillar)
  @testkit.assert_close_fraction(curve.nodes()[0].1, 0.03, 1.0e-11)
  @testkit.assert_close_fraction(curve.nodes()[1].1, 0.03, 1.0e-11)
  assert_eq(calls.val, 1)
  curve.update()
  assert_eq(curve.base_date(), base_date)
  assert_eq(calls.val, 2)
}
