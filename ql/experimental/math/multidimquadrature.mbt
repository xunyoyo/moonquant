// Ported from QuantLib v1.44 ql/experimental/math/multidimquadrature.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/multidimquadrature.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
pub struct GaussianQuadMultidimIntegrator {
  priv dimension_ : Int32
  priv rule : @integrals.GaussianQuadrature
  priv nodes : @linear_algebra.QlArray
  priv weights : @linear_algebra.QlArray
}

///|
pub fn GaussianQuadMultidimIntegrator::new(
  dimension : Int32,
  quad_order : Int32,
  mu? : Double,
) -> GaussianQuadMultidimIntegrator raise @base.QlError {
  @base.ql_require(
    dimension > 0 && dimension <= 15,
    "invalid integration dimension",
  )
  @base.ql_require(quad_order > 0, "quadrature order must be positive")
  let hermite = @integrals.GaussHermiteIntegration::new(
    quad_order,
    mu=mu.unwrap_or(0.0),
  )
  let rule = @integrals.QuadratureRule::rule(hermite)
  { dimension_: dimension, rule, nodes: rule.x(), weights: rule.weights(), }
}

///|
pub fn GaussianQuadMultidimIntegrator::order(
  self : GaussianQuadMultidimIntegrator,
) -> Int32 {
  self.rule.order()
}

///|
pub fn GaussianQuadMultidimIntegrator::integrate(
  self : GaussianQuadMultidimIntegrator,
  f : (Array[Double]) -> Double raise,
) -> Double raise {
  let point = Array::make(self.dimension_, 0.0)
  fn visit(depth : Int32) -> Double raise {
    if depth == 0 {
      return f(point.copy())
    }
    self.rule.call(node => {
      point[depth - 1] = node
      visit(depth - 1)
    })
  }
  visit(self.dimension_)
}

///|
pub fn GaussianQuadMultidimIntegrator::call(
  self : GaussianQuadMultidimIntegrator,
  f : (Array[Double]) -> Double raise,
) -> Double raise {
  self.integrate(f)
}

///|
pub fn GaussianQuadMultidimIntegrator::integrate_vector(
  self : GaussianQuadMultidimIntegrator,
  f : (Array[Double]) -> Array[Double] raise,
) -> Array[Double] raise {
  let point = Array::make(self.dimension_, 0.0)
  fn visit(depth : Int32) -> Array[Double] raise {
    if depth == 0 {
      return f(point.copy()).copy()
    }
    let last = self.order() - 1
    point[depth - 1] = self.nodes[last]
    // QuantLib's for_each discards its return value for the first term.
    let sum = visit(depth - 1)
    for node = last - 1; node >= 0; node = node - 1 {
      point[depth - 1] = self.nodes[node]
      let term = visit(depth - 1)
      @base.ql_require(
        term.length() == sum.length(),
        "quadrature integrand returned vectors of different lengths",
      )
      for j in 0..<term.length() {
        sum[j] = self.weights[node] * term[j] + sum[j]
      }
    }
    sum
  }
  visit(self.dimension_)
}

///|
pub fn GaussianQuadMultidimIntegrator::call_vector(
  self : GaussianQuadMultidimIntegrator,
  f : (Array[Double]) -> Array[Double] raise,
) -> Array[Double] raise {
  self.integrate_vector(f)
}
