// Ported from QuantLib v1.44 ql/currencies/africa.hpp and africa.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005 StatPro Italia srl
// Copyright (C) 2016 Quaternion Risk Management Ltd
// Copyright (C) 2023 Skandinaviska Enskilda Banken AB (publ)

///|
pub type AOACurrency = @currency.Currency

///|
pub type BWPCurrency = @currency.Currency

///|
pub type EGPCurrency = @currency.Currency

///|
pub type ETBCurrency = @currency.Currency

///|
pub type GHSCurrency = @currency.Currency

///|
pub type KESCurrency = @currency.Currency

///|
pub type MADCurrency = @currency.Currency

///|
pub type MURCurrency = @currency.Currency

///|
pub type NGNCurrency = @currency.Currency

///|
pub type TNDCurrency = @currency.Currency

///|
pub type UGXCurrency = @currency.Currency

///|
pub type XOFCurrency = @currency.Currency

///|
pub type ZARCurrency = @currency.Currency

///|
pub type ZMWCurrency = @currency.Currency

///|
pub fn aoa_currency() -> AOACurrency {
  @currency.Currency::new(
    "Angolan kwanza",
    "AOA",
    973,
    "AOA",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn bwp_currency() -> BWPCurrency {
  @currency.Currency::new(
    "Botswanan pula",
    "BWP",
    72,
    "P",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn egp_currency() -> EGPCurrency {
  @currency.Currency::new(
    "Egyptian pound",
    "EGP",
    818,
    "EGP",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn etb_currency() -> ETBCurrency {
  @currency.Currency::new(
    "Ethiopian birr",
    "ETB",
    230,
    "ETB",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn ghs_currency() -> GHSCurrency {
  @currency.Currency::new(
    "Ghanaian cedi",
    "GHS",
    936,
    "GHS",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn kes_currency() -> KESCurrency {
  @currency.Currency::new(
    "Kenyan shilling",
    "KES",
    404,
    "KES",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn mad_currency() -> MADCurrency {
  @currency.Currency::new(
    "Moroccan dirham",
    "MAD",
    504,
    "MAD",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn mur_currency() -> MURCurrency {
  @currency.Currency::new(
    "Mauritian rupee",
    "MUR",
    480,
    "MUR",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn ngn_currency() -> NGNCurrency {
  @currency.Currency::new(
    "Nigerian Naira",
    "NGN",
    566,
    "N",
    "K",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn tnd_currency() -> TNDCurrency {
  @currency.Currency::new(
    "Tunisian dinar",
    "TND",
    788,
    "TND",
    "",
    1000,
    @math.Rounding::new(),
  )
}

///|
pub fn ugx_currency() -> UGXCurrency {
  @currency.Currency::new(
    "Ugandan shilling",
    "UGX",
    800,
    "UGX",
    "",
    1,
    @math.Rounding::new(),
  )
}

///|
pub fn xof_currency() -> XOFCurrency {
  @currency.Currency::new(
    "West African CFA franc",
    "XOF",
    952,
    "XOF",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn zar_currency() -> ZARCurrency {
  @currency.Currency::new(
    "South-African rand",
    "ZAR",
    710,
    "R",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn zmw_currency() -> ZMWCurrency {
  @currency.Currency::new(
    "Zambian kwacha",
    "ZMW",
    967,
    "ZMW",
    "",
    100,
    @math.Rounding::new(),
  )
}
