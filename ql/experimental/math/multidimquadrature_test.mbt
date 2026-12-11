// Ported from QuantLib v1.44 ql/experimental/math/multidimquadrature.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
test "GaussianQuadMultidimIntegrator evaluates the 3D Gauss-Hermite tensor rule" {
  let integrator = GaussianQuadMultidimIntegrator::new(3, 8)
  let normalizer = 1.0 / (2.0 * @base.M_PI).sqrt()
  let integral = integrator.call(point => {
    let density = x => normalizer * @core_math.exp(-0.5 * x * x)
    density(point[0]) * density(point[1]) * density(point[2])
  })
  @testkit.assert_golden(integral, 1.0, atol=4.0e-3, rtol=0.0)
  let second_moment = integrator.integrate(point => {
    let density = x => normalizer * @core_math.exp(-0.5 * x * x)
    point[0] *
    point[0] *
    density(point[0]) *
    density(point[1]) *
    density(point[2])
  })
  @testkit.assert_golden(second_moment, 1.0, atol=4.0e-3, rtol=0.0)
}

///|
test "GaussianQuadMultidimIntegrator vector rule preserves the first term" {
  let integrator = @math.GaussianQuadMultidimIntegrator::new(2, 2)
  let hermite = @integrals.GaussHermiteIntegration::new(2)
  let rule = @integrals.QuadratureRule::rule(hermite)
  let nodes = rule.x()
  let weight = rule.weights()[0]
  let sum = 1.0 + weight
  let moment = nodes[1] + weight * nodes[0]
  let actual = integrator.call_vector(point => [1.0, point[0] + point[1]])
  assert_eq(integrator.order(), 2)
  @testkit.assert_golden(actual[0], sum * sum, atol=1.0e-14, rtol=0.0)
  @testkit.assert_golden(actual[1], 2.0 * sum * moment, atol=1.0e-14, rtol=0.0)
}
