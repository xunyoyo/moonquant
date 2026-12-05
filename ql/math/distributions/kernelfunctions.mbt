// Ported from QuantLib v1.44 ql/math/kernelfunctions.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Dimitri Reiswich

///|
/// Statistical kernel function, a nonnegative symmetric function that
/// integrates to one.
pub(open) trait KernelFunction {
  fn evaluate(Self, Double) -> Double
}

///|
/// Gaussian kernel function based on the normal distribution.
pub struct GaussianKernel {
  priv density : NormalDistribution
  priv cumulative : CumulativeNormalDistribution
  priv normalization : Double
}

///|
pub fn GaussianKernel::new(
  average : Double,
  sigma : Double,
) -> GaussianKernel raise @base.QlError {
  let density = NormalDistribution::new(average~, sigma~)
  let cumulative = CumulativeNormalDistribution::new(average~, sigma~)
  { density, cumulative, normalization: @base.M_SQRT2 * @base.M_SQRTPI, }
}

///|
pub fn GaussianKernel::evaluate(self : GaussianKernel, x : Double) -> Double {
  self.density.evaluate(x) * self.normalization
}

///|
pub fn GaussianKernel::derivative(self : GaussianKernel, x : Double) -> Double {
  self.density.derivative(x) * self.normalization
}

///|
pub fn GaussianKernel::primitive(self : GaussianKernel, x : Double) -> Double {
  self.cumulative.evaluate(x) * self.normalization
}

///|
pub impl KernelFunction for GaussianKernel with fn evaluate(self, x) {
  self.evaluate(x)
}
