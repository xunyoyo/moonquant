// Ported from QuantLib v1.44 ql/math/randomnumbers/centrallimitgaussianrng.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Central limit Gaussian generator over a uniform random source.
pub struct CLGaussianRng[R] {
  uniform_generator : R
}

///|
pub fn[R] CLGaussianRng::new(uniform_generator : R) -> CLGaussianRng[R] {
  { uniform_generator, }
}

///|
pub fn[R : @randomnumbers.UniformRng] CLGaussianRng::next(
  self : CLGaussianRng[R],
) -> @randomnumbers.Sample[Double] {
  let mut gaussian_point = -6.0
  let mut gaussian_weight = 1.0
  for _ in 1..<13 {
    let sample = @randomnumbers.UniformRng::next(self.uniform_generator)
    gaussian_point += sample.value
    gaussian_weight *= sample.weight
  }
  @randomnumbers.Sample::new(gaussian_point, gaussian_weight)
}
