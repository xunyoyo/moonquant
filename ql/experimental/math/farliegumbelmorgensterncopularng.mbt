// Ported from QuantLib v1.44 ql/experimental/math/farliegumbelmorgensterncopularng.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Hachemi Benyahia
// Copyright (C) 2010 DeriveXperts SAS

///|
pub struct FarlieGumbelMorgensternCopulaRng[R] {
  priv rng : R
  priv theta : Double
}

///|
/// Takes ownership of the generator. Pass a copy to keep an independent stream (K0025).
pub fn[R] FarlieGumbelMorgensternCopulaRng::new(
  rng : R,
  theta : Double,
) -> FarlieGumbelMorgensternCopulaRng[R] raise @base.QlError {
  @base.ql_require(
    theta >= -1.0 && theta <= 1.0,
    "theta (\{theta}) must be in [-1,1]",
  )
  { rng, theta, }
}

///|
pub fn[R : @randomnumbers.UniformRng] FarlieGumbelMorgensternCopulaRng::next(
  self : FarlieGumbelMorgensternCopulaRng[R],
) -> @randomnumbers.Sample[Array[Double]] {
  let v1 = @randomnumbers.UniformRng::next(self.rng)
  // The RNG can reuse its mutable sample across draws.
  let u1 = v1.value
  let weight1 = v1.weight
  let v2 = @randomnumbers.UniformRng::next(self.rng)
  let theta = self.theta
  let twice_centered = 2.0 * u1 - 1.0
  let a = theta * twice_centered
  let b = @core_math.pow(1.0 - a, 2.0) + 4.0 * theta * v2.value * twice_centered
  let u2 = 2.0 * v2.value / (b.sqrt() + 1.0 - a)
  @randomnumbers.Sample::new([u1, u2], weight1 * v2.weight)
}
