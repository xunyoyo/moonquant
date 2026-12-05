// Ported from QuantLib v1.44 ql/math/randomnumbers/inversecumulativersg.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Apply an inverse cumulative distribution componentwise to vector samples.
/// The constructor takes ownership of the supplied generator under D0054.
pub struct InverseCumulativeRsg[S, I] {
  uniform_sequence_generator : S
  dimension : Int32
  x : Sample[Array[Double]]
  icd : I
}

///|
/// Construct with an inverse cumulative implementation.
pub fn[S : UniformRsg, I] InverseCumulativeRsg::with_inverse_cumulative(
  uniform_sequence_generator : S,
  inverse_cumulative : I,
) -> InverseCumulativeRsg[S, I] {
  let dimension = UniformRsg::dimension(uniform_sequence_generator)
  {
    uniform_sequence_generator,
    dimension,
    x: Sample::new(Array::make(dimension, 0.0), 1.0),
    icd: inverse_cumulative,
  }
}

///|
/// Construct with the default inverse cumulative implementation.
/// D0042 maps the C++ default constructed IC to MoonBit's `Default` constraint.
pub fn[S : UniformRsg, I : Default] InverseCumulativeRsg::new(
  uniform_sequence_generator : S,
) -> InverseCumulativeRsg[S, I] {
  InverseCumulativeRsg::with_inverse_cumulative(
    uniform_sequence_generator,
    Default::default(),
  )
}

///|
/// Transform and return the next vector sample.
pub fn[S : UniformRsg, I : InverseCumulative] InverseCumulativeRsg::next_sequence(
  self : InverseCumulativeRsg[S, I],
) -> Sample[Array[Double]] {
  let uniform = UniformRsg::next_sequence(self.uniform_sequence_generator)
  self.x.weight = uniform.weight
  for i in 0..<self.dimension {
    self.x.value[i] = self.icd.call(uniform.value[i])
  }
  Sample::new(self.x.value.copy(), self.x.weight)
}

///|
/// Return the last transformed sequence.
pub fn[S, I] InverseCumulativeRsg::last_sequence(
  self : InverseCumulativeRsg[S, I],
) -> Sample[Array[Double]] {
  Sample::new(self.x.value.copy(), self.x.weight)
}

///|
pub fn[S, I] InverseCumulativeRsg::dimension(
  self : InverseCumulativeRsg[S, I],
) -> Int32 {
  self.dimension
}
