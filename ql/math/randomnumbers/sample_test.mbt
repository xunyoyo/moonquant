// Ported from QuantLib v1.44 ql/methods/montecarlo/sample.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
test "Sample stores and exposes writable values and weights" {
  let sample = @randomnumbers.Sample::new([1, 2], -0.25)
  assert_eq(sample.value, [1, 2])
  assert_eq(sample.weight, -0.25)

  sample.value = [3]
  sample.weight = 0.0
  assert_eq(sample.value, [3])
  assert_eq(sample.weight, 0.0)
}
