// Ported from QuantLib v1.44 ql/math/distributions/poissondistribution.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2004 Walter Penschke

///|
/// Poisson probability distribution function.
pub struct PoissonDistribution {
  priv mu : Double
  priv log_mu : Double
}

///|
pub fn PoissonDistribution::new(
  mu : Double,
) -> PoissonDistribution raise @base.QlError {
  @base.ql_require(mu >= 0.0, "mu must be non negative")
  let log_mu = if mu != 0.0 { @core_math.ln(mu) } else { 0.0 }
  { mu, log_mu, }
}

///|
pub fn PoissonDistribution::evaluate(
  self : PoissonDistribution,
  k : UInt64,
) -> Double raise @base.QlError {
  if self.mu == 0.0 {
    return if k == 0UL { 1.0 } else { 0.0 }
  }
  @core_math.exp(
    k.to_double() * self.log_mu - distribution_log_factorial(k) - self.mu,
  )
}

///|
/// Cumulative Poisson distribution function.
pub struct CumulativePoissonDistribution {
  priv mu : Double
}

///|
pub fn CumulativePoissonDistribution::new(
  mu : Double,
) -> CumulativePoissonDistribution {
  { mu, }
}

///|
pub fn CumulativePoissonDistribution::evaluate(
  self : CumulativePoissonDistribution,
  k : UInt64,
) -> Double raise @base.QlError {
  1.0 - incomplete_gamma_function((k + 1UL).to_double(), self.mu)
}

///|
/// Inverse cumulative Poisson distribution function.
pub struct InverseCumulativePoisson {
  priv lambda : Double
}

///|
pub fn InverseCumulativePoisson::new(
  lambda~ : Double = 1.0,
) -> InverseCumulativePoisson raise @base.QlError {
  @base.ql_require(lambda > 0.0, "lambda must be positive")
  { lambda, }
}

///|
pub fn InverseCumulativePoisson::evaluate(
  self : InverseCumulativePoisson,
  x : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    x >= 0.0 && x <= 1.0,
    "Inverse cumulative Poisson distribution is only defined on the interval [0,1]",
  )
  if x == 1.0 {
    return @base.QL_MAX_REAL
  }
  if x == 0.0 {
    return 0.0
  }
  let mut sum = 0.0
  let mut index = 0UL
  while x > sum {
    sum += inverse_cumulative_poisson_summand(self.lambda, index)
    index += 1UL
  }
  (index - 1UL).to_double()
}

///|
fn inverse_cumulative_poisson_summand(
  lambda : Double,
  index : UInt64,
) -> Double raise @base.QlError {
  let factorial = if index <= 27UL {
    Factorial::get(index.to_uint())
  } else {
    @core_math.exp(distribution_log_factorial(index))
  }
  @core_math.exp(-lambda) *
  @core_math.pow(lambda, index.to_double()) /
  factorial
}
