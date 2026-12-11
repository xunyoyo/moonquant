// Ported from QuantLib v1.44 ql/experimental/math/convolvedstudentt.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/convolvedstudentt.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
test "Behrens-Fisher convolution preserves the Cauchy scale and inverse symmetry" {
  let distribution = @math.CumulativeBehrensFisher::new(
    degrees_freedom=[1, 1],
    factors=[0.25, -0.75],
  )
  let inverse = @math.InverseCumulativeBehrensFisher::new(
    degrees_freedom=[1, 1],
    factors=[0.25, -0.75],
  )
  assert_eq(distribution.degree_freedom(), [1, 1])
  assert_eq(distribution.factors(), [0.25, -0.75])
  assert_eq(distribution.call(0.0), 0.5)
  assert_eq(inverse.call(0.5), 0.0)
  @testkit.assert_golden(
    distribution.density(1.0),
    0.5 / @base.M_PI,
    atol=1.0e-14,
    rtol=0.0,
  )
  @testkit.assert_golden(distribution.call(1.0), 0.75, atol=1.0e-14, rtol=0.0)
  @testkit.assert_golden(inverse.call(0.75), 1.0, atol=1.0e-6, rtol=0.0)
  @testkit.assert_golden(inverse.call(0.25), -1.0, atol=1.0e-6, rtol=0.0)
}

///|
test "Behrens-Fisher zero coefficient drops the corresponding Student polynomial" {
  let convolved = @math.CumulativeBehrensFisher::new(degrees_freedom=[7, 5], factors=[
    0.0, -1.0,
  ])
  let density = @distributions.StudentDistribution::new(5)
  let cumulative = @distributions.CumulativeStudentDistribution::new(5)
  for x in [-2.0, -0.5, 0.0, 0.5, 2.0] {
    @testkit.assert_golden(
      convolved.call(x),
      cumulative.evaluate(x),
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      convolved.density(x),
      density.evaluate(x),
      atol=1.0e-12,
      rtol=0.0,
    )
  }
}
