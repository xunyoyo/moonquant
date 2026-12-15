///|
fn credit_loss_fixture(
  size : Int32,
  hazard : Double,
  defaulted : Int32,
  event_day : @time.Date,
  today : @time.Date,
) -> (@credit.Basket, @credit.GaussianConstantLossLM, @time.Date) raise @base.QlError {
  let inception = @time.Date::new(2026, 1, 1)
  let horizon = inception.add_days(365)
  @observe.Settings::set(evaluation_date=Some(today))
  let currency : @currency.Currency = Default::default()
  let key = @credit.DefaultProbKey::new(
    [@credit.DefaultType::new(default_type=Bankruptcy)],
    currency,
    SnrFor,
  )
  let event = @credit.BankruptcyEvent::with_recovery_rate(
    event_day,
    currency,
    SnrFor,
    event_day,
    0.4,
  )
  let curve : &@credit_ts.DefaultProbabilityTermStructure = @credit_ts.FlatHazardRate::with_reference_date(
    inception,
    Value(hazard),
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle = @observe.Handle::new(@observe.Observable::node)
  handle.link_to(Some(curve))
  let pool = @credit.Pool::new()
  let names = Array::makei(size, i => "Name \{i}")
  for i, name in names {
    let events : Array[&@credit.DefaultEventBehavior] = if i < defaulted {
      [event]
    } else {
      []
    }
    pool.add(
      name,
      @credit.Issuer::new(
        probabilities=[(key, handle)],
        events=@credit.DefaultEventSet::new(events~),
      ),
      contract_trigger=key,
    )
  }
  let basket = @credit.Basket::new(
    inception,
    names,
    Array::make(size, 100.0),
    pool,
  )
  let latent = @credit.ConstantLossLatentmodel::new(
    Array::make(size, [0.0]),
    Array::make(size, 0.4),
    GaussianQuadrature,
    @experimental_math.GaussianCopulaPolicy::new(),
  )
  (basket, latent, horizon)
}

///|
fn[T] assert_credit_loss_error(
  stat : () -> T raise @base.QlError,
  location : String,
) -> Unit raise {
  let result = Ok(stat()) catch { error => Err(error) }
  guard result is Err(error) else { fail("Expected QlError from \{location}") }
  assert_true(error.message().contains(location))
}

///|
test "pool loss statistics report recovery and notional size mismatch after a default" {
  @observe.with_saved_settings(() => {
    let (basket, latent, horizon) = credit_loss_fixture(
      2,
      0.1,
      1,
      @time.Date::new(2026, 1, 2),
      @time.Date::new(2026, 1, 3),
    )
    let models : Array[(&@credit.DefaultLossModel, String)] = [
      (
        @credit.HomogeneousPoolLossModel::new(latent, 20),
        "HomogeneousPoolLossModelBase::loss_distribution",
      ),
      (
        @credit.InhomogeneousPoolLossModel::new(latent, 20),
        "InhomogeneousPoolLossModelBase::loss_distribution",
      ),
    ]
    for entry in models {
      let (model, location) = entry
      basket.setLossModel(Some(model))
      assert_credit_loss_error(
        () => basket.expectedTrancheLoss(horizon),
        location,
      )
      assert_credit_loss_error(() => basket.percentile(horizon, 0.95), location)
      assert_credit_loss_error(
        () => basket.expectedShortfall(horizon, 0.95),
        location,
      )
    }
  })
}

///|
priv struct FactorRecovery {
  latent : @credit.GaussianConstantLossLM
  seen_factors : Array[Double]
}

///|
impl @observe.Observable for FactorRecovery with fn node(self) {
  @observe.Observable::node(self.latent)
}

///|
impl @credit.BinomialLossLatentModel for FactorRecovery with fn reset_basket(
  self,
  basket,
) {
  self.latent.resetBasket(basket)
}

///|
impl @credit.BinomialLossLatentModel for FactorRecovery with fn inverse_cumulative_y(
  self,
  probability,
  name,
) {
  @credit.BinomialLossLatentModel::inverse_cumulative_y(
    self.latent,
    probability,
    name,
  )
}

///|
impl @credit.BinomialLossLatentModel for FactorRecovery with fn conditional_default_probability_inv_p(
  self,
  probability,
  name,
  factors,
) {
  self.latent.conditionalDefaultProbabilityInvP(probability, name, factors)
}

///|
impl @credit.BinomialLossLatentModel for FactorRecovery with fn conditional_recovery(
  self,
  _,
  name,
  factors,
) {
  self.seen_factors.push(factors[0])
  if name == 0 && factors[0] > 0.0 {
    0.8
  } else {
    0.4
  }
}

///|
impl @credit.BinomialLossLatentModel for FactorRecovery with fn integrated_expected_value(
  self,
  f,
) {
  @credit.BinomialLossLatentModel::integrated_expected_value(self.latent, f)
}

///|
impl @credit.BinomialLossLatentModel for FactorRecovery with fn integrated_expected_value_v(
  self,
  f,
) {
  @credit.BinomialLossLatentModel::integrated_expected_value_v(self.latent, f)
}

///|
test "downstream binomial model uses factor-dependent recovery in its integrals" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let (basket, latent, horizon) = credit_loss_fixture(2, 0.1, 0, today, today)
    let fixed = @credit.BinomialLossModel::new(latent)
    basket.setLossModel(Some(fixed))
    let fixed_loss = basket.expectedTrancheLoss(horizon)
    let recovery = FactorRecovery::{ latent, seen_factors: [], }
    let model = @credit.BinomialLossModel::new(recovery)
    basket.setLossModel(Some(model))
    assert_true(basket.expectedTrancheLoss(horizon) < fixed_loss)
    assert_true(recovery.seen_factors.any(factor => factor > 0.0))
    assert_true(recovery.seen_factors.any(factor => factor < 0.0))
    assert_eq(model.expectedDistribution(horizon).length(), 3)
    assert_eq(model.lossPoints(horizon).length(), 3)
    assert_eq(
      model
      .lossProbability(horizon, [100.0, 100.0], [-1.0, -1.0], [0.0])
      .length(),
      3,
    )
  })
}

///|
test "binomial statistics reject inconsistent or empty live names" {
  @observe.with_saved_settings(() => {
    let event = @time.Date::new(2026, 1, 2)
    for
      scenario in [
        (1, @time.Date::new(2026, 1, 1), "BinomialLossModel::loss_points"),
        (2, @time.Date::new(2026, 1, 3), "BinomialLossModel::loss_probability"),
      ] {
      let (defaulted, today, location) = scenario
      let (basket, latent, horizon) = credit_loss_fixture(
        2, 0.1, defaulted, event, today,
      )
      basket.setLossModel(Some(@credit.BinomialLossModel::new(latent)))
      assert_credit_loss_error(
        () => basket.expectedTrancheLoss(horizon),
        location,
      )
      assert_credit_loss_error(() => basket.lossDistribution(horizon), location)
      assert_credit_loss_error(() => basket.percentile(horizon, 0.95), location)
      assert_credit_loss_error(
        () => basket.expectedShortfall(horizon, 0.95),
        location,
      )
    }
  })
}

///|
test "historical binomial loss points contain one NaN after the last default" {
  @observe.with_saved_settings(() => {
    let query = @time.Date::new(2026, 1, 2)
    let (basket, latent, _) = credit_loss_fixture(
      1,
      0.1,
      1,
      query.add_days(1),
      query.add_days(2),
    )
    let model = @credit.BinomialLossModel::new(latent)
    basket.setLossModel(Some(model))
    @observe.LazyObjectBehavior::calculate(basket)
    assert_eq(basket.remainingNotional(end_date=query), 100.0)
    assert_eq(basket.remainingSize(), 0)
    let points = model.lossPoints(query)
    assert_eq(points.length(), 1)
    assert_true(points[0].is_nan())
  })
}

///|
fn assert_loss_model_node_is_independent(
  make_model : (@credit.GaussianConstantLossLM) -> &@credit.DefaultLossModel raise,
) -> Unit raise {
  let latent = @credit.ConstantLossLatentmodel::new(
    [[0.0]],
    [0.4],
    GaussianQuadrature,
    @experimental_math.GaussianCopulaPolicy::new(),
  )
  let latent_node = @observe.Observable::node(latent)
  let upstream = @observe.Node::new()
  latent_node.register_with(upstream)
  let model = make_model(latent)
  let model_node = @observe.Observable::node(model)
  assert_true(
    physical_equal(model_node, model.default_loss_model_base().node()),
  )
  let revision = model_node.verify()
  upstream.touch()
  assert_eq(latent_node.verify(), upstream.verify())
  assert_eq(model_node.verify(), revision)
  model_node.unregister_with_all()
  assert_eq(latent_node.unregister_with(upstream), 1)
}

///|
test "binomial model owns its observable node" {
  assert_loss_model_node_is_independent(latent => {
    @credit.BinomialLossModel::new(latent)
  })
}

///|
test "homogeneous pool model owns its observable node" {
  assert_loss_model_node_is_independent(latent => {
    @credit.HomogeneousPoolLossModel::new(latent, 20)
  })
}

///|
test "inhomogeneous pool model owns its observable node" {
  assert_loss_model_node_is_independent(latent => {
    @credit.InhomogeneousPoolLossModel::new(latent, 20)
  })
}

///|
test "binomial tail statistics report past-end C++ iterator paths" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let (large, latent, horizon) = credit_loss_fixture(
      500, 2.302585092994046, 0, today, today,
    )
    large.setLossModel(Some(@credit.BinomialLossModel::new(latent)))
    assert_credit_loss_error(
      () => large.percentile(horizon, 0.99),
      "BinomialLossModel::percentile",
    )
    let (single, latent, horizon) = credit_loss_fixture(
      1, 0.1053605156578263, 0, today, today,
    )
    single.setLossModel(Some(@credit.BinomialLossModel::new(latent)))
    assert_credit_loss_error(
      () => single.expectedShortfall(horizon, 0.95),
      "integration would advance beyond the last loss point",
    )
  })
}

///|
test "binomial historical queries use query-date capital and evaluation-date survivors" {
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2026, 1, 1)
    let query = start.add_days(365)
    let (basket, latent, _) = credit_loss_fixture(
      2,
      @core_math.ln(2.0),
      1,
      query.add_days(1),
      query.add_days(2),
    )
    let state = @credit.BinomialLossModelBase::new(latent)
    let model = state.as_model()
    basket.setLossModel(Some(model))
    let distribution = basket.lossDistribution(query)
    let notionals = basket.remainingNotionals(end_date=query)
    assert_eq(notionals, [100.0, 100.0])
    assert_eq(basket.remainingSize(), 1)
    assert_eq(model.averageLoss(query, notionals, [0.0]), 0.3)
    let points = model.lossPoints(query)
    assert_eq(points.length(), 2)
    assert_eq(points[0], 0.0)
    assert_true((points[1] - 60.0).abs() < 1.0e-8)
    let density = model.lossProbability(query, notionals, [0.0], [0.0])
    assert_eq(density, [0.5, 0.5])
    assert_eq(
      model.lossProbability(query, notionals, [0.0, 5.0], [0.0]),
      density,
    )
    assert_credit_loss_error(
      () => model.lossProbability(query, [], [0.0], [0.0]),
      "too few notionals",
    )
    assert_credit_loss_error(
      () => model.lossProbability(query, notionals, [], [0.0]),
      "too few inverse",
    )
    assert_credit_loss_error(
      () => model.averageLoss(query, [], [0.0]),
      "too few notionals",
    )
    let probabilities = model.expectedDistribution(query)
    assert_eq(probabilities.length(), 2)
    assert_true((probabilities[0] - 0.5).abs() < 1.0e-8)
    assert_true((probabilities[1] - 0.5).abs() < 1.0e-8)
    assert_true((distribution.get(0.0).unwrap() - 0.5).abs() < 1.0e-8)
    assert_true((distribution.get(points[1]).unwrap() - 1.0).abs() < 1.0e-8)
    assert_true((basket.percentile(query, 1.0) - 60.0).abs() < 1.0e-8)
    assert_true((basket.expectedTrancheLoss(query) - 60.0).abs() < 1.0e-8)
    state.set_tranche_amounts(10.0, 30.0)
    assert_eq(
      model.condTrancheLoss(query, [25.0], notionals, [0.0], [0.0]),
      7.5,
    )
    assert_true((model.expectedTrancheLoss(query) - 10.0).abs() < 1.0e-8)
    assert_credit_loss_error(
      () => {
        model.condTrancheLoss(query, [0.0, 60.0, 120.0], notionals, [0.0], [0.0])
      },
      "loss point count",
    )
  })
}

///|
priv struct DerivedBinomial {
  state : @credit.BinomialLossModelBase[@credit.GaussianConstantLossLM]
  parent : &@credit.DefaultLossModel
  middle_loss : Double
  mut calls : Int32
}

///|
impl @observe.Observable for DerivedBinomial with fn node(self) {
  @observe.Observable::node(self.parent)
}

///|
impl @credit.DefaultLossModel for DerivedBinomial with fn default_loss_model_base(
  self,
) {
  self.parent.default_loss_model_base()
}

///|
impl @credit.DefaultLossModel for DerivedBinomial with fn reset_model(self) {
  self.parent.reset_model()
}

///|
impl @credit.DefaultLossModel for DerivedBinomial with fn lossDistribution(
  self,
  _,
) {
  self.calls += 1
  @sorted_map.SortedMap([(0.0, 0.1), (self.middle_loss, 0.9), (100.0, 1.0)])
}

///|
impl @credit.DefaultLossModel for DerivedBinomial with fn percentile(
  self,
  date,
  p,
) {
  self.state.percentile_base(self, date, p)
}

///|
impl @credit.DefaultLossModel for DerivedBinomial with fn expectedShortfall(
  self,
  date,
  p,
) {
  self.state.expected_shortfall_base(self, date, p)
}

///|
test "binomial percentile and shortfall use the outer model distribution" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let (basket, latent, horizon) = credit_loss_fixture(1, 0.1, 0, today, today)
    let state = @credit.BinomialLossModelBase::new(latent)
    let model = state.as_model()
    let derived = DerivedBinomial::{
      state,
      parent: model,
      middle_loss: 40.0,
      calls: 0,
    }
    let outer = DerivedBinomial::{
      state,
      parent: derived,
      middle_loss: 60.0,
      calls: 0,
    }
    for
      (current, expected_var, expected_es) in [
        (derived, 20.0, 38.0),
        (outer, 30.0, 52.0),
      ] {
      basket.setLossModel(Some(current))
      assert_true(
        (basket.percentile(horizon, 0.5) - expected_var).abs() < 1.0e-12,
      )
      assert_true(
        (basket.expectedShortfall(horizon, 0.5) - expected_es).abs() < 1.0e-12,
      )
      assert_eq(basket.expectedShortfall(today, 0.5), 0.0)
      assert_eq(current.calls, 2)
    }
    assert_eq(derived.calls, 2)
  })
}

///|
test "pool extensions can reprice their own base state with different buckets and exposures" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let (basket, latent, horizon) = credit_loss_fixture(2, 0.1, 0, today, today)
    let homogeneous = @credit.HomogeneousPoolLossModelBase::new(latent, 20)
    let inhomogeneous = @credit.InhomogeneousPoolLossModelBase::new(latent, 20)
    let check = fn(
      model : &@credit.DefaultLossModel,
      distribution : () -> @credit.Distribution raise @base.QlError,
      resize : () -> Unit,
      halve_exposures : () -> Unit,
    ) raise {
      basket.setLossModel(Some(model))
      let initial = basket.expectedTrancheLoss(horizon)
      assert_true(initial > 0.0)
      assert_eq(distribution().size(), 20)
      resize()
      assert_eq(distribution().size(), 40)
      let full = basket.expectedTrancheLoss(horizon)
      halve_exposures()
      assert_true(basket.expectedTrancheLoss(horizon) < full)
      model.reset_model()
      assert_eq(distribution().size(), 40)
      assert_eq(basket.expectedTrancheLoss(horizon), full)
    }
    homogeneous.set_tranche_ratios(0.1, 0.6)
    assert_eq((homogeneous.attachment(), homogeneous.detachment()), (0.1, 0.6))
    homogeneous.set_notional(300.0)
    assert_eq(homogeneous.notional(), 300.0)
    homogeneous.set_tranche_amounts(30.0, 180.0)
    assert_eq(
      (homogeneous.attachment_amount(), homogeneous.detachment_amount()),
      (30.0, 180.0),
    )
    inhomogeneous.set_tranche_ratios(0.1, 0.6)
    assert_eq(
      (inhomogeneous.attachment(), inhomogeneous.detachment()),
      (0.1, 0.6),
    )
    inhomogeneous.set_notional(300.0)
    assert_eq(inhomogeneous.notional(), 300.0)
    inhomogeneous.set_tranche_amounts(30.0, 180.0)
    assert_eq(
      (inhomogeneous.attachment_amount(), inhomogeneous.detachment_amount()),
      (30.0, 180.0),
    )
    check(
      homogeneous.as_model(),
      () => homogeneous.loss_distribution(horizon),
      () => homogeneous.set_buckets(40),
      () => homogeneous.set_notionals([50.0, 50.0]),
    )
    check(
      inhomogeneous.as_model(),
      () => inhomogeneous.loss_distribution(horizon),
      () => inhomogeneous.set_buckets(40),
      () => inhomogeneous.set_notionals([50.0, 50.0]),
    )
  })
}
