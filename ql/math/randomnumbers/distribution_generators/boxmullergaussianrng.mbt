// Ported from QuantLib v1.44 ql/math/randomnumbers/boxmullergaussianrng.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Box-Muller Gaussian generator over a uniform random source.
pub struct BoxMullerGaussianRng[R] {
  uniform_generator : R
  mut return_first : Bool
  mut first_value : Double
  mut second_value : Double
  mut first_weight : Double
  mut second_weight : Double
  mut weight : Double
}

///|
pub fn[R] BoxMullerGaussianRng::new(
  uniform_generator : R,
) -> BoxMullerGaussianRng[R] {
  {
    uniform_generator,
    return_first: true,
    first_value: 0.0,
    second_value: 0.0,
    first_weight: 0.0,
    second_weight: 0.0,
    weight: 0.0,
  }
}

///|
pub fn[R : @randomnumbers.UniformRng] BoxMullerGaussianRng::next(
  self : BoxMullerGaussianRng[R],
) -> @randomnumbers.Sample[Double] {
  if self.return_first {
    let mut x1 = 0.0
    let mut x2 = 0.0
    let mut r = 0.0
    while r >= 1.0 || r == 0.0 {
      let sample1 = @randomnumbers.UniformRng::next(self.uniform_generator)
      x1 = sample1.value * 2.0 - 1.0
      self.first_weight = sample1.weight
      let sample2 = @randomnumbers.UniformRng::next(self.uniform_generator)
      x2 = sample2.value * 2.0 - 1.0
      self.second_weight = sample2.weight
      r = x1 * x1 + x2 * x2
    }
    let ratio = (-2.0 * @math.ln(r) / r).sqrt()
    self.first_value = x1 * ratio
    self.second_value = x2 * ratio
    self.weight = self.first_weight * self.second_weight
    self.return_first = false
    @randomnumbers.Sample::new(self.first_value, self.weight)
  } else {
    self.return_first = true
    @randomnumbers.Sample::new(self.second_value, self.weight)
  }
}
