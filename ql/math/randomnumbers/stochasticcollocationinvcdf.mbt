// Ported from QuantLib v1.44 ql/math/randomnumbers/stochasticcollocationinvcdf.hpp.
// Ported from QuantLib v1.44 ql/math/randomnumbers/stochasticcollocationinvcdf.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Klaus Spanderen

///|
/// Stochastic-collocation approximation to an inverse cumulative distribution.
pub struct StochasticCollocationInvCDF {
  priv sigma : Double
  priv interpolation : @interpolations.LagrangeInterpolation
}

///|
pub fn StochasticCollocationInvCDF::new(
  inverse_cdf : (Double) -> Double raise,
  lagrange_order : Int32,
  p_max? : Double,
  p_min? : Double,
) -> StochasticCollocationInvCDF raise {
  let quadrature = @integrals.GaussHermiteIntegration::new(lagrange_order)
  let nodes = @integrals.QuadratureRule::x(quadrature)
  let x = Array::make(nodes.length(), 0.0)
  for i in 0..<x.length() {
    x[i] = @base.M_SQRT2 * nodes.at(i)
  }
  let inverse_normal = @distributions.InverseCumulativeNormal::new()
  let sigma = match p_max {
    Some(probability) =>
      x[x.length() - 1] / inverse_normal.evaluate(probability)
    None =>
      match p_min {
        Some(probability) => x[0] / inverse_normal.evaluate(probability)
        None => 1.0
      }
  }
  let normal = @distributions.CumulativeNormalDistribution::new()
  let y = Array::make(x.length(), 0.0)
  for i in 0..<x.length() {
    y[i] = inverse_cdf(normal.evaluate(x[i] / sigma))
  }
  let interpolation = @interpolations.LagrangeInterpolation::new(x, y)
  { sigma, interpolation, }
}

///|
pub fn StochasticCollocationInvCDF::value(
  self : StochasticCollocationInvCDF,
  x : Double,
) -> Double raise @base.QlError {
  self.interpolation.call(x * self.sigma, allow_extrapolation=true)
}

///|
pub fn StochasticCollocationInvCDF::call(
  self : StochasticCollocationInvCDF,
  probability : Double,
) -> Double raise @base.QlError {
  let standard_normal = @distributions.InverseCumulativeNormal::new()
  self.value(standard_normal.evaluate(probability))
}
