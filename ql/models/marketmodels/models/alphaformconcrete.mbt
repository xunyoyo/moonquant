// Ported from QuantLib v1.44 ql/models/marketmodels/models/alphaformconcrete.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/alphaformconcrete.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Mark Joshi

///|
pub struct AlphaFormInverseLinear {
  times : Array[Double]
  mut alpha : Double
}

///|
pub fn AlphaFormInverseLinear::new(
  times : Array[Double],
  alpha~ : Double = 0.0,
) -> Self {
  { times: times.copy(), alpha, }
}

///|
pub impl AlphaForm for AlphaFormInverseLinear with fn call(self, i) {
  1.0 / (1.0 + self.alpha * self.times[i])
}

///|
pub impl AlphaForm for AlphaFormInverseLinear with fn set_alpha(self, alpha) {
  self.alpha = alpha
}

///|
pub struct AlphaFormLinearHyperbolic {
  times : Array[Double]
  mut alpha : Double
}

///|
pub fn AlphaFormLinearHyperbolic::new(
  times : Array[Double],
  alpha~ : Double = 0.0,
) -> Self {
  { times: times.copy(), alpha, }
}

///|
pub impl AlphaForm for AlphaFormLinearHyperbolic with fn call(self, i) {
  let at = self.alpha * self.times[i]
  let mut res = @core_math.atan(at) - 0.5 * @base.M_PI
  res = res * at
  res = res + 1.0
  res.sqrt()
}

///|
pub impl AlphaForm for AlphaFormLinearHyperbolic with fn set_alpha(self, alpha) {
  self.alpha = alpha
}
