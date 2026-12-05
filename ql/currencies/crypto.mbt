// Ported from QuantLib v1.44 ql/currencies/crypto.hpp and crypto.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005 StatPro Italia srl

///|
pub type BTCCurrency = @currency.Currency

///|
pub type ETHCurrency = @currency.Currency

///|
pub type ETCCurrency = @currency.Currency

///|
pub type BCHCurrency = @currency.Currency

///|
pub type XRPCurrency = @currency.Currency

///|
pub type LTCCurrency = @currency.Currency

///|
pub type DASHCurrency = @currency.Currency

///|
pub type ZECCurrency = @currency.Currency

///|
pub fn btc_currency() -> BTCCurrency {
  @currency.Currency::new(
    "Bitcoin",
    "BTC",
    10000,
    "BTC",
    "",
    100000,
    @math.Rounding::new(),
  )
}

///|
pub fn eth_currency() -> ETHCurrency {
  @currency.Currency::new(
    "Ethereum",
    "ETH",
    10001,
    "ETH",
    "",
    100000,
    @math.Rounding::new(),
  )
}

///|
pub fn etc_currency() -> ETCCurrency {
  @currency.Currency::new(
    "Ethereum Classic",
    "ETC",
    10002,
    "ETC",
    "",
    100000,
    @math.Rounding::new(),
  )
}

///|
pub fn bch_currency() -> BCHCurrency {
  @currency.Currency::new(
    "Bitcoin Cash",
    "BCH",
    10003,
    "BCH",
    "",
    100000,
    @math.Rounding::new(),
  )
}

///|
pub fn xrp_currency() -> XRPCurrency {
  @currency.Currency::new(
    "Ripple",
    "XRP",
    10004,
    "XRP",
    "",
    100000,
    @math.Rounding::new(),
  )
}

///|
pub fn ltc_currency() -> LTCCurrency {
  @currency.Currency::new(
    "Litecoin",
    "LTC",
    10005,
    "LTC",
    "",
    100000,
    @math.Rounding::new(),
  )
}

///|
pub fn dash_currency() -> DASHCurrency {
  @currency.Currency::new(
    "Dash coin",
    "DASH",
    10006,
    "DASH",
    "",
    100000,
    @math.Rounding::new(),
  )
}

///|
pub fn zec_currency() -> ZECCurrency {
  @currency.Currency::new(
    "Zcash",
    "ZEC",
    10007,
    "ZEC",
    "",
    100000,
    @math.Rounding::new(),
  )
}
