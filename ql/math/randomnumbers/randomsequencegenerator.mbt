// Ported from QuantLib v1.44 ql/math/randomnumbers/randomsequencegenerator.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano

///|
/// Scalar uniform generator contract used by QuantLib random-number templates.
/// D0054 keeps copying outside the generator contract. Adapters take ownership
/// of the supplied instance, matching the approved transfer-ownership mapping.
pub(open) trait UniformRng {
  fn next(Self) -> Sample[Double]
}

///|
/// Vector uniform generator contract used by QuantLib random-sequence templates.
pub(open) trait UniformRsg {
  fn next_sequence(Self) -> Sample[Array[Double]]
  fn dimension(Self) -> Int32
}

///|
/// 32-bit integer output supported by some scalar generators.
pub(open) trait UniformInt32Rng {
  fn next_int32(Self) -> UInt64
}

///|
/// Pseudo-random vector generator backed by a scalar uniform generator.
pub struct RandomSequenceGenerator[R] {
  dimension : Int32
  rng : R
  sequence : Sample[Array[Double]]
  integers : Array[UInt64]
}

///|
/// Construct a sequence generator from an RNG instance.
pub fn[R] RandomSequenceGenerator::new(
  dimension : Int32,
  rng : R,
) -> RandomSequenceGenerator[R] raise @base.QlError {
  @base.ql_require(dimension > 0, "dimensionality must be greater than 0")
  {
    dimension,
    rng,
    sequence: Sample::new(Array::make(dimension, 0.0), 1.0),
    integers: Array::make(dimension, 0UL),
  }
}

///|
/// Construct the QuantLib default sequence generator using MT19937.
pub fn RandomSequenceGenerator::from_seed(
  dimension : Int32,
  seed~ : UInt64 = 0,
) -> RandomSequenceGenerator[MersenneTwisterUniformRng] {
  {
    dimension,
    rng: MersenneTwisterUniformRng::new(seed~),
    sequence: Sample::new(Array::make(dimension, 0.0), 1.0),
    integers: Array::make(dimension, 0UL),
  }
}

///|
/// Return the next vector and product of component weights.
pub fn[R : UniformRng] RandomSequenceGenerator::next_sequence(
  self : RandomSequenceGenerator[R],
) -> Sample[Array[Double]] {
  self.generate_sequence()
}

///|
fn[R : UniformRng] RandomSequenceGenerator::generate_sequence(
  self : RandomSequenceGenerator[R],
) -> Sample[Array[Double]] {
  self.sequence.weight = 1.0
  for i in 0..<self.dimension {
    let sample = UniformRng::next(self.rng)
    self.sequence.value[i] = sample.value
    self.sequence.weight = self.sequence.weight * sample.weight
  }
  Sample::new(self.sequence.value.copy(), self.sequence.weight)
}

///|
/// Return the next vector of 32-bit integer outputs.
pub fn[R : UniformInt32Rng] RandomSequenceGenerator::next_int32_sequence(
  self : RandomSequenceGenerator[R],
) -> Array[UInt64] {
  for i in 0..<self.dimension {
    self.integers[i] = UniformInt32Rng::next_int32(self.rng)
  }
  self.integers.copy()
}

///|
pub fn[R] RandomSequenceGenerator::last_sequence(
  self : RandomSequenceGenerator[R],
) -> Sample[Array[Double]] {
  Sample::new(self.sequence.value.copy(), self.sequence.weight)
}

///|
pub fn[R] RandomSequenceGenerator::dimension(
  self : RandomSequenceGenerator[R],
) -> Int32 {
  self.dimension
}

///|
pub impl[R : UniformRng] UniformRsg for RandomSequenceGenerator[R] with fn next_sequence(
  self,
) {
  self.generate_sequence()
}

///|
pub impl[R : UniformRng] UniformRsg for RandomSequenceGenerator[R] with fn dimension(
  self,
) {
  self.dimension
}
