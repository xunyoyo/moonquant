// Ported from QuantLib v1.44 ql/math/randomnumbers/inversecumulativerng.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Inverse cumulative distribution function.
pub(open) trait InverseCumulative {
  fn call(Self, Double) -> Double
}

///|
/// MoonBit type name for QuantLib's `sample_type` typedef.
/// D0042 keeps this as the concrete sample type used by the generic adapter.
pub type SampleType = Sample[Double]

///|
/// Apply an inverse cumulative distribution to scalar samples.
/// The constructor takes ownership of the supplied RNG under D0054.
pub struct InverseCumulativeRng[R, I] {
  uniform_generator : R
  icnd : I
}

///|
/// Construct with an inverse cumulative implementation.
pub fn[R, I] InverseCumulativeRng::with_inverse_cumulative(
  uniform_generator : R,
  inverse_cumulative : I,
) -> InverseCumulativeRng[R, I] {
  { uniform_generator, icnd: inverse_cumulative, }
}

///|
/// Construct with the default inverse cumulative implementation.
/// D0042 maps the C++ default constructed IC to MoonBit's `Default` constraint.
pub fn[R, I : Default] InverseCumulativeRng::new(
  uniform_generator : R,
) -> InverseCumulativeRng[R, I] {
  { uniform_generator, icnd: Default::default(), }
}

///|
/// Return the next transformed sample.
pub fn[R : UniformRng, I : InverseCumulative] InverseCumulativeRng::next(
  self : InverseCumulativeRng[R, I],
) -> Sample[Double] {
  let uniform = UniformRng::next(self.uniform_generator)
  Sample::new(self.icnd.call(uniform.value), uniform.weight)
}
