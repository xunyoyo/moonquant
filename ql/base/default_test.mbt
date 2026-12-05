// Ported from QuantLib v1.44 ql/default.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2009 StatPro Italia srl

///|
test "default protection sides are distinct" {
  let buyer : @base.Side = Buyer
  let seller : @base.Side = Seller
  assert_true(buyer != seller)
}
