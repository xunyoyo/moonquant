// Ported from QuantLib v1.44 ql/experimental/math/polarstudenttrng.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
pub struct PolarStudentTRng[R] {
  priv uniform_generator : R
  priv deg_freedom : Double
}

///|
pub fn[R] PolarStudentTRng::new(
  deg_freedom : Double,
  uniform_generator : R,
) -> PolarStudentTRng[R] raise @base.QlError {
  @base.ql_require(deg_freedom > 0.0, "Invalid degrees of freedom parameter.")
  { uniform_generator, deg_freedom, }
}

///|
pub fn[R] PolarStudentTRng::degree_freedom(
  self : PolarStudentTRng[R],
) -> Double {
  self.deg_freedom
}

///|
pub fn[R] PolarStudentTRng::from_seed(
  deg_freedom : Double,
  make_rng : (UInt64) -> R,
  seed~ : UInt64 = 0,
) -> PolarStudentTRng[R] raise @base.QlError {
  PolarStudentTRng::new(deg_freedom, make_rng(seed))
}

///|
pub fn[R : @randomnumbers.UniformRng] PolarStudentTRng::next(
  self : PolarStudentTRng[R],
) -> @randomnumbers.Sample[Double] {
  let mut u = 0.0
  let mut v = 0.0
  let mut r2 = 1.0
  while r2 >= 1.0 {
    v = 2.0 * @randomnumbers.UniformRng::next(self.uniform_generator).value -
      1.0
    u = 2.0 * @randomnumbers.UniformRng::next(self.uniform_generator).value -
      1.0
    r2 = v * v + u * u
  }
  let value = u *
    (self.deg_freedom * (@core_math.pow(r2, -2.0 / self.deg_freedom) - 1.0) / r2).sqrt()
  @randomnumbers.Sample::new(value, 1.0)
}
