// Ported from QuantLib v1.44 ql/experimental/credit/constantlosslatentmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
/// Constant deterministic loss amounts for default latent variables.
pub struct ConstantLossLatentmodel[P] {
  priv default_model : DefaultLatentModel[P]
  priv recoveries : Array[Double]
}

///|
pub type GaussianConstantLossLM = ConstantLossLatentmodel[
  @experimental_math.GaussianCopulaPolicy,
]

///|
pub type TConstantLossLM = ConstantLossLatentmodel[
  @experimental_math.TCopulaPolicy,
]

///|
/// Access the shared default latent model and its inherited latent operations.
pub fn[P] ConstantLossLatentmodel::default_latent_model(
  self : Self[P],
) -> DefaultLatentModel[P] {
  self.default_model
}

///|
pub impl[P : @experimental_math.LatentCopula] @observe.Observable for ConstantLossLatentmodel[
  P,
] with fn node(self) {
  @observe.Observable::node(self.default_model)
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for ConstantLossLatentmodel[
  P,
] with fn base(self) {
  @experimental_math.LatentModelBehavior::base(
    self.default_model.latent_model(),
  )
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for ConstantLossLatentmodel[
  P,
] with fn copula(self) raise @base.QlError {
  @experimental_math.LatentModelBehavior::copula(
    self.default_model.latent_model(),
  )
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for ConstantLossLatentmodel[
  P,
] with fn integration(self) raise @base.QlError {
  @experimental_math.LatentModelBehavior::integration(
    self.default_model.latent_model(),
  )
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for ConstantLossLatentmodel[
  P,
] with fn update(self) raise @base.QlError {
  @experimental_math.LatentModelBehavior::update(self.default_model)
}

///|
/// Construct from factor weights and a recovery rate for each name.
pub fn[P : @experimental_math.LatentCopula] ConstantLossLatentmodel::new(
  factor_weights : ArrayView[Array[Double]],
  recoveries : ArrayView[Double],
  integration_type : @experimental_math.LatentModelIntegrationType,
  copula : P,
) -> Self[P] raise @base.QlError {
  @base.ql_require(
    recoveries.length() == factor_weights.length(),
    "Incompatible factors and recovery sizes.",
  )
  {
    default_model: DefaultLatentModel::new(
      factor_weights, integration_type, copula,
    ),
    recoveries: recoveries.to_owned(),
  }
}

///|
/// Construct using a market correlation quote.
pub fn[P : @experimental_math.LatentCopula] ConstantLossLatentmodel::from_market_factor(
  market_correlation : @observe.Handle[&@quotes.Quote],
  recoveries : ArrayView[Double],
  integration_type : @experimental_math.LatentModelIntegrationType,
  variables : Int32,
  copula : P,
) -> Self[P] raise @base.QlError {
  @base.ql_require(
    recoveries.length() == variables,
    "Incompatible model and recovery sizes.",
  )
  {
    default_model: DefaultLatentModel::from_market_factor(
      market_correlation, variables, integration_type, copula,
    ),
    recoveries: recoveries.to_owned(),
  }
}

///|
pub fn[P] ConstantLossLatentmodel::conditionalRecovery(
  self : Self[P],
  _date : @time.Date,
  name : Int32,
  _market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.recovery(name)
}

///|
/// Reset the basket of the same default model used by this loss model.
pub fn[P : @experimental_math.LatentCopula] ConstantLossLatentmodel::resetBasket(
  self : Self[P],
  basket : Basket,
) -> Unit raise @base.QlError {
  self.default_model.resetBasket(basket)
}

///|
pub fn[P : @experimental_math.LatentCopula] ConstantLossLatentmodel::probOfDefault(
  self : Self[P],
  name : Int32,
  date : @time.Date,
) -> Double raise @base.QlError {
  self.default_model.probOfDefault(name, date)
}

///|
pub fn[P : @experimental_math.LatentCopula] ConstantLossLatentmodel::conditionalDefaultProbability(
  self : Self[P],
  probability : Double,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.default_model.conditionalDefaultProbability(
    probability, name, market_factors,
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] ConstantLossLatentmodel::conditionalDefaultProbabilityInvP(
  self : Self[P],
  inverse_probability : Double,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.default_model.conditionalDefaultProbabilityInvP(
    inverse_probability, name, market_factors,
  )
}

///|
pub fn[P] ConstantLossLatentmodel::conditional_recovery_probability(
  self : Self[P],
  _unconditional_default_probability : Double,
  name : Int32,
  _market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.recovery(name)
}

///|
pub fn[P] ConstantLossLatentmodel::conditionalRecoveryInvP(
  self : Self[P],
  _inverse_unconditional_default_probability : Double,
  name : Int32,
  _market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.recovery(name)
}

///|
pub fn[P] ConstantLossLatentmodel::conditional_recovery_at_latent_sample(
  self : Self[P],
  _latent_variable_sample : Double,
  name : Int32,
  _date : @time.Date,
) -> Double raise @base.QlError {
  self.recovery(name)
}

///|
pub fn[P] ConstantLossLatentmodel::recoveries(self : Self[P]) -> Array[Double] {
  self.recoveries.copy()
}

///|
pub fn[P] ConstantLossLatentmodel::expectedRecovery(
  self : Self[P],
  _date : @time.Date,
  name : Int32,
  _key : DefaultProbKey,
) -> Double raise @base.QlError {
  self.recovery(name)
}

///|
fn[P] ConstantLossLatentmodel::recovery(
  self : Self[P],
  name : Int32,
) -> Double raise @base.QlError {
  guard self.recoveries.get(name) is Some(recovery) else {
    return @base.ql_fail("Recovery index out of range in constant loss model.")
  }
  recovery
}

///|
pub struct ConstantLossModel[P] {
  priv latent_model : ConstantLossLatentmodel[P]
  priv loss_base : DefaultLossModelBase
}

///|
/// Access the shared constant recovery model.
pub fn[P] ConstantLossModel::constant_loss_latent_model(
  self : Self[P],
) -> ConstantLossLatentmodel[P] {
  self.latent_model
}

///|
/// Access the same default model used by the basket's loss model operations.
pub fn[P] ConstantLossModel::default_latent_model(
  self : Self[P],
) -> DefaultLatentModel[P] {
  self.latent_model.default_latent_model()
}

///|
pub fn[P] ConstantLossModel::recoveries(self : Self[P]) -> Array[Double] {
  self.latent_model.recoveries()
}

///|
pub fn[P] ConstantLossModel::conditionalRecovery(
  self : Self[P],
  date : @time.Date,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.latent_model.conditionalRecovery(date, name, market_factors)
}

///|
pub fn[P] ConstantLossModel::conditional_recovery_probability(
  self : Self[P],
  probability : Double,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.latent_model.conditional_recovery_probability(
    probability, name, market_factors,
  )
}

///|
pub fn[P] ConstantLossModel::conditionalRecoveryInvP(
  self : Self[P],
  inverse_probability : Double,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.latent_model.conditionalRecoveryInvP(
    inverse_probability, name, market_factors,
  )
}

///|
pub fn[P] ConstantLossModel::conditional_recovery_at_latent_sample(
  self : Self[P],
  sample : Double,
  name : Int32,
  date : @time.Date,
) -> Double raise @base.QlError {
  self.latent_model.conditional_recovery_at_latent_sample(sample, name, date)
}

///|
pub fn[P] ConstantLossModel::expectedRecovery(
  self : Self[P],
  date : @time.Date,
  name : Int32,
  key : DefaultProbKey,
) -> Double raise @base.QlError {
  self.latent_model.expectedRecovery(date, name, key)
}

///|
pub fn[P : @experimental_math.LatentCopula] ConstantLossModel::resetBasket(
  self : Self[P],
  basket : Basket,
) -> Unit raise @base.QlError {
  self.latent_model.resetBasket(basket)
}

///|
pub fn[P : @experimental_math.LatentCopula] ConstantLossModel::probOfDefault(
  self : Self[P],
  name : Int32,
  date : @time.Date,
) -> Double raise @base.QlError {
  self.latent_model.probOfDefault(name, date)
}

///|
pub fn[P : @experimental_math.LatentCopula] ConstantLossModel::conditionalDefaultProbability(
  self : Self[P],
  probability : Double,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.latent_model.conditionalDefaultProbability(
    probability, name, market_factors,
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] ConstantLossModel::conditionalDefaultProbabilityInvP(
  self : Self[P],
  inverse_probability : Double,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.latent_model.conditionalDefaultProbabilityInvP(
    inverse_probability, name, market_factors,
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] ConstantLossModel::new(
  factor_weights : ArrayView[Array[Double]],
  recoveries : ArrayView[Double],
  integration_type : @experimental_math.LatentModelIntegrationType,
  copula : P,
) -> Self[P] raise @base.QlError {
  {
    latent_model: ConstantLossLatentmodel::new(
      factor_weights, recoveries, integration_type, copula,
    ),
    loss_base: DefaultLossModelBase::new(),
  }
}

///|
pub fn[P : @experimental_math.LatentCopula] ConstantLossModel::from_market_factor(
  market_correlation : @observe.Handle[&@quotes.Quote],
  recoveries : ArrayView[Double],
  integration_type : @experimental_math.LatentModelIntegrationType,
  variables : Int32,
  copula : P,
) -> Self[P] raise @base.QlError {
  {
    latent_model: ConstantLossLatentmodel::from_market_factor(
      market_correlation, recoveries, integration_type, variables, copula,
    ),
    loss_base: DefaultLossModelBase::new(),
  }
}

///|
pub impl[P : @experimental_math.LatentCopula] @observe.Observable for ConstantLossModel[
  P,
] with fn node(self) {
  @observe.Observable::node(self.latent_model)
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for ConstantLossModel[
  P,
] with fn base(self) {
  @experimental_math.LatentModelBehavior::base(self.latent_model)
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for ConstantLossModel[
  P,
] with fn copula(self) raise @base.QlError {
  @experimental_math.LatentModelBehavior::copula(self.latent_model)
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for ConstantLossModel[
  P,
] with fn integration(self) raise @base.QlError {
  @experimental_math.LatentModelBehavior::integration(self.latent_model)
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for ConstantLossModel[
  P,
] with fn update(self) raise @base.QlError {
  @experimental_math.LatentModelBehavior::update(self.latent_model)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for ConstantLossModel[
  P,
] with fn default_loss_model_base(self) {
  self.loss_base
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for ConstantLossModel[
  P,
] with fn reset_model(self) raise @base.QlError {
  let basket = self.loss_base.basket()
  self.resetBasket(basket)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for ConstantLossModel[
  P,
] with fn defaultCorrelation(self, date, first, second) raise @base.QlError {
  self.latent_model.default_model.defaultCorrelation(date, first, second)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for ConstantLossModel[
  P,
] with fn probAtLeastNEvents(self, n, date) raise @base.QlError {
  self.latent_model.default_model.probAtLeastNEvents(n, date)
}

///|
pub impl[P : @experimental_math.LatentCopula] DefaultLossModel for ConstantLossModel[
  P,
] with fn expectedRecovery(self, date, name, key) raise @base.QlError {
  self.expectedRecovery(date, name, key)
}
