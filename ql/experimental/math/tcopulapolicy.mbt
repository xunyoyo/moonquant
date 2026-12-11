// Ported from QuantLib v1.44 ql/experimental/math/tcopulapolicy.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/tcopulapolicy.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
pub(all) struct TCopulaInitTraits {
  mut t_orders : Array[Int32]
}

///|
pub struct TCopulaPolicy {
  priv degrees : Array[Int32]
  priv distributions : Array[@distributions.StudentDistribution]
  priv cumulative_distributions : Array[
    @distributions.CumulativeStudentDistribution,
  ]
  priv variance_factors : Array[Double]
  priv latent_vars_cumul : Array[CumulativeBehrensFisher]
  priv latent_vars_inverters : Array[InverseCumulativeBehrensFisher]
}

///|
pub fn TCopulaPolicy::new(
  factor_weights~ : ArrayView[Array[Double]] = [],
  init_traits~ : TCopulaInitTraits = { t_orders: [], },
) -> TCopulaPolicy raise @base.QlError {
  let distributions : Array[@distributions.StudentDistribution] = []
  let cumulative_distributions : Array[
    @distributions.CumulativeStudentDistribution,
  ] = []
  let variance_factors : Array[Double] = []
  for t_order in init_traits.t_orders {
    @base.ql_require(t_order > 2, "Non finite variance T in latent model.")
    distributions.push(@distributions.StudentDistribution::new(t_order))
    cumulative_distributions.push(
      @distributions.CumulativeStudentDistribution::new(t_order),
    )
    variance_factors.push(
      ((t_order.to_double() - 2.0) / t_order.to_double()).sqrt(),
    )
  }
  let latent_vars_cumul : Array[CumulativeBehrensFisher] = []
  let latent_vars_inverters : Array[InverseCumulativeBehrensFisher] = []
  for factor_weight in factor_weights {
    @base.ql_require(
      init_traits.t_orders.length() == factor_weight.length() + 1,
      "Incompatible number of T functions and number of factors.",
    )
    let mut factors_norm = 0.0
    for weight in factor_weight {
      factors_norm += weight * weight
    }
    @base.ql_require(
      factors_norm < 1.0,
      "Non normal random factor combination.",
    )
    let idiosync_factor = (1.0 - factors_norm).sqrt()
    let norm_factor_weights : Array[Double] = []
    for i in 0..<factor_weight.length() {
      norm_factor_weights.push(factor_weight[i] * variance_factors[i])
    }
    norm_factor_weights.push(
      idiosync_factor * variance_factors[variance_factors.length() - 1],
    )
    latent_vars_cumul.push(
      CumulativeBehrensFisher::new(
        degrees_freedom=init_traits.t_orders,
        factors=norm_factor_weights,
      ),
    )
    latent_vars_inverters.push(
      InverseCumulativeBehrensFisher::new(
        degrees_freedom=init_traits.t_orders,
        factors=norm_factor_weights,
      ),
    )
  }
  {
    degrees: init_traits.t_orders.copy(),
    distributions,
    cumulative_distributions,
    variance_factors,
    latent_vars_cumul,
    latent_vars_inverters,
  }
}

///|
pub fn TCopulaPolicy::num_factors(self : TCopulaPolicy) -> Int32 {
  self.latent_vars_inverters.length() + self.variance_factors.length() - 1
}

///|
pub fn TCopulaPolicy::get_init_traits(
  self : TCopulaPolicy,
) -> TCopulaInitTraits {
  let t_orders : Array[Int32] = []
  for degree in self.degrees {
    t_orders.push(degree)
  }
  { t_orders, }
}

///|
pub fn TCopulaPolicy::variance_factors(self : TCopulaPolicy) -> Array[Double] {
  self.variance_factors.copy()
}

///|
pub fn TCopulaPolicy::cumulative_y(
  self : TCopulaPolicy,
  value : Double,
  variable : Int32,
) -> Double raise @base.QlError {
  self.latent_vars_cumul[variable].call(value)
}

///|
pub fn TCopulaPolicy::cumulative_z(
  self : TCopulaPolicy,
  z : Double,
) -> Double raise @base.QlError {
  let index = self.distributions.length() - 1
  self.cumulative_distributions[index].evaluate(
    z / self.variance_factors[index],
  )
}

///|
pub fn TCopulaPolicy::density(
  self : TCopulaPolicy,
  factors : ArrayView[Double],
) -> Double raise @base.QlError {
  let mut product_densities = 1.0
  for i, value in factors {
    let variance_factor = self.variance_factors[i]
    product_densities *= self.distributions[i].evaluate(value / variance_factor) /
      variance_factor
  }
  product_densities
}

///|
pub fn TCopulaPolicy::inverse_cumulative_y(
  self : TCopulaPolicy,
  probability : Double,
  variable : Int32,
) -> Double raise {
  self.latent_vars_inverters[variable].call(probability)
}

///|
pub fn TCopulaPolicy::inverse_cumulative_z(
  self : TCopulaPolicy,
  probability : Double,
) -> Double raise @base.QlError {
  let index = self.distributions.length() - 1
  @distributions.InverseCumulativeStudent::new(self.degrees[index]).evaluate(
    probability,
  ) *
  self.variance_factors[index]
}

///|
pub fn TCopulaPolicy::inverse_cumulative_density(
  self : TCopulaPolicy,
  probability : Double,
  factor : Int32,
) -> Double raise @base.QlError {
  @distributions.InverseCumulativeStudent::new(self.degrees[factor]).evaluate(
    probability,
  ) *
  self.variance_factors[factor]
}

///|
pub fn TCopulaPolicy::all_factor_cumul_inverter(
  self : TCopulaPolicy,
  probabilities : ArrayView[Double],
) -> Array[Double] raise @base.QlError {
  let result : Array[Double] = []
  let systemic_count = self.variance_factors.length() - 1
  for i in 0..<systemic_count {
    result.push(self.inverse_cumulative_density(probabilities[i], i))
  }
  for i in systemic_count..<probabilities.length() {
    result.push(self.inverse_cumulative_z(probabilities[i]))
  }
  result
}
