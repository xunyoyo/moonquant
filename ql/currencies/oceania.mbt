// Ported from QuantLib v1.44 ql/currencies/oceania.hpp and oceania.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005 StatPro Italia srl

///|
pub type AUDCurrency = @currency.Currency

///|
pub type NZDCurrency = @currency.Currency

///|
pub fn aud_currency() -> AUDCurrency {
  @currency.Currency::new(
    "Australian dollar",
    "AUD",
    36,
    "A$",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn nzd_currency() -> NZDCurrency {
  @currency.Currency::new(
    "New Zealand dollar",
    "NZD",
    554,
    "NZ$",
    "",
    100,
    @math.Rounding::new(),
  )
}
