// Ported from QuantLib v1.44 `ql/math/interpolations/extrapolation.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 StatPro Italia srl

///|
test "extrapolation is disabled by default and set per instance" {
  let extrapolator = @interpolations.Extrapolator::new()
  let other = @interpolations.Extrapolator::new()
  assert_false(extrapolator.allows_extrapolation())
  extrapolator.enable_extrapolation()
  assert_true(extrapolator.allows_extrapolation())
  assert_false(other.allows_extrapolation())
  extrapolator.disable_extrapolation()
  assert_false(extrapolator.allows_extrapolation())
}

///|
test "extrapolation modifiers accept either boolean value" {
  let extrapolator = @interpolations.Extrapolator::new()
  extrapolator.enable_extrapolation(enabled=true)
  assert_true(extrapolator.allows_extrapolation())
  extrapolator.enable_extrapolation(enabled=false)
  assert_false(extrapolator.allows_extrapolation())
  extrapolator.disable_extrapolation(disabled=false)
  assert_true(extrapolator.allows_extrapolation())
  extrapolator.disable_extrapolation(disabled=true)
  assert_false(extrapolator.allows_extrapolation())
}
