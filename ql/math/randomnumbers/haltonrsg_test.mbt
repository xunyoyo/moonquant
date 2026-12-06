// Ported from QuantLib v1.44 ql/math/randomnumbers/haltonrsg.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano

///|
test "HaltonRsg generates the initial prime-base radical inverses" {
  let rsg = HaltonRsg::new(3, random_start=false)
  assert_eq(rsg.dimension(), 3)
  assert_eq(rsg.lastSequence().value, [0.0, 0.0, 0.0])
  @testkit.assert_close_fraction(rsg.nextSequence().value[0], 0.5, 1.0e-15)
  @testkit.assert_close_fraction(
    rsg.lastSequence().value[1],
    1.0 / 3.0,
    1.0e-15,
  )
  assert_eq(rsg.nextSequence().value, [0.25, 2.0 / 3.0, 0.4])
}
