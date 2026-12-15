///|
fn spot_recovery_basket(
  today : @time.Date,
  maturity : @time.Date,
) -> @credit.Basket raise @base.QlError {
  let pool = @credit.Pool::new()
  let key = @credit.DefaultProbKey::empty()
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  for (name, hazard) in [("B", 0.3), ("A", 0.1)] {
    let curve : &@credit_ts.DefaultProbabilityTermStructure = @credit_ts.InterpolatedHazardRateCurve::new(
      [today, maturity],
      [hazard, hazard],
      day_counter,
    )
    let handle = @observe.Handle::new(@observe.Observable::node)
    handle.link_to(Some(curve))
    pool.add(
      name,
      @credit.Issuer::new(probabilities=[(key, handle)]),
      contract_trigger=key,
    )
  }
  @credit.Basket::new(today, ["B", "A"], [100.0, 100.0], pool)
}

///|
test "Spot recovery samples the curve at the basket index with local extrapolation" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let maturity = today.add_days(365)
    let beyond = today.add_days(730)
    @observe.Settings::set(evaluation_date=Some(today))
    let basket = spot_recovery_basket(today, maturity)
    let model = @credit.SpotRecoveryLatentModel::new(
      [[0.5], [0.5], [0.5], [0.5]],
      [0.4, 0.4],
      1.0,
      GaussianQuadrature,
      @experimental_math.GaussianCopulaPolicy::new(),
    )
    model.resetBasket(basket)
    let weights = model.factorWeights()
    assert_eq(weights, [[0.5], [0.5], [0.5], [0.5]])
    let factors = [0.2, -0.4, -0.6, 0.3, 0.5]
    let default_sample = model.latentVarValue(factors, 0)
    assert_true((default_sample - (0.1 - 0.4 * 0.75.sqrt())).abs() < 1.0e-14)
    for index, name in basket.names() {
      let hazard = if name == "A" { 0.1 } else { 0.3 }
      let probability = 1.0 - @core_math.exp(-2.0 * hazard)
      let inverse = model.inverseCumulativeY(probability, index)
      assert_true(
        (model.cumulativeY(inverse, index) - probability).abs() < 1.0e-8,
      )
      let recovery_sample = model.latentRRVarValue(factors, index)
      assert_eq(recovery_sample, model.latentVarValue(factors, index + 2))
      let recovery_threshold = model.inverseCumulativeY(0.4, index + 2)
      let expected_recovery = model.cumulativeY(
        (recovery_sample - 0.25 * inverse) / 0.9375.sqrt() +
        2.0.sqrt() * recovery_threshold,
        index + 2,
      )
      assert_true(
        (model.conditionalRecovery(recovery_sample, index, beyond) -
        expected_recovery).abs() <
        1.0e-14,
      )
      let outside_range = Ok(model.expCondRecovery(beyond, index, [0.2])) catch {
        error => Err(error)
      }
      assert_true(outside_range is Err(_))
    }
  })
}

///|
priv struct SpotRecoveryPointIntegration {
  point : Double
  mut calls : Int32
}

///|
impl @experimental_math.LMIntegration for SpotRecoveryPointIntegration with fn integrate(
  self,
  integrand,
) raise @base.QlError {
  self.calls += 1
  @base.ql_wrap(() => integrand([self.point]))
}

///|
priv struct DerivedSpotRecovery {
  inner : @credit.GaussianSpotLossLM
  integrator : SpotRecoveryPointIntegration
}

///|
impl @observe.Observable for DerivedSpotRecovery with fn node(self) {
  @observe.Observable::node(self.inner)
}

///|
impl @experimental_math.LatentModelBehavior for DerivedSpotRecovery with fn base(
  self,
) {
  @experimental_math.LatentModelBehavior::base(self.inner)
}

///|
impl @experimental_math.LatentModelBehavior for DerivedSpotRecovery with fn copula(
  self,
) raise @base.QlError {
  @experimental_math.LatentModelBehavior::copula(self.inner)
}

///|
impl @experimental_math.LatentModelBehavior for DerivedSpotRecovery with fn integration(
  self,
) {
  self.integrator
}

///|
impl @experimental_math.LatentModelBehavior for DerivedSpotRecovery with fn update(
  self,
) raise @base.QlError {
  @experimental_math.LatentModelBehavior::update(self.inner)
}

///|
fn DerivedSpotRecovery::expectedLoss(
  self : DerivedSpotRecovery,
  date : @time.Date,
  name : Int32,
) -> Double raise @base.QlError {
  @credit.SpotRecoveryLatentModel::expected_loss_base(
    self.inner,
    self,
    date,
    name,
  )
}

///|
test "Spot expected loss uses the derived integration slot" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let maturity = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let model = @credit.SpotRecoveryLatentModel::new(
      [[0.5], [0.5], [0.5], [0.5]],
      [0.4, 0.4],
      1.0,
      GaussianQuadrature,
      @experimental_math.GaussianCopulaPolicy::new(),
    )
    model.resetBasket(spot_recovery_basket(today, maturity))
    let integrator : SpotRecoveryPointIntegration = { point: 0.3, calls: 0, }
    let derived = { inner: model, integrator, }
    let point = [integrator.point]
    let copula = @experimental_math.LatentModelBehavior::copula(model)
    let expected = copula.density(point) *
      model.conditionalExpLossRR(maturity, 0, point)
    assert_eq(derived.expectedLoss(maturity, 0), expected)
    assert_eq(integrator.calls, 1)
    assert_eq(
      model.expectedLoss(maturity, 0),
      model.expected_loss_base(model, maturity, 0),
    )
    assert_eq(integrator.calls, 1)
  })
}
