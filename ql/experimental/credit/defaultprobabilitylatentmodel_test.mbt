///|
test "DefaultLatentModel integrates independent defaults and tracks market correlation" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let horizon = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let pool = @credit.Pool::new()
    let key = @credit.DefaultProbKey::empty()
    let handle : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    handle.link_to(
      Some(
        @credit_ts.FlatHazardRate::with_reference_date(
          today,
          Value(0.1),
          day_counter,
        ),
      ),
    )
    let issuer = @credit.Issuer::new(probabilities=[(key, handle)])
    pool.add("A", issuer, contract_trigger=key)
    pool.add("B", issuer, contract_trigger=key)
    let basket = @credit.Basket::new(today, ["A", "B"], [1.0, 1.0], pool)
    let quote = @quotes.SimpleQuote::new(Some(0.0))
    let model = @credit.DefaultLatentModel::from_market_factor(
      @quotes.quote_handle(quote),
      2,
      GaussianQuadrature,
      @experimental_math.GaussianCopulaPolicy::new(),
    )
    assert_eq(model.conditionalDefaultProbability(1.0e-11, 0, [0.0]), 0.0)
    model.resetBasket(basket)
    let probability = 1.0 - @core_math.exp(-0.1)
    assert_true((model.probOfDefault(0, horizon) - probability).abs() < 1.0e-8)
    assert_true(model.defaultCorrelation(horizon, 0, 1).abs() < 1.0e-8)
    assert_true((model.defaultCorrelation(horizon, 0, 0) - 1.0).abs() < 1.0e-12)
    assert_true(
      (model.probAtLeastNEvents(1, horizon) -
      (2.0 * probability - probability * probability)).abs() <
      1.0e-8,
    )
    assert_eq(model.probAtLeastNEvents(3, horizon), 0.0)
    let revision = @observe.Observable::node(basket).verify()
    quote.set_value(0.35)
    assert_true(@observe.Observable::node(basket).verify() > revision)
    assert_true(model.defaultCorrelation(horizon, 0, 1) > 0.1)
  })
}

///|
test "Gaussian default latent constructors supply the default copula policy" {
  let quote = @quotes.SimpleQuote::new(Some(0.25))
  let correlation = @quotes.quote_handle(quote)
  let weights = [[0.5]]
  let default_weights : @credit.GaussianDefProbLM = @credit.DefaultLatentModel::new_gaussian(
    weights,
    GaussianQuadrature,
  )
  let default_market : @credit.GaussianDefProbLM = @credit.DefaultLatentModel::from_gaussian_market_factor(
    correlation,
    1,
    GaussianQuadrature,
  )
  let copula = @experimental_math.GaussianCopulaPolicy::new(init_traits=7)
  let explicit_weights = @credit.DefaultLatentModel::new(
    weights,
    GaussianQuadrature,
    copula,
  )
  let explicit_market = @credit.DefaultLatentModel::from_market_factor(
    correlation,
    1,
    GaussianQuadrature,
    copula,
  )
  let probability = default_weights.conditionalDefaultProbability(0.2, 0, [0.3])
  assert_eq(
    probability,
    explicit_weights.conditionalDefaultProbability(0.2, 0, [0.3]),
  )
  assert_eq(
    probability,
    default_market.conditionalDefaultProbability(0.2, 0, [0.3]),
  )
  let integral = default_weights.integrated_expected_value(_ => 1.0)
  assert_true((integral - 1.0).abs() < 1.0e-12)
  assert_eq(integral, default_market.integrated_expected_value(_ => 1.0))
  quote.set_value(0.64)
  let updated = default_market.conditionalDefaultProbability(0.2, 0, [0.3])
  assert_true(updated < probability)
  assert_eq(
    updated,
    explicit_market.conditionalDefaultProbability(0.2, 0, [0.3]),
  )
  assert_eq(
    probability,
    default_weights.conditionalDefaultProbability(0.2, 0, [0.3]),
  )
}

///|
priv struct RecordedLatentIntegration {
  mut calls : Int32
  point : Double
}

///|
impl @experimental_math.LMIntegration for RecordedLatentIntegration with fn integrate(
  self,
  f,
) raise @base.QlError {
  self.calls += 1
  @base.ql_wrap(() => f([self.point]))
}

///|
priv struct DerivedDefaultLatentModel {
  inner : &@experimental_math.LatentModelBehavior
  integration_ : RecordedLatentIntegration
  mut forwarded_expectations : Int32
}

///|
impl @observe.Observable for DerivedDefaultLatentModel with fn node(self) {
  @observe.Observable::node(self.inner)
}

///|
impl @experimental_math.LatentModelBehavior for DerivedDefaultLatentModel with fn base(
  self,
) {
  @experimental_math.LatentModelBehavior::base(self.inner)
}

///|
impl @experimental_math.LatentModelBehavior for DerivedDefaultLatentModel with fn copula(
  self,
) raise @base.QlError {
  @experimental_math.LatentModelBehavior::copula(self.inner)
}

///|
impl @experimental_math.LatentModelBehavior for DerivedDefaultLatentModel with fn integration(
  self,
) {
  self.integration_
}

///|
impl @experimental_math.LatentModelBehavior for DerivedDefaultLatentModel with fn integrated_expected_value(
  self,
  f,
) raise {
  self.forwarded_expectations += 1
  @experimental_math.LatentModelBehavior::integrated_expected_value(
    self.inner,
    f,
  )
}

///|
impl @experimental_math.LatentModelBehavior for DerivedDefaultLatentModel with fn update(
  self,
) raise @base.QlError {
  @experimental_math.LatentModelBehavior::update(self.inner)
}

///|
test "Default latent model formulas use the calling model's integration policy" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let horizon = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let pool = @credit.Pool::new()
    let key = @credit.DefaultProbKey::empty()
    let curve : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    curve.link_to(
      Some(
        @credit_ts.FlatHazardRate::with_reference_date(
          today,
          Value(-@core_math.ln(0.9)),
          @daycounters.Actual365Fixed::new().to_day_counter(),
        ),
      ),
    )
    let issuer = @credit.Issuer::new(probabilities=[(key, curve)])
    pool.add("A", issuer, contract_trigger=key)
    pool.add("B", issuer, contract_trigger=key)
    let basket = @credit.Basket::new(today, ["A", "B"], [50.0, 50.0], pool)
    let model = @credit.DefaultLatentModel::new(
      [[0.5], [0.5]],
      GaussianQuadrature,
      @experimental_math.GaussianCopulaPolicy::new(),
    )
    model.resetBasket(basket)

    let first_integrator : RecordedLatentIntegration = {
      calls: 0,
      point: -0.75,
    }
    let outer_integrator : RecordedLatentIntegration = { calls: 0, point: 0.5, }
    let derived : DerivedDefaultLatentModel = {
      inner: model,
      integration_: first_integrator,
      forwarded_expectations: 0,
    }
    let outer : DerivedDefaultLatentModel = {
      inner: derived,
      integration_: outer_integrator,
      forwarded_expectations: 0,
    }
    let normal = @distributions.NormalDistribution::new()
    let probability = 0.1
    for receiver in [derived, outer] {
      let integrator = receiver.integration_
      let point = integrator.point
      let density = normal.evaluate(point)
      let conditional = model.conditionalDefaultProbability(probability, 0, [
        point,
      ])
      let marginal = model.prob_of_default_base(receiver, 0, horizon)
      assert_true((marginal - density * conditional).abs() < 1.0e-12)
      assert_eq(integrator.calls, 1)

      let joint = density * conditional * conditional
      let expected_correlation = (joint - 0.01) / 0.09
      let correlation = model.default_correlation_base(receiver, horizon, 0, 1)
      assert_true((correlation - expected_correlation).abs() < 1.0e-12)
      assert_eq(integrator.calls, 2)

      let event_tail = model.prob_at_least_n_events_base(receiver, 1, horizon)
      assert_true(
        (event_tail - density * (2.0 * conditional - conditional * conditional)).abs() <
        1.0e-12,
      )
      assert_eq(integrator.calls, 3)
      assert_eq(receiver.forwarded_expectations, 0)

      assert_eq(model.prob_of_default_base(receiver, 0, today), 0.0)
      assert_true(
        (model.default_correlation_base(receiver, horizon, 0, 0) - 1.0).abs() <
        1.0e-12,
      )
      assert_eq(integrator.calls, 3)
    }
    assert_eq(first_integrator.calls, 3)
    assert_eq(outer_integrator.calls, 3)
    assert_true((model.probOfDefault(0, horizon) - probability).abs() < 1.0e-8)
    assert_eq(model.probOfDefault(0, today), 0.0)
    assert_true((model.defaultCorrelation(horizon, 0, 0) - 1.0).abs() < 1.0e-12)
    assert_true(
      (model.integrated_expected_value(_ => 1.0) - 1.0).abs() < 1.0e-10,
    )
    for receiver in [derived, outer] {
      let integrated = @experimental_math.LatentModelBehavior::integrated_expected_value(
        receiver,
        _ => 1.0,
      )
      assert_true((integrated - 1.0).abs() < 1.0e-10)
    }
    assert_eq(outer_integrator.calls, 3)
    assert_eq(first_integrator.calls, 3)
    assert_eq(outer.forwarded_expectations, 1)
    assert_eq(derived.forwarded_expectations, 2)
  })
}
