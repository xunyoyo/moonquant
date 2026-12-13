///|
test "issuer probability view preserves handle relink notifications" {
  let reference_date = @time.Date::new(2026, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let first_curve : &@credit_ts.DefaultProbabilityTermStructure = @credit_ts.FlatHazardRate::with_reference_date(
    reference_date,
    @quotes.Value(0.01),
    day_counter,
  )
  let second_curve : &@credit_ts.DefaultProbabilityTermStructure = @credit_ts.FlatHazardRate::with_reference_date(
    reference_date,
    @quotes.Value(0.02),
    day_counter,
  )
  let curve_handle : @observe.Handle[
    &@credit_ts.DefaultProbabilityTermStructure,
  ] = @observe.Handle::new(@observe.Observable::node)
  curve_handle.link_to(Some(first_curve))
  let key = DefaultProbKey::empty()
  let issuer = Issuer::new(probabilities=[(key, curve_handle)])
  let probability_view = issuer.defaultProbability(key)
  let dependent = @observe.Node::new()
  dependent.register_with(@observe.Observable::node(probability_view))
  let initial_revision = dependent.verify()

  curve_handle.link_to(Some(second_curve))
  assert_true(dependent.verify() > initial_revision)

  let relinked_revision = dependent.verify()
  curve_handle.reset()
  assert_true(dependent.verify() > relinked_revision)
}
