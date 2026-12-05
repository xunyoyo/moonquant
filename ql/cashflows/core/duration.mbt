// Ported from QuantLib v1.44 `ql/cashflows/duration.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2005, 2006 StatPro Italia srl
// Copyright (C) 2005 Charles Whitmore

///|
/// Scope type for duration conventions in QuantLib.
pub struct Duration {}

///|
/// Duration convention used to calculate a cash-flow duration.
#derive(Eq)
pub(all) enum DurationType {
  /// Sum of discounted cash flows without normalization by price.
  Simple
  /// Present-value-weighted average time to payment.
  Macaulay
  /// Macaulay duration adjusted for yield compounding.
  Modified
}

///|
/// Formats a duration convention using QuantLib's stream representation.
pub impl Show for DurationType with fn output(self, logger) {
  match self {
    Simple => logger.write_string("Simple")
    Macaulay => logger.write_string("Macaulay")
    Modified => logger.write_string("Modified")
  }
}
