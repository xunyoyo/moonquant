// Ported from QuantLib v1.44 `ql/cashflows/rateaveraging.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Marcin Rybacki

///|
/// Interest accrual convention for multi-fixing coupons and futures.
#derive(Eq)
pub(all) enum RateAveraging {
  // Apply each sub-rate to the principal and sum the interest amounts.
  Simple
  // Apply each sub-rate to the principal and accumulated unpaid interest.
  Compound
}

///|
/// MoonBit alias for QuantLib's nested `RateAveraging::Type`.
pub type Type = RateAveraging
