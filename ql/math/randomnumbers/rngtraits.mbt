// Ported from QuantLib v1.44 ql/math/randomnumbers/rngtraits.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2004 Walter Penschke

///|
/// Static identity of a scalar generator specialization. Custom generators
/// should use a qualified type name as the first component.
pub(open) trait SeededUniformRng: UniformRng {
  fn specialization() -> (String, Int32, Int32)
}

///|
/// Static identity of a low-discrepancy generator specialization.
pub(open) trait SeededUniformRsg: UniformRsg {
  fn specialization() -> String
}

///|
/// Static identity of an inverse cumulative distribution specialization.
pub(open) trait RngTraitsInverseCumulative: InverseCumulative {
  fn specialization() -> String
}

///|
let pseudo_random_overrides : Map[
  ((String, Int32, Int32), String),
  &InverseCumulative,
] = Map([])

///|
let low_discrepancy_overrides : Map[(String, String), &InverseCumulative] = Map([],
)

///|
/// Pseudo-random generation policy. The factory runs when a sequence generator
/// is requested. Distribution overrides are shared by specialization.
pub struct GenericPseudoRandom[R, I] {
  priv make_rng : (UInt64) -> R
  priv standard : I
  priv specialization : ((String, Int32, Int32), String)
}

///|
pub fn[R : SeededUniformRng, I : RngTraitsInverseCumulative] GenericPseudoRandom::new(
  make_rng : (UInt64) -> R,
  standard : I,
) -> GenericPseudoRandom[R, I] {
  {
    make_rng,
    standard,
    specialization: (R::specialization(), I::specialization()),
  }
}

///|
pub fn[R, I] GenericPseudoRandom::allows_error_estimate(
  _self : GenericPseudoRandom[R, I],
) -> Bool {
  true
}

///|
/// Read the override shared by this generator and distribution specialization.
pub fn[R, I] GenericPseudoRandom::ic_instance(
  self : GenericPseudoRandom[R, I],
) -> &InverseCumulative? {
  pseudo_random_overrides.get(self.specialization)
}

///|
/// Set the shared inverse cumulative distribution, or clear it with `None`.
pub fn[R, I : InverseCumulative] GenericPseudoRandom::set_ic_instance(
  self : GenericPseudoRandom[R, I],
  inverse_cumulative : I?,
) -> Unit {
  match inverse_cumulative {
    Some(ic) =>
      pseudo_random_overrides[self.specialization] = ic as &InverseCumulative
    None => pseudo_random_overrides.remove(self.specialization)
  }
}

///|
pub fn[R : UniformRng, I : InverseCumulative] GenericPseudoRandom::make_sequence_generator(
  self : GenericPseudoRandom[R, I],
  dimension : Int32,
  seed~ : UInt64 = 0UL,
) -> InverseCumulativeRsg[RandomSequenceGenerator[R], &InverseCumulative] raise @base.QlError {
  @base.ql_require(dimension >= 0, "negative dimensionality")
  let rng = (self.make_rng)(seed)
  // The C++ seed overload accepts dimension zero.
  let uniform : RandomSequenceGenerator[R] = {
    dimension,
    rng,
    sequence: Sample::new(Array::make(dimension, 0.0), 1.0),
    integers: Array::make(dimension, 0UL),
  }
  let inverse_cumulative = self
    .ic_instance()
    .unwrap_or(self.standard as &InverseCumulative)
  InverseCumulativeRsg::with_inverse_cumulative(uniform, inverse_cumulative)
}

///|
/// Low-discrepancy generation policy with a shared distribution override
/// for each sequence-generator and inverse-distribution specialization.
pub struct GenericLowDiscrepancy[S, I] {
  priv make_rsg : (Int32, UInt64) -> S raise
  priv standard : I
  priv specialization : (String, String)
}

///|
pub fn[S : SeededUniformRsg, I : RngTraitsInverseCumulative] GenericLowDiscrepancy::new(
  make_rsg : (Int32, UInt64) -> S raise,
  standard : I,
) -> GenericLowDiscrepancy[S, I] {
  {
    make_rsg,
    standard,
    specialization: (S::specialization(), I::specialization()),
  }
}

///|
pub fn[S, I] GenericLowDiscrepancy::allows_error_estimate(
  _self : GenericLowDiscrepancy[S, I],
) -> Bool {
  false
}

///|
/// Read the override shared by this generator and distribution specialization.
pub fn[S, I] GenericLowDiscrepancy::ic_instance(
  self : GenericLowDiscrepancy[S, I],
) -> &InverseCumulative? {
  low_discrepancy_overrides.get(self.specialization)
}

///|
pub fn[S, I : InverseCumulative] GenericLowDiscrepancy::set_ic_instance(
  self : GenericLowDiscrepancy[S, I],
  inverse_cumulative : I?,
) -> Unit {
  match inverse_cumulative {
    Some(ic) =>
      low_discrepancy_overrides[self.specialization] = ic as &InverseCumulative
    None => low_discrepancy_overrides.remove(self.specialization)
  }
}

///|
pub fn[S : UniformRsg, I : InverseCumulative] GenericLowDiscrepancy::make_sequence_generator(
  self : GenericLowDiscrepancy[S, I],
  dimension : Int32,
  seed~ : UInt64 = 0UL,
) -> InverseCumulativeRsg[S, &InverseCumulative] raise {
  let uniform = (self.make_rsg)(dimension, seed)
  let inverse_cumulative = self
    .ic_instance()
    .unwrap_or(self.standard as &InverseCumulative)
  InverseCumulativeRsg::with_inverse_cumulative(uniform, inverse_cumulative)
}

///|
pub impl SeededUniformRng for MersenneTwisterUniformRng with fn specialization() {
  ("MersenneTwisterUniformRng", 0, 0)
}

///|
pub impl SeededUniformRsg for SobolRsg with fn specialization() {
  "SobolRsg"
}

///|
pub impl InverseCumulative for @distributions.InverseCumulativeNormal with fn call(
  self,
  probability,
) {
  try! self.evaluate(probability)
}

///|
pub impl RngTraitsInverseCumulative for @distributions.InverseCumulativeNormal with fn specialization() {
  "InverseCumulativeNormal"
}

///|
pub impl InverseCumulative for @distributions.InverseCumulativePoisson with fn call(
  self,
  probability,
) {
  try! self.evaluate(probability)
}

///|
pub impl RngTraitsInverseCumulative for @distributions.InverseCumulativePoisson with fn specialization() {
  "InverseCumulativePoisson"
}

///|
pub type PseudoRandom = GenericPseudoRandom[
  MersenneTwisterUniformRng,
  @distributions.InverseCumulativeNormal,
]

///|
pub type PoissonPseudoRandom = GenericPseudoRandom[
  MersenneTwisterUniformRng,
  @distributions.InverseCumulativePoisson,
]

///|
pub type LowDiscrepancy = GenericLowDiscrepancy[
  SobolRsg,
  @distributions.InverseCumulativeNormal,
]

///|
pub fn pseudo_random() -> PseudoRandom {
  GenericPseudoRandom::new(
    seed => MersenneTwisterUniformRng::new(seed~),
    try! @distributions.InverseCumulativeNormal::new(),
  )
}

///|
pub fn poisson_pseudo_random() -> PoissonPseudoRandom {
  GenericPseudoRandom::new(
    seed => MersenneTwisterUniformRng::new(seed~),
    try! @distributions.InverseCumulativePoisson::new(),
  )
}

///|
pub fn low_discrepancy() -> LowDiscrepancy {
  GenericLowDiscrepancy::new(
    (dimension, seed) => SobolRsg::new(dimension, seed~),
    try! @distributions.InverseCumulativeNormal::new(),
  )
}
