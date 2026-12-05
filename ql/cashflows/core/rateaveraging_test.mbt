// Ported from QuantLib v1.44 `ql/cashflows/rateaveraging.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Marcin Rybacki

///|
test "RateAveraging exposes two distinct conventions through Type" {
  let simple : @core.Type = @core.RateAveraging::Simple
  let compound : @core.RateAveraging = @core.Type::Compound
  assert_true(simple is Simple)
  assert_true(compound is Compound)
  assert_true(simple != compound)
}
