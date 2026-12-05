// Ported from QuantLib v1.44 ql/math/integrals/exponentialintegrals.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Klaus Spanderen

///|
test "real exponential integrals agree with reference values" {
  assert_eq(@integrals.si(0.0), 0.0)
  @testkit.assert_golden(
    @integrals.si(1.0),
    0.9460830703671830,
    atol=0.0,
    rtol=1.0e-14,
  )
  @testkit.assert_golden(
    @integrals.si(-1.0),
    -0.9460830703671830,
    atol=0.0,
    rtol=1.0e-14,
  )
  @testkit.assert_golden(
    @integrals.si(4.0),
    1.7582031389490531,
    atol=0.0,
    rtol=1.0e-14,
  )
  @testkit.assert_golden(
    @integrals.si(10.0),
    1.6583475942188741,
    atol=0.0,
    rtol=1.0e-14,
  )
  @testkit.assert_golden(
    @integrals.ci(1.0),
    0.3374039229009681,
    atol=0.0,
    rtol=1.0e-14,
  )
  @testkit.assert_golden(
    @integrals.ci(4.0),
    -0.1409816978869304,
    atol=0.0,
    rtol=1.0e-14,
  )
  @testkit.assert_golden(
    @integrals.ci(10.0),
    -0.0454564330044554,
    atol=0.0,
    rtol=1.0e-14,
  )
  let ci_zero = @integrals.ci(0.0)
  assert_true(ci_zero.is_neg_inf())
}

///|
test "real exponential integrals stay accurate across the four-unit boundary" {
  let si_at_boundary = 1.7582031389490531
  let ci_at_boundary = -0.1409816978869304
  for x in [3.999999, 4.000001] {
    assert_true((@integrals.si(x) - si_at_boundary).abs() < 2.0e-7)
    assert_true((@integrals.ci(x) - ci_at_boundary).abs() < 2.0e-7)
  }
}

///|
test "cosine integral rejects negative real arguments" {
  let result = Ok(@integrals.ci(-1.0)) catch { error => Err(error) }
  assert_true(result is Err(@base.QlError::Requirement(_)))
}
