// Ported from QuantLib v1.44 ql/experimental/math/claytoncopularng.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Hachemi Benyahia
// Copyright (C) 2010 DeriveXperts SAS

///|
pub struct ClaytonCopulaRng[R] {
  priv rng : R
  priv theta : Double
}

///|
/// Takes ownership of the generator. Pass a copy to keep an independent stream (K0025).
pub fn[R] ClaytonCopulaRng::new(
  rng : R,
  theta : Double,
) -> ClaytonCopulaRng[R] raise @base.QlError {
  @base.ql_require(
    theta >= -1.0,
    "theta (\{theta}) must be greater or equal to -1",
  )
  @base.ql_require(theta != 0.0, "theta (\{theta}) must be different from 0")
  { rng, theta, }
}

///|
pub fn[R : @randomnumbers.UniformRng] ClaytonCopulaRng::next(
  self : ClaytonCopulaRng[R],
) -> @randomnumbers.Sample[Array[Double]] {
  let v1 = @randomnumbers.UniformRng::next(self.rng)
  // The RNG can reuse its mutable sample across draws.
  let u1 = v1.value
  let weight1 = v1.weight
  let v2 = @randomnumbers.UniformRng::next(self.rng)
  let theta = self.theta
  let u2 = @core_math.pow(
    @core_math.pow(u1, -theta) *
    (@core_math.pow(v2.value, -theta / (theta + 1.0)) - 1.0) +
    1.0,
    -1.0 / theta,
  )
  @randomnumbers.Sample::new([u1, u2], weight1 * v2.weight)
}
