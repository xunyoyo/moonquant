///|
test "Hazard spreads follow quotes and curve relinks" {
  let start = @time.Date::new(2026, 1, 1)
  let replacement_start = start.add_days(10)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let original = @credit_ts.FlatHazardRate::with_reference_date(
    start,
    Value(0.04),
    day_counter,
  )
  let replacement = @credit_ts.FlatHazardRate::with_reference_date(
    replacement_start,
    Value(0.06),
    day_counter,
  )
  let handle : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  handle.link_to(Some(original))
  let quote = @quotes.SimpleQuote::new(Some(0.2))
  let spread = @quotes.quote_handle(quote)
  let additive = @credit.SpreadedHazardRateCurve::new(handle, spread)
  let factor = @credit.FactorSpreadedHazardRateCurve::new(handle, spread)
  let curves : Array[&@credit_ts.DefaultProbabilityTermStructure] = [
    additive, factor,
  ]
  let expected = [0.24, 0.048]
  for index, curve in curves {
    assert_true((curve.hazard_rate_time(1.0) - expected[index]).abs() < 1.0e-14)
    assert_eq(@curvebase.TermStructure::reference_date(curve), start)
    assert_true(
      @credit_ts.as_default_probability_term_structure(curve) is Some(_),
    )
  }
  quote.set_value(0.5)
  handle.link_to(Some(replacement))
  let expected = [0.56, 0.09]
  for index, curve in curves {
    assert_true((curve.hazard_rate_time(1.0) - expected[index]).abs() < 1.0e-14)
    assert_eq(
      @curvebase.TermStructure::reference_date(curve),
      replacement_start,
    )
  }
  handle.reset()
  assert_true(
    @curvebase.TermStructure::day_counter(additive).equal(day_counter),
  )
  assert_true(@curvebase.TermStructure::day_counter(factor).equal(day_counter))
  let error = Ok(additive.day_counter_checked()) catch { error => Err(error) }
  assert_true(error is Err(_))
}
