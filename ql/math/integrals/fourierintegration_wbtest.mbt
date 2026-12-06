// Ported from QuantLib v1.44 ql/math/integrals/fourierintegration.hpp.
// Ported from QuantLib v1.44 ql/math/integrals/fourierintegration.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2008 Klaus Spanderen
// Copyright (C) 2007 StatPro Italia srl

///|
test "FourierIntegration reads the explicit bound twice for finite rules" {
  let integration = FourierIntegration::gauss_kronrod(1.0e-10)
  let mut reads = 0
  let result = integration.calculate(1.0, _ => 1.0, max_bound=() => {
    reads += 1
    reads.to_double()
  })
  assert_eq(reads, 2)
  assert_true((result - 2.0).abs() < 1.0e-12)
  assert_true(integration.is_adaptive_integration())
  assert_eq(integration.number_of_evaluations(), 15)
}

///|
test "FourierIntegration uses the reflected substitution for discrete rules" {
  let integration = FourierIntegration::discrete_trapezoid(evaluations=32)
  let mut reads = 0
  let samples : Array[Double] = []
  let result = integration.calculate(
    1.0,
    x => {
      samples.push(x)
      @core_math.exp(-x)
    },
    max_bound=() => {
      reads += 1
      @base.null()
    },
  )
  assert_eq(reads, 1)
  assert_eq(samples[0], 0.0)
  assert_true((result - (1.0 - 0.5 / 31.0)).abs() < 1.0e-12)
  assert_false(integration.is_adaptive_integration())
  assert_eq(integration.number_of_evaluations(), 32)
}

///|
test "FourierIntegration ignores the bound for Gaussian quadrature" {
  let integration = FourierIntegration::gauss_legendre(integration_order=16)
  let result = integration.calculate(1.0, x => @core_math.exp(-x), max_bound=() => {
    @base.ql_fail("the bound callback should be unused")
  })
  assert_true((result - 1.0).abs() < 1.0e-12)
  assert_false(integration.is_adaptive_integration())
  assert_eq(integration.number_of_evaluations(), 16)
}

///|
test "FourierIntegration scales exp-sinh integration" {
  let integration = FourierIntegration::exp_sinh()
  let result = integration.calculate(1.0, x => @core_math.exp(-x), scaling=2.5)
  assert_true((result - 1.0).abs() < 1.0e-8)
  assert_true(integration.is_adaptive_integration())
  assert_true(integration.number_of_evaluations() > 0)
}

///|
test "FourierIntegration finds the Andersen-Piterbarg limit with Brent" {
  let epsilon = @core_math.exp(-2.0) / 2.0
  let u = FourierIntegration::andersen_piterbarg_integration_limit(
    1.0, epsilon, 0.25, 1.0,
  )
  assert_true(u > 2.0)
  assert_true(
    (0.125 * u * u + @core_math.ln(u) + @core_math.ln(epsilon)).abs() < 1.0e-12,
  )
  let fallback = FourierIntegration::andersen_piterbarg_integration_limit(
    1.0, epsilon, 0.0, 1.0,
  )
  assert_true((fallback - 2.0).abs() < 1.0e-12)
}
