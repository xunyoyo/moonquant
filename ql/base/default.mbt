// Ported from QuantLib v1.44 ql/default.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2009 StatPro Italia srl

///|
/// Information on a default-protection contract.
pub(all) struct Protection {}

///|
/// The two sides of a default-protection contract (QuantLib Protection::Side).
#derive(Eq)
pub(all) enum Side {
  Buyer
  Seller
}
