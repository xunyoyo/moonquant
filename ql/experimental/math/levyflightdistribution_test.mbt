// Ported from QuantLib v1.44 ql/experimental/math/levyflightdistribution.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Andres Hernandez

///|
test "Levy flight PDF and parameter round-trip" {
  let distribution = LevyFlightDistribution::new(xm=2.0, alpha=3.0)
  assert_eq(distribution.call(1.0), 0.0)
  @testkit.assert_golden(distribution.call(2.0), 1.5, atol=1.0e-15, rtol=0.0)
  assert_eq(distribution.param().xm(), 2.0)
  assert_eq(distribution.param().alpha(), 3.0)
}
