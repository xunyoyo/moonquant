///|
test "Gaussian random default times use the seeded sequence and horizon cutoff" {
  let today = @time.Date::new(2026, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let pool = @credit.Pool::new()
  let key = @credit.DefaultProbKey::empty()
  let curve : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  curve.link_to(
    Some(
      @credit_ts.FlatHazardRate::with_reference_date(
        today,
        Value(0.2),
        day_counter,
      ),
    ),
  )
  pool.add(
    "A",
    @credit.Issuer::new(probabilities=[(key, curve)]),
    contract_trigger=key,
  )

  let correlation = @quotes.SimpleQuote::new(Some(0.0))
  let copula = @credit.OneFactorGaussianCopula::new(
    @quotes.quote_handle(correlation),
  )
  let handle : @observe.Handle[&@credit.OneFactorCopula] = @observe.Handle::new(
    @observe.Observable::node,
  )
  handle.link_to(Some(copula))
  let model = @credit.GaussianRandomDefaultModel::new(
    pool,
    [key],
    handle,
    1.0e-10,
    123,
  )
  let random_model : &@credit.RandomDefaultModel = model
  random_model.nextSequence(tmax=10.0)
  let time = pool.getTime("A")
  // Second MT19937 output with seed 123, assigned to the idiosyncratic factor.
  let probability = (3062119789.0 + 0.5) / 4294967296.0
  let expected_time = -@core_math.ln(1.0 - probability) / 0.2
  assert_true((time - expected_time).abs() < 1.0e-7)
  @credit.RandomDefaultModel::reset(random_model)
  model.nextSequence(tmax=10.0)
  assert_eq(pool.getTime("A"), time)
  model.reset()
  model.nextSequence(tmax=1.0)
  assert_eq(pool.getTime("A"), 2.0)

  // The finite curve range rejects the default horizon without extrapolation.
  let default_view_result = Ok(random_model.nextSequence()) catch {
    error => Err(error.message())
  }
  let default_concrete_result = Ok(model.nextSequence()) catch {
    error => Err(error.message())
  }
  assert_true(default_view_result is Err(_))
  assert_eq(default_view_result, default_concrete_result)

  let revision = @observe.Observable::node(model).verify()
  correlation.set_value(0.6)
  assert_true(@observe.Observable::node(model).verify() > revision)
  let revision = @observe.Observable::node(model).verify()
  model.update()
  assert_true(@observe.Observable::node(model).verify() > revision)
}

///|
priv struct DerivedRandomDefaultModel {
  base : @credit.RandomDefaultModelBase
  public_node : @observe.Node
  horizons : Array[Double]
  inner : &@credit.RandomDefaultModel?
}

///|
impl @observe.Observable for DerivedRandomDefaultModel with fn node(self) {
  self.public_node
}

///|
impl @credit.RandomDefaultModel for DerivedRandomDefaultModel with fn random_default_model_base(
  self,
) {
  self.base
}

///|
impl @credit.RandomDefaultModel for DerivedRandomDefaultModel with fn next_sequence_impl(
  self,
  tmax,
) raise @base.QlError {
  self.horizons.push(tmax)
  if self.inner is Some(inner) {
    inner.nextSequence(tmax~)
  }
}

///|
impl @credit.RandomDefaultModel for DerivedRandomDefaultModel with fn reset(_) {

}

///|
test "RandomDefaultModel update invalidates observers of the public node" {
  let pool = @credit.Pool::new()
  let base = @credit.RandomDefaultModelBase::new(pool, [])
  let derived : DerivedRandomDefaultModel = {
    base,
    public_node: @observe.Node::new(),
    horizons: [],
    inner: None,
  }
  let outer : DerivedRandomDefaultModel = {
    base,
    public_node: @observe.Node::new(),
    horizons: [],
    inner: Some(derived),
  }
  outer.public_node.register_with(derived.public_node)
  let downstream = @observe.Node::new()
  downstream.register_with(outer.public_node)
  let downstream_before = downstream.verify()
  let derived_before = derived.public_node.verify()
  let base_before = base.node().verify()

  @credit.RandomDefaultModel::update(derived)
  assert_true(derived.public_node.verify() > derived_before)
  assert_true(downstream.verify() > downstream_before)
  assert_eq(base.node().verify(), base_before)

  let downstream_after = downstream.verify()
  let derived_after = derived.public_node.verify()
  @credit.RandomDefaultModel::update(outer)
  assert_true(downstream.verify() > downstream_after)
  assert_eq(derived.public_node.verify(), derived_after)
  assert_eq(base.node().verify(), base_before)
}

///|
test "RandomDefaultModel resolves the default horizon before downstream dispatch" {
  let base = @credit.RandomDefaultModelBase::new(@credit.Pool::new(), [])
  let derived : DerivedRandomDefaultModel = {
    base,
    public_node: @observe.Node::new(),
    horizons: [],
    inner: None,
  }
  let outer : DerivedRandomDefaultModel = {
    base,
    public_node: @observe.Node::new(),
    horizons: [],
    inner: Some(derived),
  }
  let model : &@credit.RandomDefaultModel = derived
  model.nextSequence()
  model.nextSequence(tmax=4.0)
  assert_eq(derived.horizons, [@base.QL_MAX_REAL, 4.0])

  let composed : &@credit.RandomDefaultModel = outer
  composed.nextSequence()
  composed.nextSequence(tmax=8.0)
  assert_eq(outer.horizons, [@base.QL_MAX_REAL, 8.0])
  assert_eq(derived.horizons, [@base.QL_MAX_REAL, 4.0, @base.QL_MAX_REAL, 8.0])
}
