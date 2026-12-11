// Ported from QuantLib v1.44 ql/experimental/math/gaussiancopulapolicy.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/gaussiancopulapolicy.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
pub type GaussianCopulaInitTraits = Int32

///|
pub struct GaussianCopulaPolicy {
  priv num_factors : Int32
  priv normal_density : @distributions.NormalDistribution
  priv cumulative : @distributions.CumulativeNormalDistribution
}

///|
pub fn GaussianCopulaPolicy::new(
  factor_weights~ : ArrayView[Array[Double]] = [],
  init_traits~ : GaussianCopulaInitTraits = 0,
) -> GaussianCopulaPolicy raise @base.QlError {
  ignore(init_traits)
  let systemic = match factor_weights {
    [first, ..] => first.length()
    [] => 0 // The default construction has no systemic factors.
  }
  for row in factor_weights {
    let mut norm = 0.0
    for weight in row {
      norm += weight * weight
    }
    @base.ql_require(norm < 1.0, "Non normal random factor combination.")
  }
  {
    num_factors: factor_weights.length() + systemic,
    normal_density: @distributions.NormalDistribution::new(),
    cumulative: @distributions.CumulativeNormalDistribution::new(),
  }
}

///|
pub fn GaussianCopulaPolicy::num_factors(self : GaussianCopulaPolicy) -> Int32 {
  self.num_factors
}

///|
pub fn GaussianCopulaPolicy::get_init_traits(
  _self : GaussianCopulaPolicy,
) -> GaussianCopulaInitTraits {
  0
}

///|
pub fn GaussianCopulaPolicy::cumulative_y(
  self : GaussianCopulaPolicy,
  value : Double,
  _variable : Int32,
) -> Double {
  self.cumulative.evaluate(value)
}

///|
pub fn GaussianCopulaPolicy::cumulative_z(
  self : GaussianCopulaPolicy,
  value : Double,
) -> Double {
  self.cumulative.evaluate(value)
}

///|
pub fn GaussianCopulaPolicy::density(
  self : GaussianCopulaPolicy,
  factors : ArrayView[Double],
) -> Double {
  let mut density = 1.0
  for factor in factors {
    density *= self.normal_density.evaluate(factor)
  }
  density
}

///|
pub fn GaussianCopulaPolicy::inverse_cumulative_y(
  _self : GaussianCopulaPolicy,
  probability : Double,
  _variable : Int32,
) -> Double raise @base.QlError {
  @distributions.InverseCumulativeNormal::standard_value(probability)
}

///|
pub fn GaussianCopulaPolicy::inverse_cumulative_z(
  _self : GaussianCopulaPolicy,
  probability : Double,
) -> Double raise @base.QlError {
  @distributions.InverseCumulativeNormal::standard_value(probability)
}

///|
pub fn GaussianCopulaPolicy::inverse_cumulative_density(
  _self : GaussianCopulaPolicy,
  probability : Double,
  _factor : Int32,
) -> Double raise @base.QlError {
  @distributions.InverseCumulativeNormal::standard_value(probability)
}

///|
pub fn GaussianCopulaPolicy::all_factor_cumul_inverter(
  self : GaussianCopulaPolicy,
  probabilities : ArrayView[Double],
) -> Array[Double] raise @base.QlError {
  let result : Array[Double] = []
  for probability in probabilities {
    result.push(self.inverse_cumulative_z(probability))
  }
  result
}
