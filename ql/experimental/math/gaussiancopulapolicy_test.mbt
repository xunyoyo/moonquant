// Ported from QuantLib v1.44 ql/experimental/math/gaussiancopulapolicy.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/gaussiancopulapolicy.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
test "Gaussian copula policy counts systemic and idiosyncratic factors" {
  let policy = @math.GaussianCopulaPolicy::new(
    factor_weights=[[0.2], [0.5]],
    init_traits=42,
  )
  assert_eq(policy.num_factors(), 3)
  assert_eq(policy.get_init_traits(), 0)
  assert_eq(policy.cumulative_y(0.0, 1), 0.5)
  assert_eq(policy.cumulative_z(0.0), 0.5)
  assert_eq(policy.inverse_cumulative_y(0.5, 1), 0.0)
  assert_eq(policy.inverse_cumulative_z(0.5), 0.0)
  assert_eq(policy.inverse_cumulative_density(0.5, 0), 0.0)
  assert_eq(policy.all_factor_cumul_inverter([0.5, 0.5, 0.5]), [0.0, 0.0, 0.0])
  @testkit.assert_golden(
    policy.density([0.0, 0.0]),
    1.0 / @base.M_TWOPI,
    atol=1.0e-15,
    rtol=0.0,
  )
  let normalized = Ok(@math.GaussianCopulaPolicy::new(factor_weights=[[1.0]])) catch {
    error => Err(error)
  }
  assert_true(
    normalized
    is Err(@base.QlError::Requirement("Non normal random factor combination.")),
  )
}
