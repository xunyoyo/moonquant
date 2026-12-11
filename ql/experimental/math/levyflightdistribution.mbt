// Ported from QuantLib v1.44 ql/experimental/math/levyflightdistribution.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Andres Hernandez

///|
pub struct LevyFlightDistribution {
  priv mut xm_ : Double
  priv mut alpha_ : Double
}

///|
pub struct LevyFlightParam {
  priv xm_ : Double
  priv alpha_ : Double
}

///|
pub type ParamType = LevyFlightParam

///|
pub fn LevyFlightParam::new(
  xm? : Double,
  alpha? : Double,
) -> LevyFlightParam raise @base.QlError {
  let xm = match xm {
    Some(v) => v
    None => 1.0
  }
  let alpha = match alpha {
    Some(v) => v
    None => 1.0
  }
  @base.ql_require(alpha > 0.0, "alpha must be larger than 0")
  { xm_: xm, alpha_: alpha, }
}

///|
pub fn LevyFlightDistribution::new(
  xm? : Double,
  alpha? : Double,
) -> LevyFlightDistribution raise @base.QlError {
  let p = LevyFlightParam::new(xm?, alpha?)
  { xm_: p.xm_, alpha_: p.alpha_, }
}

///|
pub fn LevyFlightDistribution::from_param(
  p : LevyFlightParam,
) -> LevyFlightDistribution {
  { xm_: p.xm_, alpha_: p.alpha_, }
}

///|
pub fn LevyFlightParam::xm(self : LevyFlightParam) -> Double {
  self.xm_
}

///|
pub fn LevyFlightParam::alpha(self : LevyFlightParam) -> Double {
  self.alpha_
}

///|
pub fn LevyFlightDistribution::xm(self : LevyFlightDistribution) -> Double {
  self.xm_
}

///|
pub fn LevyFlightDistribution::alpha(self : LevyFlightDistribution) -> Double {
  self.alpha_
}

///|
pub fn LevyFlightDistribution::min(self : LevyFlightDistribution) -> Double {
  self.xm_
}

///|
pub fn LevyFlightDistribution::max(self : LevyFlightDistribution) -> Double {
  @base.QL_MAX_REAL
}

///|
pub fn LevyFlightDistribution::param(
  self : LevyFlightDistribution,
) -> LevyFlightParam {
  { xm_: self.xm_, alpha_: self.alpha_, }
}

///|
pub fn LevyFlightDistribution::set_param(
  self : LevyFlightDistribution,
  p : LevyFlightParam,
) -> Unit {
  self.xm_ = p.xm_
  self.alpha_ = p.alpha_
}

///|
pub fn LevyFlightDistribution::reset(self : LevyFlightDistribution) -> Unit {

}

///|
/// Probability density at `x`.
pub fn LevyFlightDistribution::call(
  self : LevyFlightDistribution,
  x : Double,
) -> Double {
  if x < self.xm_ {
    0.0
  } else {
    self.alpha_ * @core_math.pow(self.xm_ / x, self.alpha_) / x
  }
}

///|
/// Draw a variate using a uniform RNG.
pub fn[R : @randomnumbers.UniformRng] LevyFlightDistribution::sample(
  self : LevyFlightDistribution,
  rng : R,
) -> Double {
  let u = @randomnumbers.UniformRng::next(rng).value
  self.xm_ * @core_math.pow(u, -1.0 / self.alpha_)
}

///|
pub fn[R : @randomnumbers.UniformRng] LevyFlightDistribution::sample_with_param(
  self : LevyFlightDistribution,
  rng : R,
  p : LevyFlightParam,
) -> Double {
  LevyFlightDistribution::from_param(p).sample(rng)
}
