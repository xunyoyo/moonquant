// Ported from QuantLib v1.44 ql/experimental/math/latentmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2014 Jose Aparicio

///|
pub(all) enum LatentModelIntegrationType {
  GaussianQuadrature
  Trapezoid
}

///|
pub(open) trait LMIntegration {
  fn integrate(Self, (Array[Double]) -> Double raise) -> Double raise @base.QlError
  fn integrate_v(Self, (Array[Double]) -> Array[Double] raise) -> Array[Double] raise @base.QlError = _
}

///|
impl LMIntegration with fn integrate_v(_self, _f) {
  @base.ql_fail("No vector integration provided")
}

///|
pub struct IntegrationBase {
  scalar_integral : ((Array[Double]) -> Double raise) -> Double raise
  vector_integral : (((Array[Double]) -> Array[Double] raise) -> Array[Double] raise)?
}

///|
pub fn IntegrationBase::gaussian_quadrature(
  dimension : Int32,
  order : Int32,
) -> IntegrationBase raise @base.QlError {
  let integrator = GaussianQuadMultidimIntegrator::new(dimension, order)
  IntegrationBase::new(f => integrator.integrate(f), vector_integral=f => {
    integrator.integrate_vector(f)
  })
}

///|
pub fn IntegrationBase::multidim_integral(
  integrators : ArrayView[&@integrals.Integrator],
  lower : Double,
  upper : Double,
) -> IntegrationBase raise @base.QlError {
  let dimensions = integrators.to_owned()
  let dimension = dimensions.length()
  @base.ql_require(
    dimension > 0,
    "MultidimIntegral requires at least one dimension",
  )
  IntegrationBase::new(f => {
    let point = Array::make(dimension, 0.0)
    fn integrate_level(
      depth : Int32,
      point : Array[Double],
      integrators : Array[&@integrals.Integrator],
      lower : Double,
      upper : Double,
      f : (Array[Double]) -> Double raise,
    ) -> Double raise {
      if depth == 0 {
        return f(point.copy())
      }
      let index = depth - 1
      @integrals.Integrator::integrate(
        integrators[index],
        x => {
          point[index] = x
          integrate_level(index, point, integrators, lower, upper, f)
        },
        lower,
        upper,
      )
    }
    integrate_level(dimension, point, dimensions, lower, upper, f)
  })
}

///|
pub fn IntegrationBase::new(
  scalar_integral : ((Array[Double]) -> Double raise) -> Double raise,
  vector_integral? : ((Array[Double]) -> Array[Double] raise) -> Array[Double] raise,
) -> IntegrationBase {
  { scalar_integral, vector_integral, }
}

///|
pub fn IntegrationBase::integrate(
  self : IntegrationBase,
  f : (Array[Double]) -> Double raise,
) -> Double raise {
  (self.scalar_integral)(f)
}

///|
pub fn IntegrationBase::integrate_v(
  self : IntegrationBase,
  f : (Array[Double]) -> Array[Double] raise,
) -> Array[Double] raise {
  match self.vector_integral {
    Some(integrate) => integrate(f)
    None => @base.ql_fail("No vector integration provided")
  }
}

///|
pub impl LMIntegration for IntegrationBase with fn integrate(self, f) {
  @base.ql_wrap(() => (self.scalar_integral)(f))
}

///|
pub impl LMIntegration for IntegrationBase with fn integrate_v(self, f) {
  @base.ql_wrap(() => self.integrate_v(f))
}

///|
pub(open) trait LatentCopulaView {
  fn num_factors(Self) -> Int32
  fn cumulative_y(Self, Double, Int32) -> Double raise @base.QlError
  fn cumulative_z(Self, Double) -> Double raise @base.QlError
  fn density(Self, ArrayView[Double]) -> Double raise @base.QlError
  fn inverse_cumulative_density(Self, Double, Int32) -> Double raise @base.QlError
  fn inverse_cumulative_y(Self, Double, Int32) -> Double raise @base.QlError
  fn inverse_cumulative_z(Self, Double) -> Double raise @base.QlError
  fn all_factor_cumul_inverter(Self, ArrayView[Double]) -> Array[Double] raise @base.QlError
}

///|
pub(open) trait LatentCopula: LatentCopulaView {
  fn with_factor_weights(Self, ArrayView[Array[Double]]) -> Self raise @base.QlError
}

///|
pub impl LatentCopulaView for GaussianCopulaPolicy with fn cumulative_y(
  self,
  value,
  variable,
) raise @base.QlError {
  GaussianCopulaPolicy::cumulative_y(self, value, variable)
}

///|
pub impl LatentCopulaView for GaussianCopulaPolicy with fn num_factors(self) {
  GaussianCopulaPolicy::num_factors(self)
}

///|
pub impl LatentCopulaView for GaussianCopulaPolicy with fn cumulative_z(
  self,
  value,
) raise @base.QlError {
  GaussianCopulaPolicy::cumulative_z(self, value)
}

///|
pub impl LatentCopulaView for GaussianCopulaPolicy with fn density(self, values) raise @base.QlError {
  GaussianCopulaPolicy::density(self, values)
}

///|
pub impl LatentCopulaView for GaussianCopulaPolicy with fn inverse_cumulative_density(
  self,
  probability,
  factor,
) raise @base.QlError {
  GaussianCopulaPolicy::inverse_cumulative_density(self, probability, factor)
}

///|
pub impl LatentCopulaView for GaussianCopulaPolicy with fn inverse_cumulative_y(
  self,
  probability,
  variable,
) raise @base.QlError {
  GaussianCopulaPolicy::inverse_cumulative_y(self, probability, variable)
}

///|
pub impl LatentCopulaView for GaussianCopulaPolicy with fn inverse_cumulative_z(
  self,
  probability,
) raise @base.QlError {
  GaussianCopulaPolicy::inverse_cumulative_z(self, probability)
}

///|
pub impl LatentCopulaView for GaussianCopulaPolicy with fn all_factor_cumul_inverter(
  self,
  probabilities,
) raise @base.QlError {
  GaussianCopulaPolicy::all_factor_cumul_inverter(self, probabilities)
}

///|
pub impl LatentCopula for GaussianCopulaPolicy with fn with_factor_weights(
  self,
  weights,
) raise @base.QlError {
  GaussianCopulaPolicy::new(
    factor_weights=weights,
    init_traits=self.get_init_traits(),
  )
}

///|
pub impl LatentCopulaView for TCopulaPolicy with fn cumulative_y(
  self,
  value,
  variable,
) raise @base.QlError {
  TCopulaPolicy::cumulative_y(self, value, variable)
}

///|
pub impl LatentCopulaView for TCopulaPolicy with fn num_factors(self) {
  TCopulaPolicy::num_factors(self)
}

///|
pub impl LatentCopulaView for TCopulaPolicy with fn cumulative_z(self, value) raise @base.QlError {
  TCopulaPolicy::cumulative_z(self, value)
}

///|
pub impl LatentCopulaView for TCopulaPolicy with fn density(self, values) raise @base.QlError {
  TCopulaPolicy::density(self, values)
}

///|
pub impl LatentCopulaView for TCopulaPolicy with fn inverse_cumulative_density(
  self,
  probability,
  factor,
) raise @base.QlError {
  TCopulaPolicy::inverse_cumulative_density(self, probability, factor)
}

///|
pub impl LatentCopulaView for TCopulaPolicy with fn inverse_cumulative_y(
  self,
  probability,
  variable,
) raise @base.QlError {
  @base.ql_wrap(() => {
    TCopulaPolicy::inverse_cumulative_y(self, probability, variable)
  })
}

///|
pub impl LatentCopulaView for TCopulaPolicy with fn inverse_cumulative_z(
  self,
  probability,
) raise @base.QlError {
  TCopulaPolicy::inverse_cumulative_z(self, probability)
}

///|
pub impl LatentCopulaView for TCopulaPolicy with fn all_factor_cumul_inverter(
  self,
  probabilities,
) raise @base.QlError {
  TCopulaPolicy::all_factor_cumul_inverter(self, probabilities)
}

///|
pub impl LatentCopula for TCopulaPolicy with fn with_factor_weights(
  self,
  weights,
) raise @base.QlError {
  TCopulaPolicy::new(factor_weights=weights, init_traits=self.get_init_traits())
}

///|
pub struct LatentModelBase {
  mut factor_weights : Array[Array[Double]]
  mut idiosync_factors : Array[Double]
  n_factors : Int32
  n_variables : Int32
  mut integration : &LMIntegration?
}

///|
/// C++ protected IntegrationFactory::createLMIntegration equivalent.
pub fn LatentModelBase::create_lm_integration(
  _self : LatentModelBase,
  dimension : Int32,
  integration_type? : LatentModelIntegrationType,
) -> IntegrationBase raise @base.QlError {
  let kind = integration_type.unwrap_or(GaussianQuadrature)
  match kind {
    GaussianQuadrature => {
      let integrator = GaussianQuadMultidimIntegrator::new(dimension, 25)
      IntegrationBase::new(f => integrator.integrate(f), vector_integral=f => {
        integrator.integrate_vector(f)
      })
    }
    Trapezoid => {
      @base.ql_require(dimension > 0, "Integration dimension must be positive")
      let integrators : Array[&@integrals.Integrator] = []
      for _ in 0..<dimension {
        integrators.push(
          @integrals.TrapezoidIntegral::new(
            1.0e-4,
            20,
            @integrals.Default::new(),
          ),
        )
      }
      IntegrationBase::new(f => {
        let point = Array::make(dimension, 0.0)
        fn integrate_level(
          depth : Int32,
          point : Array[Double],
          integrators : Array[&@integrals.Integrator],
          f : (Array[Double]) -> Double raise,
        ) -> Double raise {
          if depth == 0 {
            return f(point.copy())
          }
          let index = depth - 1
          @integrals.Integrator::integrate(
            integrators[index],
            value => {
              point[index] = value
              integrate_level(index, point, integrators, f)
            },
            -35.0,
            35.0,
          )
        }
        integrate_level(dimension, point, integrators, f)
      })
    }
  }
}

///|
pub fn LatentModelBase::new(
  factor_weights : ArrayView[Array[Double]],
) -> LatentModelBase raise @base.QlError {
  @base.ql_require(
    !factor_weights.is_empty(),
    "Latent model requires at least one variable",
  )
  let weights : Array[Array[Double]] = []
  for row in factor_weights {
    weights.push(row.copy())
  }
  let n_factors = weights[0].length()
  let idiosync_factors : Array[Double] = []
  for i, row in weights {
    @base.ql_require(
      row.length() == n_factors,
      "Name " + i.to_string() + " provides a different number of factors",
    )
    let mut sum = 0.0
    for factor in row {
      sum += factor * factor
    }
    idiosync_factors.push((1.0 - sum).sqrt())
  }
  {
    factor_weights: weights,
    idiosync_factors,
    n_factors,
    n_variables: weights.length(),
    integration: None,
  }
}

///|
pub(open) trait LatentModelBehavior: @observe.Observable {
  fn base(Self) -> LatentModelBase
  fn copula(Self) -> &LatentCopulaView raise @base.QlError
  fn integration(Self) -> &LMIntegration raise @base.QlError = _
  fn update(Self) -> Unit raise @base.QlError
  fn integrated_expected_value(Self, (Array[Double]) -> Double raise) -> Double raise = _
  fn integrated_expected_value_v(Self, (Array[Double]) -> Array[Double] raise) -> Array[
    Double,
  ] raise = _
}

///|
impl LatentModelBehavior with fn integration(self) raise @base.QlError {
  self.base().integration.unwrap_or_else(() => {
    @base.ql_fail("Integration non implemented in Latent model.")
  })
}

///|
impl LatentModelBehavior with fn integrated_expected_value(self, f) raise {
  let integration = LatentModelBehavior::integration(self)
  let copula = LatentModelBehavior::copula(self)
  integration.integrate(x => copula.density(x) * f(x.copy()))
}

///|
impl LatentModelBehavior with fn integrated_expected_value_v(self, f) raise {
  let integration = LatentModelBehavior::integration(self)
  let copula = LatentModelBehavior::copula(self)
  integration.integrate_v(x => multiply_v(copula.density(x), f(x.copy())))
}

///|
pub struct LatentModel[P] {
  base : LatentModelBase
  mut copula : P
  mut market_factor : @observe.Handle[&@quotes.Quote]?
  mut market_revision : UInt64
  node : @observe.Node
}

///|
pub struct FactorSampler[R, P] {
  sequence_generator : R
  sample : @randomnumbers.Sample[Array[Double]]
  copula : P
  direct_sample : Bool
}

///|
pub struct GaussianSequenceGenerator[R] {
  rng : @distribution_generators.BoxMullerGaussianRng[R]
  dimension : Int32
}

///|
pub fn[R : @randomnumbers.UniformRng] GaussianSequenceGenerator::new(
  dimension : Int32,
  make_rng : (UInt64) -> R,
  seed~ : UInt64 = 0,
) -> GaussianSequenceGenerator[R] raise @base.QlError {
  @base.ql_require(dimension > 0, "dimensionality must be greater than 0")
  {
    rng: @distribution_generators.BoxMullerGaussianRng::new(make_rng(seed)),
    dimension,
  }
}

///|
pub fn[R] GaussianSequenceGenerator::dimension(
  self : GaussianSequenceGenerator[R],
) -> Int32 {
  self.dimension
}

///|
pub fn[R : @randomnumbers.UniformRng] GaussianSequenceGenerator::generate_sequence(
  self : GaussianSequenceGenerator[R],
) -> @randomnumbers.Sample[Array[Double]] {
  let values = Array::make(self.dimension, 0.0)
  for i in 0..<self.dimension {
    values[i] = @distribution_generators.BoxMullerGaussianRng::next(self.rng).value
  }
  @randomnumbers.Sample::new(values, 1.0)
}

///|
pub impl[R : @randomnumbers.UniformRng] @randomnumbers.UniformRsg for GaussianSequenceGenerator[
  R,
] with fn dimension(self) {
  self.dimension
}

///|
pub impl[R : @randomnumbers.UniformRng] @randomnumbers.UniformRsg for GaussianSequenceGenerator[
  R,
] with fn next_sequence(self) {
  self.generate_sequence()
}

///|
pub fn[R : @randomnumbers.UniformRsg, P : LatentCopula] FactorSampler::from_sequence_generator(
  sequence_generator : R,
  copula : P,
) -> FactorSampler[R, P] {
  let dimension = sequence_generator.dimension()
  {
    sequence_generator,
    sample: @randomnumbers.Sample::new(Array::make(dimension, 0.0), 1.0),
    copula,
    direct_sample: false,
  }
}

///|
pub fn[P : LatentCopula] FactorSampler::from_seed(
  copula : P,
  seed~ : UInt64 = 0,
) -> FactorSampler[
  @randomnumbers.RandomSequenceGenerator[
    @randomnumbers.MersenneTwisterUniformRng,
  ],
  P,
] {
  let dimension = LatentCopulaView::num_factors(copula)
  FactorSampler::from_sequence_generator(
    @randomnumbers.RandomSequenceGenerator::from_seed(dimension, seed~),
    copula,
  )
}

///|
pub fn[R : @randomnumbers.UniformRsg, P : LatentCopula] FactorSampler::new(
  copula : P,
  make_sequence_generator : (Int32, UInt64) -> R raise @base.QlError,
  seed~ : UInt64 = 0,
) -> FactorSampler[R, P] raise @base.QlError {
  let generator = make_sequence_generator(
    LatentCopulaView::num_factors(copula),
    seed,
  )
  FactorSampler::from_sequence_generator(generator, copula)
}

///|
pub fn[R : @randomnumbers.UniformRng] FactorSampler::gaussian_from_seed(
  copula : GaussianCopulaPolicy,
  make_rng : (UInt64) -> R,
  seed~ : UInt64 = 0,
) -> FactorSampler[GaussianSequenceGenerator[R], GaussianCopulaPolicy] raise @base.QlError {
  let generator = GaussianSequenceGenerator::new(
    copula.num_factors(),
    make_rng,
    seed~,
  )
  {
    sequence_generator: generator,
    sample: @randomnumbers.Sample::new(
      Array::make(generator.dimension(), 0.0),
      1.0,
    ),
    copula,
    direct_sample: true,
  }
}

///|
pub struct StudentFactorSampler[R] {
  sequence : @randomnumbers.Sample[Array[Double]]
  generators : Array[PolarStudentTRng[R]]
}

///|
pub fn[R] StudentFactorSampler::new(
  copula : TCopulaPolicy,
  make_rng : (UInt64) -> R,
  copy_rng : (R) -> R,
  seed~ : UInt64 = 0,
) -> StudentFactorSampler[R] raise @base.QlError {
  let shared_rng = make_rng(seed)
  let variances = copula.variance_factors()
  let generators : Array[PolarStudentTRng[R]] = []
  for variance in variances {
    let degrees = 2.0 / (1.0 - variance * variance)
    generators.push(PolarStudentTRng::new(degrees, copy_rng(shared_rng)))
  }
  let output_dimension = LatentCopulaView::num_factors(copula)
  {
    sequence: @randomnumbers.Sample::new(
      Array::make(output_dimension, 0.0),
      1.0,
    ),
    generators,
  }
}

///|
pub fn[R : @randomnumbers.UniformRng] StudentFactorSampler::next_sequence(
  self : StudentFactorSampler[R],
) -> @randomnumbers.Sample[Array[Double]] {
  let systemic_and_first_idiosyncratic = self.generators.length()
  for i in 0..<systemic_and_first_idiosyncratic {
    self.sequence.value[i] = self.generators[i].next().value
  }
  for i in systemic_and_first_idiosyncratic..<self.sequence.value.length() {
    self.sequence.value[i] = self.generators[self.generators.length() - 1].next().value
  }
  self.sequence
}

///|
pub fn[R : @randomnumbers.UniformRsg, P : LatentCopula] FactorSampler::next_sequence(
  self : FactorSampler[R, P],
) -> @randomnumbers.Sample[Array[Double]] raise @base.QlError {
  let uniforms = self.sequence_generator.next_sequence()
  self.sample.value = if self.direct_sample {
    uniforms.value.copy()
  } else {
    self.copula.all_factor_cumul_inverter(uniforms.value)
  }
  self.sample
}

///|
pub fn[P : LatentCopula] LatentModel::new(
  factor_weights : ArrayView[Array[Double]],
  copula : P,
) -> LatentModel[P] raise @base.QlError {
  let base = LatentModelBase::new(factor_weights)
  let coherent_copula = copula.with_factor_weights(base.factor_weights)
  {
    base,
    copula: coherent_copula,
    market_factor: None,
    market_revision: 0UL,
    node: @observe.Node::new(),
  }
}

///|
pub fn[P : LatentCopula] LatentModel::new_single_factor(
  factor_weights : ArrayView[Double],
  copula : P,
) -> LatentModel[P] raise @base.QlError {
  let rows : Array[Array[Double]] = []
  for weight in factor_weights {
    rows.push([weight])
  }
  LatentModel::new(rows, copula)
}

///|
pub fn[P : LatentCopula] LatentModel::new_equal_factor(
  factor_weight : Double,
  variables : Int32,
  copula : P,
) -> LatentModel[P] raise @base.QlError {
  let factor_weights : Array[Array[Double]] = []
  for _ in 0..<variables {
    factor_weights.push([factor_weight])
  }
  LatentModel::new(factor_weights, copula)
}

///|
pub fn[P : LatentCopula] LatentModel::from_market_factor(
  market_factor : @observe.Handle[&@quotes.Quote],
  variables : Int32,
  copula : P,
) -> LatentModel[P] raise @base.QlError {
  let correlation = @quotes.Quote::value(market_factor.get())
  let factor_weight = correlation.sqrt()
  let factor_weights : Array[Array[Double]] = []
  for _ in 0..<variables {
    factor_weights.push([factor_weight])
  }
  let adjusted_copula = copula.with_factor_weights(factor_weights)
  let model = LatentModel::new(factor_weights, adjusted_copula)
  model.base.idiosync_factors = Array::make(
    variables,
    (1.0 - correlation).sqrt(),
  )
  model.market_factor = Some(market_factor)
  model.market_revision = @observe.Observable::node(market_factor).verify()
  model.node.register_with(@observe.Observable::node(market_factor))
  model
}

///|
pub fn[P : LatentCopula] LatentModel::set_integration(
  self : LatentModel[P],
  integration : &LMIntegration,
) -> Unit {
  self.base.integration = Some(integration)
}

///|
fn[P : LatentCopula] LatentModel::refresh_if_market_changed(
  self : LatentModel[P],
) -> Unit raise @base.QlError {
  match self.market_factor {
    Some(handle) => {
      let revision = @observe.Observable::node(handle).verify()
      if revision != self.market_revision {
        self.update()
      }
    }
    None => ()
  }
}

///|
pub fn[P : LatentCopula] LatentModel::size(self : LatentModel[P]) -> Int32 {
  self.base.n_variables
}

///|
pub fn[P : LatentCopula] LatentModel::num_factors(
  self : LatentModel[P],
) -> Int32 {
  self.base.n_factors
}

///|
pub fn[P : LatentCopula] LatentModel::num_total_factors(
  self : LatentModel[P],
) -> Int32 {
  self.base.n_variables + self.base.n_factors
}

///|
pub fn[P : LatentCopula] LatentModel::cumulative_y(
  self : LatentModel[P],
  value : Double,
  variable : Int32,
) -> Double raise {
  self.refresh_if_market_changed()
  self.copula.cumulative_y(value, variable)
}

///|
pub fn[P : LatentCopula] LatentModel::cumulative_z(
  self : LatentModel[P],
  value : Double,
) -> Double raise {
  self.refresh_if_market_changed()
  self.copula.cumulative_z(value)
}

///|
pub fn[P : LatentCopula] LatentModel::density(
  self : LatentModel[P],
  factors : ArrayView[Double],
) -> Double raise @base.QlError {
  self.refresh_if_market_changed()
  @base.ql_require(
    factors.length() == self.base.n_factors,
    "Factor size must match that of model.",
  )
  self.copula.density(factors)
}

///|
pub fn[P : LatentCopula] LatentModel::inverse_cumulative_density(
  self : LatentModel[P],
  probability : Double,
  factor : Int32,
) -> Double raise {
  self.refresh_if_market_changed()
  self.copula.inverse_cumulative_density(probability, factor)
}

///|
pub fn[P : LatentCopula] LatentModel::inverse_cumulative_y(
  self : LatentModel[P],
  probability : Double,
  variable : Int32,
) -> Double raise {
  self.refresh_if_market_changed()
  self.copula.inverse_cumulative_y(probability, variable)
}

///|
pub fn[P : LatentCopula] LatentModel::inverse_cumulative_z(
  self : LatentModel[P],
  probability : Double,
) -> Double raise {
  self.refresh_if_market_changed()
  self.copula.inverse_cumulative_z(probability)
}

///|
pub fn[P : LatentCopula] LatentModel::all_factor_cumul_inverter(
  self : LatentModel[P],
  probabilities : ArrayView[Double],
) -> Array[Double] raise {
  self.refresh_if_market_changed()
  self.copula.all_factor_cumul_inverter(probabilities)
}

///|
pub fn[P : LatentCopula] LatentModel::latent_var_value(
  self : LatentModel[P],
  all_factors : ArrayView[Double],
  variable : Int32,
) -> Double raise {
  self.refresh_if_market_changed()
  let mut value = all_factors[self.base.n_factors + variable] *
    self.base.idiosync_factors[variable]
  for factor in 0..<self.base.n_factors {
    value += self.base.factor_weights[variable][factor] * all_factors[factor]
  }
  value
}

///|
pub fn[P : LatentCopula] LatentModel::factor_weights(
  self : LatentModel[P],
) -> Array[Array[Double]] raise {
  self.refresh_if_market_changed()
  let result : Array[Array[Double]] = []
  for row in self.base.factor_weights {
    result.push(row.copy())
  }
  result
}

///|
pub fn[P : LatentCopula] LatentModel::idiosync_fctrs(
  self : LatentModel[P],
) -> Array[Double] raise {
  self.refresh_if_market_changed()
  self.base.idiosync_factors.copy()
}

///|
pub fn[P : LatentCopula] LatentModel::latent_variable_correl(
  self : LatentModel[P],
  first : Int32,
  second : Int32,
) -> Double raise {
  self.refresh_if_market_changed()
  let mut correlation = if first == second {
    self.base.idiosync_factors[first] * self.base.idiosync_factors[first]
  } else {
    0.0
  }
  for factor in 0..<self.base.n_factors {
    correlation += self.base.factor_weights[first][factor] *
      self.base.factor_weights[second][factor]
  }
  correlation
}

///|
pub fn[P : LatentCopula] LatentModel::integrated_expected_value(
  self : LatentModel[P],
  f : (Array[Double]) -> Double raise,
) -> Double raise {
  self.refresh_if_market_changed()
  LatentModelBehavior::integrated_expected_value(self, f)
}

///|
pub fn[P : LatentCopula] LatentModel::integrated_expected_value_v(
  self : LatentModel[P],
  f : (Array[Double]) -> Array[Double] raise,
) -> Array[Double] raise {
  self.refresh_if_market_changed()
  LatentModelBehavior::integrated_expected_value_v(self, f)
}

///|
pub fn[P : LatentCopula] LatentModel::update(
  self : LatentModel[P],
) -> Unit raise @base.QlError {
  match self.market_factor {
    Some(handle) => {
      let correlation = @quotes.Quote::value(handle.get())
      let factor_weight = correlation.sqrt()
      let weights : Array[Array[Double]] = []
      for _ in 0..<self.base.n_variables {
        weights.push([factor_weight])
      }
      self.base.factor_weights = weights
      self.base.idiosync_factors = Array::make(
        self.base.n_variables,
        (1.0 - correlation).sqrt(),
      )
      self.copula = self.copula.with_factor_weights(weights)
      self.node.touch()
      self.market_revision = @observe.Observable::node(handle).verify()
    }
    None => @base.ql_fail("empty Handle cannot be dereferenced")
  }
}

///|
pub impl[P : LatentCopula] LatentModelBehavior for LatentModel[P] with fn base(
  self,
) {
  self.base
}

///|
pub impl[P : LatentCopula] LatentModelBehavior for LatentModel[P] with fn copula(
  self,
) raise @base.QlError {
  self.refresh_if_market_changed()
  self.copula
}

///|
pub impl[P : LatentCopula] LatentModelBehavior for LatentModel[P] with fn integration(
  self,
) raise @base.QlError {
  self.refresh_if_market_changed()
  self.base.integration.unwrap_or_else(() => {
    @base.ql_fail("Integration non implemented in Latent model.")
  })
}

///|
pub impl[P : LatentCopula] LatentModelBehavior for LatentModel[P] with fn update(
  self,
) raise @base.QlError {
  self.update()
}

///|
pub impl[P : LatentCopula] @observe.Observable for LatentModel[P] with fn node(
  self,
) {
  self.node
}

///|
pub fn multiply_v(value : Double, vector : Array[Double]) -> Array[Double] {
  let result = vector.copy()
  for i in 0..<result.length() {
    result[i] *= value
  }
  result
}
