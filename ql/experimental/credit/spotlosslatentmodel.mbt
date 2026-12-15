// Ported from QuantLib v1.44 ql/experimental/credit/spotlosslatentmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
/// Shared state for spot recovery latent models. `integration` corresponds to
/// the C++ protected integration accessor.
pub struct SpotRecoveryLatentModelBase {
  priv cross_idiosync_factors : Array[Double]
  priv num_names : Int32
  priv mut basket : Basket?
  priv mut integration : &@experimental_math.LMIntegration?
}

///|
pub fn SpotRecoveryLatentModelBase::new(
  factor_weights : ArrayView[Array[Double]],
  _integration_type : @experimental_math.LatentModelIntegrationType,
) -> Self raise @base.QlError {
  let num_names = factor_weights.length() / 2
  @base.ql_require(
    factor_weights.length() % 2 == 0,
    "Number of RR variables must be equal to number of default variables",
  )
  let cross = []
  for name in 0..<num_names {
    let default_weights = factor_weights[name]
    let recovery_weights = factor_weights[name + num_names]
    @base.ql_require(
      recovery_weights.length() == default_weights.length(),
      "Default and recovery factor weights must have matching dimensions.",
    )
    let mut covariance = 0.0
    for factor in 0..<default_weights.length() {
      let default_weight = default_weights[factor]
      let recovery_weight = recovery_weights[factor]
      covariance += default_weight *
        default_weight *
        recovery_weight *
        recovery_weight
    }
    cross.push(covariance)
  }
  { cross_idiosync_factors: cross, num_names, basket: None, integration: None, }
}

///|
pub fn SpotRecoveryLatentModelBase::set_integration(
  self : SpotRecoveryLatentModelBase,
  integration : &@experimental_math.LMIntegration,
) -> Unit {
  self.integration = Some(integration)
}

///|
/// Spot stochastic recovery model over default and recovery latent variables.
pub struct SpotRecoveryLatentModel[P] {
  priv latent : @experimental_math.LatentModel[P]
  priv recoveries : Array[Double]
  priv model_a : Double
  priv base : SpotRecoveryLatentModelBase
  priv node : @observe.Node
}

///|
pub type GaussianSpotLossLM = SpotRecoveryLatentModel[
  @experimental_math.GaussianCopulaPolicy,
]

///|
pub type TSpotLossLM = SpotRecoveryLatentModel[@experimental_math.TCopulaPolicy]

///|
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::new(
  factor_weights : ArrayView[Array[Double]],
  recoveries : ArrayView[Double],
  model_a : Double,
  integration_type : @experimental_math.LatentModelIntegrationType,
  copula : P,
) -> Self[P] raise @base.QlError {
  let base = SpotRecoveryLatentModelBase::new(factor_weights, integration_type)
  @base.ql_require(
    recoveries.length() == base.num_names,
    "Number of recoveries does not match number of defaultable entities.",
  )
  let latent = @experimental_math.LatentModel::new(factor_weights, copula)
  let integration = latent.base.create_lm_integration(
    latent.num_factors(),
    integration_type~,
  )
  base.set_integration(integration)
  latent.set_integration(integration)
  {
    latent,
    recoveries: recoveries.to_owned(),
    model_a,
    base,
    node: @observe.Node::new(),
  }
}

///|
/// Access to the C++ protected integration handle.
pub fn[P] SpotRecoveryLatentModel::integration(
  self : SpotRecoveryLatentModel[P],
) -> &@experimental_math.LMIntegration {
  match self.base.integration {
    Some(integration) => integration
    None => abort("Spot recovery latent model integration is not initialized.")
  }
}

///|
/// Public inherited LatentModel operation.
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::factorWeights(
  self : SpotRecoveryLatentModel[P],
) -> Array[Array[Double]] raise @base.QlError {
  @base.ql_wrap(() => self.latent.factor_weights())
}

///|
/// Public inherited LatentModel operation.
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::inverseCumulativeY(
  self : SpotRecoveryLatentModel[P],
  probability : Double,
  name : Int32,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => self.latent.inverse_cumulative_y(probability, name))
}

///|
/// Public inherited LatentModel operation.
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::cumulativeY(
  self : SpotRecoveryLatentModel[P],
  value : Double,
  name : Int32,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => self.latent.cumulative_y(value, name))
}

///|
/// Public inherited LatentModel operation.
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::latentVarValue(
  self : SpotRecoveryLatentModel[P],
  all_factors : ArrayView[Double],
  name : Int32,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => self.latent.latent_var_value(all_factors, name))
}

///|
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::integrated_expected_value(
  self : Self[P],
  f : (Array[Double]) -> Double raise,
) -> Double raise {
  @experimental_math.LatentModelBehavior::integrated_expected_value(self, f)
}

///|
pub impl[P : @experimental_math.LatentCopula] @observe.Observable for SpotRecoveryLatentModel[
  P,
] with fn node(self) {
  self.node
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for SpotRecoveryLatentModel[
  P,
] with fn base(self) {
  self.latent.base
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for SpotRecoveryLatentModel[
  P,
] with fn copula(self) raise @base.QlError {
  @experimental_math.LatentModelBehavior::copula(self.latent)
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for SpotRecoveryLatentModel[
  P,
] with fn integration(self) raise @base.QlError {
  self.integration()
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for SpotRecoveryLatentModel[
  P,
] with fn update(self) raise @base.QlError {
  self.latent.update()
}

///|
pub fn[P] SpotRecoveryLatentModel::resetBasket(
  self : SpotRecoveryLatentModel[P],
  basket : Basket,
) -> Unit raise @base.QlError {
  self.base.basket = Some(basket)
  @base.ql_require(
    basket.size() == self.base.num_names,
    "Incompatible new basket and model sizes.",
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::conditionalDefaultProbability(
  self : SpotRecoveryLatentModel[P],
  date : @time.Date,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  let probability = self.unconditional_default_probability(date, name)
  self.conditionalDefaultProbability_from_probability(
    probability, name, market_factors,
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::conditionalDefaultProbability_from_probability(
  self : SpotRecoveryLatentModel[P],
  probability : Double,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  if probability < 1.0e-10 {
    return 0.0
  }
  self.conditionalDefaultProbabilityInvP(
    self.inverseCumulativeY(probability, name),
    name,
    market_factors,
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::conditionalDefaultProbabilityInvP(
  self : SpotRecoveryLatentModel[P],
  inverse_probability : Double,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  let weights = @base.ql_wrap(() => self.latent.factor_weights())
  @base.ql_require(
    name >= 0 && name < self.base.num_names,
    "Default latent model name index out of range.",
  )
  let mut weighted_market = 0.0
  for factor, weight in weights[name] {
    @base.ql_require(
      factor < market_factors.length(),
      "Too few market factors for the default latent model.",
    )
    weighted_market += weight * market_factors[factor]
  }
  let copula = @experimental_math.LatentModelBehavior::copula(self.latent)
  copula.cumulative_z(
    (inverse_probability - weighted_market) /
    self.latent.base.idiosync_factors[name],
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::expCondRecovery(
  self : SpotRecoveryLatentModel[P],
  date : @time.Date,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  let probability = self.unconditional_default_probability(date, name)
  self.expCondRecoveryP(probability, name, market_factors)
}

///|
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::expCondRecoveryP(
  self : SpotRecoveryLatentModel[P],
  unconditional_default_probability : Double,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.expCondRecoveryInvPinvRR(
    self.inverseCumulativeY(unconditional_default_probability, name),
    self.inverseCumulativeY(self.recovery(name), name + self.base.num_names),
    name,
    market_factors,
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::expCondRecoveryInvPinvRR(
  self : SpotRecoveryLatentModel[P],
  inverse_default_probability : Double,
  inverse_recovery_probability : Double,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  let weights = @base.ql_wrap(() => self.latent.factor_weights())
  let mut weighted_market = 0.0
  let mut recovery_variance_factor = 0.0
  for factor in 0..<weights[name].length() {
    weighted_market += weights[name][factor] * market_factors[factor]
    let recovery_weight = weights[name + self.base.num_names][factor]
    recovery_variance_factor += recovery_weight * recovery_weight
  }
  let cross = self.base.cross_idiosync_factors[name]
  let a = self.model_a
  let copula = @experimental_math.LatentModelBehavior::copula(self.latent)
  copula.cumulative_z(
    (
      weighted_market +
      (1.0 - cross).sqrt() * (1.0 + a * a).sqrt() * inverse_recovery_probability -
      cross.sqrt() * inverse_default_probability
    ) /
    (1.0 - recovery_variance_factor + a * a * (1.0 - cross)).sqrt(),
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::conditionalRecovery(
  self : SpotRecoveryLatentModel[P],
  latent_variable_sample : Double,
  name : Int32,
  date : @time.Date,
) -> Double raise @base.QlError {
  let probability = self.unconditional_default_probability(
    date,
    name,
    sample_recovery=true,
  )
  if probability < 1.0e-10 {
    return 0.0
  }
  let recovery_name = name + self.base.num_names
  self.cumulativeY(
    (
      latent_variable_sample -
      self.base.cross_idiosync_factors[name].sqrt() *
      self.inverseCumulativeY(probability, name)
    ) /
    (self.model_a * (1.0 - self.base.cross_idiosync_factors[name]).sqrt()) +
    (1.0 + 1.0 / (self.model_a * self.model_a)).sqrt() *
    self.inverseCumulativeY(self.recovery(name), recovery_name),
    recovery_name,
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::latentRRVarValue(
  self : SpotRecoveryLatentModel[P],
  all_factors : ArrayView[Double],
  name : Int32,
) -> Double raise @base.QlError {
  self.latentVarValue(all_factors, name + self.base.num_names)
}

///|
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::conditionalExpLossRR(
  self : SpotRecoveryLatentModel[P],
  date : @time.Date,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  let probability = self.unconditional_default_probability(date, name)
  let inverse_probability = self.inverseCumulativeY(probability, name)
  let inverse_recovery = self.inverseCumulativeY(
    self.recovery(name),
    name + self.base.num_names,
  )
  self.conditionalExpLossRRInv(
    inverse_probability, inverse_recovery, name, market_factors,
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::conditionalExpLossRRInv(
  self : SpotRecoveryLatentModel[P],
  inverse_probability : Double,
  inverse_recovery : Double,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.conditionalDefaultProbabilityInvP(
    inverse_probability, name, market_factors,
  ) *
  (
    1.0 -
    self.expCondRecoveryInvPinvRR(
      inverse_probability, inverse_recovery, name, market_factors,
    )
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::expectedLoss(
  self : SpotRecoveryLatentModel[P],
  date : @time.Date,
  name : Int32,
) -> Double raise @base.QlError {
  self.expected_loss_base(self, date, name)
}

///|
/// Expected loss calculation parameterized by the model interface so derived
/// models obtain integration through their virtual LatentModelBehavior slot.
pub fn[P : @experimental_math.LatentCopula] SpotRecoveryLatentModel::expected_loss_base(
  self : SpotRecoveryLatentModel[P],
  model : &@experimental_math.LatentModelBehavior,
  date : @time.Date,
  name : Int32,
) -> Double raise @base.QlError {
  let probability = self.unconditional_default_probability(date, name)
  let inverse_probability = self.inverseCumulativeY(probability, name)
  let inverse_recovery = self.inverseCumulativeY(
    self.recovery(name),
    name + self.base.num_names,
  )
  let integration = @experimental_math.LatentModelBehavior::integration(model)
  let copula = @experimental_math.LatentModelBehavior::copula(self.latent)
  @base.ql_wrap(() => {
    @experimental_math.LMIntegration::integrate(integration, factors => {
      copula.density(factors) *
      self.conditionalExpLossRRInv(
        inverse_probability, inverse_recovery, name, factors,
      )
    })
  })
}

///|
fn[P] SpotRecoveryLatentModel::recovery(
  self : SpotRecoveryLatentModel[P],
  name : Int32,
) -> Double raise @base.QlError {
  guard self.recoveries.get(name) is Some(recovery) else {
    return @base.ql_fail("Recovery index out of range in spot loss model.")
  }
  recovery
}

///|
fn[P] SpotRecoveryLatentModel::basket(
  self : SpotRecoveryLatentModel[P],
) -> Basket raise @base.QlError {
  match self.base.basket {
    Some(basket) => basket
    None => @base.ql_fail("No portfolio basket set.")
  }
}

///|
fn[P] SpotRecoveryLatentModel::unconditional_default_probability(
  self : SpotRecoveryLatentModel[P],
  date : @time.Date,
  name : Int32,
  sample_recovery~ : Bool = false,
) -> Double raise @base.QlError {
  let basket = self.basket()
  let pool = basket.pool()
  // QuantLib's sample recovery uses Basket::names() and enables extrapolation.
  let names = if sample_recovery { basket.names() } else { pool.names() }
  let keys = basket.defaultKeys()
  @base.ql_require(
    name >= 0 &&
    name < self.base.num_names &&
    name < names.length() &&
    name < keys.length(),
    "Basket name index out of range in spot recovery latent model.",
  )
  let curve = pool.get(names[name]).defaultProbability(keys[name]).get()
  @credit_ts.DefaultProbabilityTermStructure::default_probability(
    curve,
    date,
    extrapolate=sample_recovery,
  )
}
