// Ported from QuantLib v1.44 ql/currencies/america.hpp and america.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2008 StatPro Italia srl
// Copyright (C) 2016 Quaternion Risk Management Ltd

///|
pub type ARSCurrency = @currency.Currency

///|
pub type BRLCurrency = @currency.Currency

///|
pub type CADCurrency = @currency.Currency

///|
pub type CLFCurrency = @currency.Currency

///|
pub type CLPCurrency = @currency.Currency

///|
pub type COPCurrency = @currency.Currency

///|
pub type COUCurrency = @currency.Currency

///|
pub type MXNCurrency = @currency.Currency

///|
pub type MXVCurrency = @currency.Currency

///|
pub type PEHCurrency = @currency.Currency

///|
pub type PEICurrency = @currency.Currency

///|
pub type PENCurrency = @currency.Currency

///|
pub type TTDCurrency = @currency.Currency

///|
pub type USDCurrency = @currency.Currency

///|
pub type UYUCurrency = @currency.Currency

///|
pub type VEBCurrency = @currency.Currency

///|
pub fn ars_currency() -> ARSCurrency {
  @currency.Currency::new(
    "Argentinian peso",
    "ARS",
    32,
    "",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn brl_currency() -> BRLCurrency {
  @currency.Currency::new(
    "Brazilian real",
    "BRL",
    986,
    "R$",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn cad_currency() -> CADCurrency {
  @currency.Currency::new(
    "Canadian dollar",
    "CAD",
    124,
    "Can$",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn clf_currency() -> CLFCurrency {
  @currency.Currency::new(
    "Unidad de Fomento (funds code)",
    "CLF",
    990,
    "CLF",
    "",
    1,
    @math.Rounding::new(),
  )
}

///|
pub fn clp_currency() -> CLPCurrency {
  @currency.Currency::new(
    "Chilean peso",
    "CLP",
    152,
    "Ch$",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn cop_currency() -> COPCurrency {
  @currency.Currency::new(
    "Colombian peso",
    "COP",
    170,
    "Col$",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn cou_currency() -> COUCurrency {
  @currency.Currency::new(
    "Unidad de Valor Real (UVR) (funds code)",
    "COU",
    970,
    "COU",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn mxn_currency() -> MXNCurrency {
  @currency.Currency::new(
    "Mexican peso",
    "MXN",
    484,
    "Mex$",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn mxv_currency() -> MXVCurrency {
  @currency.Currency::new(
    "Mexican Unidad de Inversion",
    "MXV",
    979,
    "MXV",
    "",
    1,
    @math.Rounding::new(),
  )
}

///|
pub fn peh_currency() -> PEHCurrency {
  @currency.Currency::new(
    "Peruvian sol",
    "PEH",
    999,
    "S./",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn pei_currency() -> PEICurrency {
  @currency.Currency::new(
    "Peruvian inti",
    "PEI",
    998,
    "I/.",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn pen_currency() -> PENCurrency {
  @currency.Currency::new(
    "Peruvian nuevo sol",
    "PEN",
    604,
    "S/.",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn ttd_currency() -> TTDCurrency {
  @currency.Currency::new(
    "Trinidad & Tobago dollar",
    "TTD",
    780,
    "TT$",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn usd_currency() -> USDCurrency {
  @currency.Currency::new(
    "U.S. dollar",
    "USD",
    840,
    "$",
    "\u{00A2}",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn uyu_currency() -> UYUCurrency {
  @currency.Currency::new(
    "Uruguayan peso",
    "UYU",
    858,
    "UYU",
    "",
    1,
    @math.Rounding::new(),
  )
}

///|
pub fn veb_currency() -> VEBCurrency {
  @currency.Currency::new(
    "Venezuelan bolivar",
    "VEB",
    862,
    "Bs",
    "",
    100,
    @math.Rounding::new(),
  )
}
