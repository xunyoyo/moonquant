// Ported from QuantLib v1.44 ql/experimental/credit/onefactorgaussiancopula.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/onefactorgaussiancopula.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters

///|
pub struct OneFactorGaussianCopula {
  priv base : OneFactorCopulaBase
}

///|
pub fn OneFactorGaussianCopula::new(
  correlation : @observe.Handle[&@quotes.Quote],
  maximum? : Double,
  integration_steps? : Int32,
) -> OneFactorGaussianCopula raise @base.QlError {
  { base: OneFactorCopulaBase::new(correlation, maximum?, integration_steps?), }
}

///|
pub fn OneFactorGaussianCopula::density(
  self : OneFactorGaussianCopula,
  value : Double,
) -> Double raise @base.QlError {
  @distributions.NormalDistribution::new().evaluate(value)
}

///|
pub fn OneFactorGaussianCopula::cumulative_z(
  self : OneFactorGaussianCopula,
  value : Double,
) -> Double raise @base.QlError {
  @distributions.CumulativeNormalDistribution::new().evaluate(value)
}

///|
pub fn OneFactorGaussianCopula::cumulative_y(
  self : OneFactorGaussianCopula,
  value : Double,
) -> Double raise @base.QlError {
  self.cumulative_z(value)
}

///|
pub fn OneFactorGaussianCopula::inverse_cumulative_y(
  self : OneFactorGaussianCopula,
  probability : Double,
) -> Double raise @base.QlError {
  @distributions.InverseCumulativeNormal::new().evaluate(probability)
}

///|
pub fn OneFactorGaussianCopula::test_cumulative_y(
  self : OneFactorGaussianCopula,
  value : Double,
) -> Double raise @base.QlError {
  let correlation = @quotes.Quote::value(self.base.correlation_handle().get())
  if correlation == 0.0 || correlation == 1.0 {
    return self.cumulative_z(value)
  }
  let minimum = -10.0
  let maximum = 10.0
  let steps = 200
  let delta = (maximum - minimum) / steps.to_double()
  let mut sum = 0.0
  if correlation < 0.5 {
    for mi in 0..<steps {
      let m = minimum + mi.to_double() * delta
      let upper = (value - correlation.sqrt() * m) / (1.0 - correlation).sqrt()
      let upper_steps = ((upper - minimum) / delta).ceil().to_int()
      for zi in 0..<upper_steps {
        let z = minimum + zi.to_double() * delta
        sum += self.density(m) * self.density(z)
      }
    }
  } else {
    for zi in 0..<steps {
      let z = minimum + zi.to_double() * delta
      let upper = (value - (1.0 - correlation).sqrt() * z) / correlation.sqrt()
      let upper_steps = ((upper - minimum) / delta).ceil().to_int()
      for mi in 0..<upper_steps {
        let m = minimum + mi.to_double() * delta
        sum += self.density(m) * self.density(z)
      }
    }
  }
  sum * delta * delta
}

///|
pub fn OneFactorGaussianCopula::copula_base(
  self : OneFactorGaussianCopula,
) -> OneFactorCopulaBase {
  self.base
}

///|
pub impl @observe.Observable for OneFactorGaussianCopula with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @observe.LazyObjectBehavior for OneFactorGaussianCopula with fn base(
  self,
) {
  self.base.base()
}

///|
pub impl @observe.LazyObjectBehavior for OneFactorGaussianCopula with fn perform_calculations(
  _,
) {

}

///|
pub impl OneFactorCopula for OneFactorGaussianCopula with fn copula_base(self) {
  self.base
}

///|
pub impl OneFactorCopula for OneFactorGaussianCopula with fn density(
  self,
  value,
) raise @base.QlError {
  self.density(value)
}

///|
pub impl OneFactorCopula for OneFactorGaussianCopula with fn cumulative_z(
  self,
  value,
) raise @base.QlError {
  self.cumulative_z(value)
}

///|
pub impl OneFactorCopula for OneFactorGaussianCopula with fn cumulative_y(
  self,
  value,
) raise @base.QlError {
  self.cumulative_y(value)
}

///|
pub impl OneFactorCopula for OneFactorGaussianCopula with fn inverse_cumulative_y(
  self,
  probability,
) raise @base.QlError {
  self.inverse_cumulative_y(probability)
}
