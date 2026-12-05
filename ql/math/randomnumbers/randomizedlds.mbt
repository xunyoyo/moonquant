// Ported from QuantLib v1.44 ql/math/randomnumbers/randomizedlds.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano

///|
/// Randomly shifted low-discrepancy sequence generator.
/// MoonBit has no general Clone trait, so the caller supplies the concrete LDS
/// copy function. This follows K0025 and D0069 without changing UniformRsg.
pub struct RandomizedLDS[L, P] {
  mut ldsg : L
  pristine_ldsg : L
  prsg : P
  dimension : Int32
  copy_lds : (L) -> L
  sequence : Sample[Array[Double]]
  mut randomizer : Sample[Array[Double]]
}

///|
/// Construct from LDS and PRS instances with equal dimensions.
pub fn[L : UniformRsg, P : UniformRsg] RandomizedLDS::new(
  ldsg : L,
  prsg : P,
  copy_lds~ : (L) -> L,
) -> RandomizedLDS[L, P] raise @base.QlError {
  let dimension = UniformRsg::dimension(ldsg)
  RandomizedLDS::initialize(ldsg, prsg, dimension, copy_lds)
}

///|
fn[L, P : UniformRsg] RandomizedLDS::initialize(
  ldsg : L,
  prsg : P,
  dimension : Int32,
  copy_lds : (L) -> L,
) -> RandomizedLDS[L, P] raise @base.QlError {
  let prs_dimension = UniformRsg::dimension(prsg)
  @base.ql_require(
    prs_dimension == dimension,
    "generator mismatch: \{dimension}-dim low discrepancy and \{prs_dimension}-dim pseudo random",
  )
  let pristine_ldsg = copy_lds(ldsg)
  let randomizer = UniformRsg::next_sequence(prsg)
  @base.ql_require(
    randomizer.value.length() == dimension,
    "randomizer sequence dimension mismatch",
  )
  {
    ldsg,
    pristine_ldsg,
    prsg,
    dimension,
    copy_lds,
    sequence: Sample::new(Array::make(dimension, 0.0), 1.0),
    randomizer: Sample::new(randomizer.value.copy(), randomizer.weight),
  }
}

///|
/// Construct from Faure with the default MT19937 pseudo-random source.
pub fn RandomizedLDS::with_lds(
  ldsg : FaureRsg,
) -> RandomizedLDS[FaureRsg, RandomSequenceGenerator[MersenneTwisterUniformRng]] raise @base.QlError {
  RandomizedLDS::with_faure(ldsg, 0UL)
}

///|
/// Construct Faure and MT19937 generators for the requested dimension.
/// This convenience constructor uses Faure, whose initialization has no seed.
pub fn RandomizedLDS::from_dimension(
  dimension : Int32,
  lds_seed~ : UInt64 = 0UL,
  prs_seed~ : UInt64 = 0UL,
) -> RandomizedLDS[FaureRsg, RandomSequenceGenerator[MersenneTwisterUniformRng]] raise @base.QlError {
  @base.ql_require(lds_seed == 0UL, "FaureRsg does not support an LDS seed")
  RandomizedLDS::with_faure(FaureRsg::new(dimension), prs_seed)
}

///|
/// Construct with an LDS that accepts a dimension and seed.
/// The factory preserves the C++ dimensionality/seed constructor for concrete
/// LDS types because MoonBit cannot construct a generic type from its type.
pub fn[L : UniformRsg] RandomizedLDS::from_seeded_dimension(
  dimension : Int32,
  lds_seed : UInt64,
  prs_seed~ : UInt64 = 0UL,
  make_lds~ : (Int32, UInt64) -> L,
  copy_lds~ : (L) -> L,
) -> RandomizedLDS[L, RandomSequenceGenerator[MersenneTwisterUniformRng]] raise @base.QlError {
  let ldsg = make_lds(dimension, lds_seed)
  @base.ql_require(
    UniformRsg::dimension(ldsg) == dimension,
    "low discrepancy generator dimension mismatch",
  )
  let prsg = RandomSequenceGenerator::from_seed(dimension, seed=prs_seed)
  RandomizedLDS::initialize(ldsg, prsg, dimension, copy_lds)
}

///|
fn RandomizedLDS::with_faure(
  ldsg : FaureRsg,
  prs_seed : UInt64,
) -> RandomizedLDS[FaureRsg, RandomSequenceGenerator[MersenneTwisterUniformRng]] raise @base.QlError {
  let dimension = ldsg.dimension()
  let prsg = RandomSequenceGenerator::from_seed(dimension, seed=prs_seed)
  RandomizedLDS::initialize(ldsg, prsg, dimension, FaureRsg::copy)
}

///|
/// Return the next shifted sample, keeping its value independent of internal state.
pub fn[L : UniformRsg, P] RandomizedLDS::nextSequence(
  self : RandomizedLDS[L, P],
) -> Sample[Array[Double]] raise @base.QlError {
  let sample = self.ldsg.next_sequence()
  self.sequence.weight = self.randomizer.weight * sample.weight
  for i in 0..<self.dimension {
    let shifted = self.randomizer.value[i] + sample.value[i]
    self.sequence.value[i] = if shifted > 1.0 { shifted - 1.0 } else { shifted }
  }
  self.lastSequence()
}

///|
/// Return a snapshot of the last shifted sample (K0033).
pub fn[L, P] RandomizedLDS::lastSequence(
  self : RandomizedLDS[L, P],
) -> Sample[Array[Double]] {
  Sample::new(self.sequence.value.copy(), self.sequence.weight)
}

///|
/// Draw a new shift and reset the LDS to an independent copy of its initial state.
pub fn[L, P : UniformRsg] RandomizedLDS::nextRandomizer(
  self : RandomizedLDS[L, P],
) -> Unit {
  let randomizer = UniformRsg::next_sequence(self.prsg)
  self.randomizer = Sample::new(randomizer.value.copy(), randomizer.weight)
  self.ldsg = (self.copy_lds)(self.pristine_ldsg)
}

///|
pub fn[L, P] RandomizedLDS::dimension(self : RandomizedLDS[L, P]) -> Int32 {
  self.dimension
}
