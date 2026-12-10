// Ported from QuantLib v1.44 ql/experimental/math/frankcopularng.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Hachemi Benyahia
// Copyright (C) 2010 DeriveXperts SAS

///|
pub struct FrankCopulaRng[R] {
  priv rng : R
  priv theta : Double
}

///|
/// Takes ownership of the generator. Pass a copy to keep an independent stream (K0025).
pub fn[R] FrankCopulaRng::new(
  rng : R,
  theta : Double,
) -> FrankCopulaRng[R] raise @base.QlError {
  @base.ql_require(theta != 0.0, "theta (\{theta}) must be different from 0")
  { rng, theta, }
}

///|
pub fn[R : @randomnumbers.UniformRng] FrankCopulaRng::next(
  self : FrankCopulaRng[R],
) -> @randomnumbers.Sample[Array[Double]] {
  let v1 = @randomnumbers.UniformRng::next(self.rng)
  // The RNG can reuse its mutable sample across draws.
  let u1 = v1.value
  let weight1 = v1.weight
  let v2 = @randomnumbers.UniformRng::next(self.rng)
  let theta = self.theta
  let exponential = @core_math.exp(-theta * u1)
  let fraction = v2.value *
    (1.0 - @core_math.exp(-theta)) /
    (v2.value * (exponential - 1.0) - exponential)
  let u2 = -1.0 / theta * @core_math.ln_1p(fraction)
  @randomnumbers.Sample::new([u1, u2], weight1 * v2.weight)
}
