// Ported from QuantLib v1.44 ql/math/distributions/binomialdistribution.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano

///|
fn distribution_log_factorial(n : UInt64) -> Double raise @base.QlError {
  if n <= 27UL {
    Factorial::ln(n.to_uint())
  } else {
    GammaFunction::new().log_value(n.to_double() + 1.0)
  }
}

///|
/// Logarithm of the binomial coefficient.
pub fn binomial_coefficient_ln(
  n : UInt64,
  k : UInt64,
) -> Double raise @base.QlError {
  @base.ql_require(n >= k, "n<k not allowed")
  distribution_log_factorial(n) -
  distribution_log_factorial(k) -
  distribution_log_factorial(n - k)
}

///|
/// Binomial coefficient rounded to the nearest integer.
pub fn binomial_coefficient(
  n : UInt64,
  k : UInt64,
) -> Double raise @base.QlError {
  @core_math.floor(0.5 + @core_math.exp(binomial_coefficient_ln(n, k)))
}

///|
/// Binomial probability distribution function.
pub struct BinomialDistribution {
  priv n : UInt64
  priv log_p : Double
  priv log_one_minus_p : Double
}

///|
pub fn BinomialDistribution::new(
  p : Double,
  n : UInt64,
) -> BinomialDistribution raise @base.QlError {
  if p == 0.0 {
    { n, log_p: -@base.QL_MAX_REAL, log_one_minus_p: 0.0, }
  } else if p == 1.0 {
    { n, log_p: 0.0, log_one_minus_p: -@base.QL_MAX_REAL, }
  } else {
    @base.ql_require(p > 0.0, "negative p not allowed")
    @base.ql_require(p < 1.0, "p>1.0 not allowed")
    { n, log_p: @core_math.ln(p), log_one_minus_p: @core_math.ln(1.0 - p), }
  }
}

///|
pub fn BinomialDistribution::evaluate(
  self : BinomialDistribution,
  k : UInt64,
) -> Double raise @base.QlError {
  if k > self.n {
    return 0.0
  }
  if self.log_p == 0.0 {
    return if k == self.n { 1.0 } else { 0.0 }
  } else if self.log_one_minus_p == 0.0 {
    return if k == 0UL { 1.0 } else { 0.0 }
  }
  @core_math.exp(
    binomial_coefficient_ln(self.n, k) +
    k.to_double() * self.log_p +
    (self.n - k).to_double() * self.log_one_minus_p,
  )
}

///|
/// Cumulative binomial distribution function.
pub struct CumulativeBinomialDistribution {
  priv n : UInt64
  priv p : Double
}

///|
pub fn CumulativeBinomialDistribution::new(
  p : Double,
  n : UInt64,
) -> CumulativeBinomialDistribution raise @base.QlError {
  @base.ql_require(p >= 0.0, "negative p not allowed")
  @base.ql_require(p <= 1.0, "p>1.0 not allowed")
  { n, p, }
}

///|
pub fn CumulativeBinomialDistribution::evaluate(
  self : CumulativeBinomialDistribution,
  k : UInt64,
) -> Double raise @base.QlError {
  if k >= self.n {
    return 1.0
  }
  1.0 -
  incomplete_beta_function(
    (k + 1UL).to_double(),
    (self.n - k).to_double(),
    self.p,
  )
}

///|
/// Peizer-Pratt method 2 inversion.
pub fn peizer_pratt_method2_inversion(
  z : Double,
  n : UInt64,
) -> Double raise @base.QlError {
  @base.ql_require(n % 2UL == 1UL, "n must be an odd number")
  let n_real = n.to_double()
  let mut result = z / (n_real + 1.0 / 3.0 + 0.1 / (n_real + 1.0))
  result *= result
  result = @core_math.exp(-result * (n_real + 1.0 / 6.0))
  let root = (1.0 - result).sqrt()
  if z > 0.0 {
    0.5 * (1.0 + root)
  } else {
    0.5 * result / (1.0 + root)
  }
}

///|
/// Callable wrapper for Peizer-Pratt method 2 inversion.
pub struct PeizerPrattMethod2Inversion(Unit)

///|
pub fn PeizerPrattMethod2Inversion::new() -> PeizerPrattMethod2Inversion {
  PeizerPrattMethod2Inversion(())
}

///|
pub fn PeizerPrattMethod2Inversion::evaluate(
  _self : PeizerPrattMethod2Inversion,
  z : Double,
  n : UInt64,
) -> Double raise @base.QlError {
  peizer_pratt_method2_inversion(z, n)
}

///|
pub fn PeizerPrattMethod2Inversion::call(
  self : PeizerPrattMethod2Inversion,
  z : Double,
  n : UInt64,
) -> Double raise @base.QlError {
  self.evaluate(z, n)
}
