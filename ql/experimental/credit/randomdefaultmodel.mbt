// Ported from QuantLib v1.44 ql/experimental/credit/randomdefaultmodel.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/randomdefaultmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2009 Jose Aparicio

///|
/// Shared state for random default models.
pub struct RandomDefaultModelBase {
  priv pool_ : Pool
  priv default_keys : Array[DefaultProbKey]
  priv node_ : @observe.Node
}

///|
pub fn RandomDefaultModelBase::new(
  pool : Pool,
  default_keys : ArrayView[DefaultProbKey],
) -> Self raise @base.QlError {
  @base.ql_require(
    default_keys.length() == pool.size(),
    "Incompatible pool and keys sizes.",
  )
  {
    pool_: pool,
    default_keys: default_keys.to_owned(),
    node_: @observe.Node::new(),
  }
}

///|
/// Access to the C++ protected pool_.
pub fn RandomDefaultModelBase::pool(self : Self) -> Pool {
  self.pool_
}

///|
/// Access to the C++ protected defaultKeys_.
pub fn RandomDefaultModelBase::default_keys(
  self : Self,
) -> Array[DefaultProbKey] {
  self.default_keys.copy()
}

///|
pub fn RandomDefaultModelBase::node(self : Self) -> @observe.Node {
  self.node_
}

///|
pub(open) trait RandomDefaultModel: @observe.Observable {
  fn random_default_model_base(Self) -> RandomDefaultModelBase
  fn next_sequence_impl(Self, Double) -> Unit raise @base.QlError
  fn reset(Self) -> Unit raise @base.QlError
  fn update(Self) -> Unit = _
}

///|
pub fn &RandomDefaultModel::nextSequence(
  self : &RandomDefaultModel,
  tmax~ : Double = @base.QL_MAX_REAL,
) -> Unit raise @base.QlError {
  RandomDefaultModel::next_sequence_impl(self, tmax)
}

///|
impl RandomDefaultModel with fn update(self) {
  @observe.Observable::node(self).touch()
}

///|
type GaussianDefaultSequence = @randomnumbers.InverseCumulativeRsg[
  @randomnumbers.RandomSequenceGenerator[
    @randomnumbers.MersenneTwisterUniformRng,
  ],
  &@randomnumbers.InverseCumulative,
]

///|
pub struct GaussianRandomDefaultModel {
  priv base_ : RandomDefaultModelBase
  priv copula : @observe.Handle[&OneFactorCopula]
  priv accuracy : Double
  priv seed : UInt64
  priv mut rsg : GaussianDefaultSequence
  priv normal : @distributions.CumulativeNormalDistribution
}

///|
pub fn GaussianRandomDefaultModel::new(
  pool : Pool,
  default_keys : ArrayView[DefaultProbKey],
  copula : @observe.Handle[&OneFactorCopula],
  accuracy : Double,
  seed : Int64,
) -> Self raise @base.QlError {
  let base_ = RandomDefaultModelBase::new(pool, default_keys)
  let seed = seed.reinterpret_as_uint64()
  let rsg = @randomnumbers.pseudo_random().make_sequence_generator(
    pool.size() + 1,
    seed~,
  )
  base_.node().register_with(@observe.Observable::node(copula))
  {
    base_,
    copula,
    accuracy,
    seed,
    rsg,
    normal: @distributions.CumulativeNormalDistribution::new(),
  }
}

///|
pub impl @observe.Observable for GaussianRandomDefaultModel with fn node(self) {
  self.base_.node()
}

///|
pub impl RandomDefaultModel for GaussianRandomDefaultModel with fn random_default_model_base(
  self,
) {
  self.base_
}

///|
pub fn GaussianRandomDefaultModel::reset(
  self : Self,
) -> Unit raise @base.QlError {
  self.rsg = @randomnumbers.pseudo_random().make_sequence_generator(
    self.base_.pool_.size() + 1,
    seed=self.seed,
  )
}

///|
pub impl RandomDefaultModel for GaussianRandomDefaultModel with fn reset(self) raise @base.QlError {
  self.reset()
}

///|
priv struct DefaultTimeRoot {
  curve : IssuerProbabilityHandle
  probability : Double
}

///|
impl @solvers1d.SolverFunction for DefaultTimeRoot with fn value(self, time) raise {
  @base.ql_require(
    time >= 0.0,
    "GaussianRandomDefaultModel: internal error, t < 0 (\{time}) during root searching.",
  )
  @credit_ts.DefaultProbabilityTermStructure::default_probability_time(
    self.curve.get(),
    time,
    extrapolate=true,
  ) -
  self.probability
}

///|
impl @solvers1d.SolverFunction for DefaultTimeRoot with fn derivative(_, _) {
  None
}

///|
pub fn GaussianRandomDefaultModel::nextSequence(
  self : Self,
  tmax? : Double,
) -> Unit raise @base.QlError {
  let model : &RandomDefaultModel = self
  model.nextSequence(tmax?)
}

///|
pub impl RandomDefaultModel for GaussianRandomDefaultModel with fn next_sequence_impl(
  self,
  tmax,
) raise @base.QlError {
  let values = self.rsg.next_sequence().value
  let a = OneFactorCopula::correlation(self.copula.get()).sqrt()
  let idiosyncratic_weight = (1.0 - a * a).sqrt()
  let pool = self.base_.pool_
  for index, name in pool.names() {
    // Pool changes can invalidate the C++ array indices.
    guard self.base_.default_keys.get(index) is Some(key) else {
      return @base.ql_fail("Missing default key for pool name \{name}.")
    }
    let curve = pool.get(name).defaultProbability(key)
    guard values.get(index + 1) is Some(factor) else {
      return @base.ql_fail("Missing simulated factor for pool name \{name}.")
    }
    let probability = self.normal.evaluate(
      a * values[0] + idiosyncratic_weight * factor,
    )
    // The horizon check uses the curve's ordinary extrapolation policy.
    let horizon_probability = @credit_ts.DefaultProbabilityTermStructure::default_probability_time(
      curve.get(),
      tmax,
    )
    let time = if horizon_probability < probability {
      tmax + 1.0
    } else {
      let root : DefaultTimeRoot = { curve, probability, }
      @base.ql_wrap(() => {
        let brent = @solvers1d.Brent::new()
        brent.set_lower_bound(0.0)
        brent.set_upper_bound(tmax)
        brent.solve_with_step(root, self.accuracy, tmax / 2.0, 1.0) catch {
          _ =>
            @solvers1d.Bisection::new().solve_with_bracket(
              root,
              self.accuracy,
              tmax / 2.0,
              0.0,
              tmax,
            )
        }
      })
    }
    pool.setTime(name, time)
  }
}

///|
pub fn GaussianRandomDefaultModel::update(self : Self) -> Unit {
  RandomDefaultModel::update(self)
}
