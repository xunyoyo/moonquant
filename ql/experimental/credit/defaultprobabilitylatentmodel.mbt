// Ported from QuantLib v1.44 ql/experimental/credit/defaultprobabilitylatentmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
/// Joint default probabilities for a basket under a latent copula.
pub struct DefaultLatentModel[P] {
  priv latent : @experimental_math.LatentModel[P]
  priv mut basket_ : Basket?
}

///|
pub type GaussianDefProbLM = DefaultLatentModel[
  @experimental_math.GaussianCopulaPolicy,
]

///|
pub type TDefProbLM = DefaultLatentModel[@experimental_math.TCopulaPolicy]

///|
/// Construct a Gaussian model with the policy's default initialization.
pub fn DefaultLatentModel::new_gaussian(
  factor_weights : ArrayView[Array[Double]],
  integration_type : @experimental_math.LatentModelIntegrationType,
) -> GaussianDefProbLM raise @base.QlError {
  DefaultLatentModel::new(
    factor_weights,
    integration_type,
    @experimental_math.GaussianCopulaPolicy::new(),
  )
}

///|
/// Construct a Gaussian model from a market correlation using default initialization.
pub fn DefaultLatentModel::from_gaussian_market_factor(
  market_correlation : @observe.Handle[&@quotes.Quote],
  variables : Int32,
  integration_type : @experimental_math.LatentModelIntegrationType,
) -> GaussianDefProbLM raise @base.QlError {
  DefaultLatentModel::from_market_factor(
    market_correlation,
    variables,
    integration_type,
    @experimental_math.GaussianCopulaPolicy::new(),
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::new(
  factor_weights : ArrayView[Array[Double]],
  integration_type : @experimental_math.LatentModelIntegrationType,
  copula : P,
) -> Self[P] raise @base.QlError {
  let latent = @experimental_math.LatentModel::new(factor_weights, copula)
  DefaultLatentModel::with_integration(latent, integration_type)
}

///|
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::from_market_factor(
  market_correlation : @observe.Handle[&@quotes.Quote],
  variables : Int32,
  integration_type : @experimental_math.LatentModelIntegrationType,
  copula : P,
) -> Self[P] raise @base.QlError {
  let latent = @experimental_math.LatentModel::from_market_factor(
    market_correlation, variables, copula,
  )
  DefaultLatentModel::with_integration(latent, integration_type)
}

///|
fn[P : @experimental_math.LatentCopula] DefaultLatentModel::with_integration(
  latent : @experimental_math.LatentModel[P],
  integration_type : @experimental_math.LatentModelIntegrationType,
) -> Self[P] raise @base.QlError {
  let integration = latent.base.create_lm_integration(
    latent.num_factors(),
    integration_type~,
  )
  latent.set_integration(integration)
  { latent, basket_: None, }
}

///|
/// Access to the inherited latent-model operations.
pub fn[P] DefaultLatentModel::latent_model(
  self : Self[P],
) -> @experimental_math.LatentModel[P] {
  self.latent
}

///|
pub impl[P : @experimental_math.LatentCopula] @observe.Observable for DefaultLatentModel[
  P,
] with fn node(self) {
  @observe.Observable::node(self.latent)
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for DefaultLatentModel[
  P,
] with fn base(self) {
  self.latent.base
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for DefaultLatentModel[
  P,
] with fn copula(self) raise @base.QlError {
  @experimental_math.LatentModelBehavior::copula(self.latent)
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for DefaultLatentModel[
  P,
] with fn integration(self) raise @base.QlError {
  @experimental_math.LatentModelBehavior::integration(self.latent)
}

///|
pub impl[P : @experimental_math.LatentCopula] @experimental_math.LatentModelBehavior for DefaultLatentModel[
  P,
] with fn update(self) raise @base.QlError {
  if self.basket_ is Some(basket) {
    @observe.Observable::node(basket).touch()
  }
  self.latent.update()
}

///|
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::inverse_cumulative_y(
  self : Self[P],
  probability : Double,
  name : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(
    name >= 0 && name < self.latent.size(),
    "Default latent model name index out of range.",
  )
  @experimental_math.LatentModelBehavior::copula(self.latent).inverse_cumulative_y(
    probability, name,
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::cumulative_z(
  self : Self[P],
  z : Double,
) -> Double raise @base.QlError {
  @experimental_math.LatentModelBehavior::copula(self.latent).cumulative_z(z)
}

///|
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::integrated_expected_value(
  self : Self[P],
  f : (Array[Double]) -> Double raise,
) -> Double raise {
  self.integrate_default_expectation(self, f)
}

///|
// QuantLib's scalar expectation uses the stored copula and dispatches through
// integration() to select the integrator.
fn[P : @experimental_math.LatentCopula] DefaultLatentModel::integrate_default_expectation(
  self : Self[P],
  model : &@experimental_math.LatentModelBehavior,
  f : (Array[Double]) -> Double raise,
) -> Double raise {
  let integration = @experimental_math.LatentModelBehavior::integration(model)
  let copula = @experimental_math.LatentModelBehavior::copula(self.latent)
  @experimental_math.LMIntegration::integrate(integration, factors => {
    copula.density(factors) * f(factors.copy())
  })
}

///|
/// Access to the C++ protected basket_.
pub fn[P] DefaultLatentModel::basket(
  self : Self[P],
) -> Basket raise @base.QlError {
  @base.ql_require(self.basket_ is Some(_), "No portfolio basket set.")
  self.basket_.unwrap()
}

///|
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::resetBasket(
  self : Self[P],
  basket : Basket,
) -> Unit raise @base.QlError {
  let model_node = @observe.Observable::node(self)
  // Mirror the C++ observer notification through a revision dependency.
  @observe.Observable::node(basket).register_with(model_node)
  if self.basket_ is Some(previous) {
    if !physical_equal(previous, basket) {
      ignore(@observe.Observable::node(previous).unregister_with(model_node))
    }
  }
  // v1.44 installs the new basket before checking the size.
  self.basket_ = Some(basket)
  @base.ql_require(
    basket.size() == self.latent.size(),
    "Incompatible new basket and model sizes.",
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::conditionalDefaultProbability(
  self : Self[P],
  probability : Double,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  if probability < 1.0e-10 {
    return 0.0
  }
  self.conditionalDefaultProbabilityInvP(
    self.inverse_cumulative_y(probability, name),
    name,
    market_factors,
  )
}

///|
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::conditionalDefaultProbabilityInvP(
  self : Self[P],
  inverse_probability : Double,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  @base.ql_require(
    name >= 0 && name < self.latent.size(),
    "Default latent model name index out of range.",
  )
  let copula = @experimental_math.LatentModelBehavior::copula(self.latent)
  let weights = self.latent.base.factor_weights[name]
  @base.ql_require(
    market_factors.length() >= weights.length(),
    "Too few market factors for the default latent model.",
  )
  let mut sum = 0.0
  for factor, weight in weights {
    sum += weight * market_factors[factor]
  }
  copula.cumulative_z(
    (inverse_probability - sum) / self.latent.base.idiosync_factors[name],
  )
}

///|
fn default_latent_probability(
  pool : Pool,
  names : ArrayView[String],
  keys : ArrayView[DefaultProbKey],
  name : Int32,
  date : @time.Date,
) -> Double raise @base.QlError {
  @base.ql_require(
    name >= 0 && name < names.length() && name < keys.length(),
    "Basket name index out of range in default latent model.",
  )
  let curve = pool.get(names[name]).defaultProbability(keys[name]).get()
  @credit_ts.DefaultProbabilityTermStructure::default_probability(curve, date)
}

///|
/// The date overload is protected in C++.
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::conditional_default_probability_at_date(
  self : Self[P],
  date : @time.Date,
  name : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  let basket = self.basket()
  let pool = basket.pool()
  let probability = default_latent_probability(
    pool,
    pool.names(),
    basket.defaultKeys(),
    name,
    date,
  )
  self.conditionalDefaultProbability(probability, name, market_factors)
}

///|
/// Conditional joint default product. Protected in C++.
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::cond_prob_product(
  self : Self[P],
  inverse_first : Double,
  inverse_second : Double,
  first : Int32,
  second : Int32,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.conditionalDefaultProbabilityInvP(inverse_first, first, market_factors) *
  self.conditionalDefaultProbabilityInvP(inverse_second, second, market_factors)
}

///|
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::probOfDefault(
  self : Self[P],
  name : Int32,
  date : @time.Date,
) -> Double raise @base.QlError {
  self.prob_of_default_base(self, name, date)
}

///|
/// Reuses the default probability formula with the current model's integration.
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::prob_of_default_base(
  self : Self[P],
  model : &@experimental_math.LatentModelBehavior,
  name : Int32,
  date : @time.Date,
) -> Double raise @base.QlError {
  let basket = self.basket()
  let pool = basket.pool()
  let probability = default_latent_probability(
    pool,
    pool.names(),
    basket.defaultKeys(),
    name,
    date,
  )
  if probability < 1.0e-10 {
    return 0.0
  }
  @base.ql_wrap(() => {
    self.integrate_default_expectation(model, factors => {
      self.conditionalDefaultProbabilityInvP(
        self.inverse_cumulative_y(probability, name),
        name,
        factors,
      )
    })
  })
}

///|
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::defaultCorrelation(
  self : Self[P],
  date : @time.Date,
  first : Int32,
  second : Int32,
) -> Double raise @base.QlError {
  self.default_correlation_base(self, date, first, second)
}

///|
/// Reuses the default correlation formula with the current model's integration.
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::default_correlation_base(
  self : Self[P],
  model : &@experimental_math.LatentModelBehavior,
  date : @time.Date,
  first : Int32,
  second : Int32,
) -> Double raise @base.QlError {
  let basket = self.basket()
  let pool = basket.pool()
  let names = pool.names()
  let keys = basket.defaultKeys()
  let p_first = default_latent_probability(pool, names, keys, first, date)
  let p_second = default_latent_probability(pool, names, keys, second, date)
  let independent = p_first * p_second
  let inv_first = self.inverse_cumulative_y(p_first, first)
  let inv_second = self.inverse_cumulative_y(p_second, second)
  let joint = if first == second {
    p_first
  } else {
    @base.ql_wrap(() => {
      self.integrate_default_expectation(model, factors => {
        self.cond_prob_product(inv_first, inv_second, first, second, factors)
      })
    })
  }
  (joint - independent) /
  (independent * (1.0 - p_first) * (1.0 - p_second)).sqrt()
}

///|
/// Conditional event count tail. Protected in C++.
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::conditional_prob_at_least_n_events(
  self : Self[P],
  n : Int32,
  date : @time.Date,
  market_factors : ArrayView[Double],
) -> Double raise @base.QlError {
  let basket = self.basket()
  let size = basket.size()
  @base.ql_require(n >= 0, "Number of default events must be nonnegative.")
  // v1.44 converts the number of configurations to BigNatural.
  @base.ql_require(size < 64, "Basket is too large for the default event mask.")
  let pool = basket.pool()
  let names = pool.names()
  let keys = basket.defaultKeys()
  let probabilities = []
  for i in 0..<size {
    let probability = default_latent_probability(pool, names, keys, i, date)
    probabilities.push(
      self.conditionalDefaultProbability(probability, i, market_factors),
    )
  }
  if n > size {
    return 0.0
  }
  let limit = 1UL << size
  let first_mask = (1UL << n) - 1UL
  let mut total = 0.0
  for mask = first_mask; mask < limit; mask = mask + 1UL {
    if mask.popcnt() >= n {
      let mut configuration = 1.0
      for index, probability in probabilities {
        configuration *= if ((mask >> index) & 1UL) == 1UL {
          probability
        } else {
          1.0 - probability
        }
      }
      total += configuration
    }
  }
  total
}

///|
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::probAtLeastNEvents(
  self : Self[P],
  n : Int32,
  date : @time.Date,
) -> Double raise @base.QlError {
  self.prob_at_least_n_events_base(self, n, date)
}

///|
/// Reuses the event count formula with the current model's integration.
pub fn[P : @experimental_math.LatentCopula] DefaultLatentModel::prob_at_least_n_events_base(
  self : Self[P],
  model : &@experimental_math.LatentModelBehavior,
  n : Int32,
  date : @time.Date,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => {
    self.integrate_default_expectation(model, factors => {
      self.conditional_prob_at_least_n_events(n, date, factors)
    })
  })
}
