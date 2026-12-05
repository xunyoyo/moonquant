// Ported from QuantLib v1.44 ql/currencies/europe.hpp and europe.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2016 Quaternion Risk Management Ltd

///|
pub type ATSCurrency = @currency.Currency

///|
pub type BEFCurrency = @currency.Currency

///|
pub type BGLCurrency = @currency.Currency

///|
pub type BGNCurrency = @currency.Currency

///|
pub type BYRCurrency = @currency.Currency

///|
pub type CHFCurrency = @currency.Currency

///|
pub type CYPCurrency = @currency.Currency

///|
pub type CZKCurrency = @currency.Currency

///|
pub type DEMCurrency = @currency.Currency

///|
pub type DKKCurrency = @currency.Currency

///|
pub type EEKCurrency = @currency.Currency

///|
pub type ESPCurrency = @currency.Currency

///|
pub type EURCurrency = @currency.Currency

///|
pub type FIMCurrency = @currency.Currency

///|
pub type FRFCurrency = @currency.Currency

///|
pub type GBPCurrency = @currency.Currency

///|
pub type GELCurrency = @currency.Currency

///|
pub type GRDCurrency = @currency.Currency

///|
pub type HRKCurrency = @currency.Currency

///|
pub type HUFCurrency = @currency.Currency

///|
pub type IEPCurrency = @currency.Currency

///|
pub type ISKCurrency = @currency.Currency

///|
pub type ITLCurrency = @currency.Currency

///|
pub type LTLCurrency = @currency.Currency

///|
pub type LUFCurrency = @currency.Currency

///|
pub type LVLCurrency = @currency.Currency

///|
pub type MKDCurrency = @currency.Currency

///|
pub type MTLCurrency = @currency.Currency

///|
pub type NLGCurrency = @currency.Currency

///|
pub type NOKCurrency = @currency.Currency

///|
pub type PLNCurrency = @currency.Currency

///|
pub type PTECurrency = @currency.Currency

///|
pub type ROLCurrency = @currency.Currency

///|
pub type RONCurrency = @currency.Currency

///|
pub type RSDCurrency = @currency.Currency

///|
pub type RUBCurrency = @currency.Currency

///|
pub type SEKCurrency = @currency.Currency

///|
pub type SITCurrency = @currency.Currency

///|
pub type SKKCurrency = @currency.Currency

///|
pub type TRLCurrency = @currency.Currency

///|
pub type TRYCurrency = @currency.Currency

///|
pub type UAHCurrency = @currency.Currency

///|
pub fn bgl_currency() -> BGLCurrency {
  @currency.Currency::new(
    "Bulgarian lev",
    "BGL",
    100,
    "lv",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn byr_currency() -> BYRCurrency {
  @currency.Currency::new(
    "Belarussian ruble",
    "BYR",
    974,
    "BR",
    "",
    1,
    @math.Rounding::new(),
  )
}

///|
pub fn chf_currency() -> CHFCurrency {
  @currency.Currency::new(
    "Swiss franc",
    "CHF",
    756,
    "SwF",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn cyp_currency() -> CYPCurrency {
  @currency.Currency::new(
    "Cyprus pound",
    "CYP",
    196,
    "£C",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn czk_currency() -> CZKCurrency {
  @currency.Currency::new(
    "Czech koruna",
    "CZK",
    203,
    "Kc",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn dkk_currency() -> DKKCurrency {
  @currency.Currency::new(
    "Danish krone",
    "DKK",
    208,
    "Dkr",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn eek_currency() -> EEKCurrency {
  @currency.Currency::new(
    "Estonian kroon",
    "EEK",
    233,
    "KR",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn eur_currency() -> EURCurrency {
  @currency.Currency::new(
    "European Euro",
    "EUR",
    978,
    "",
    "",
    100,
    @math.closest_rounding(2),
  )
}

///|
pub fn gbp_currency() -> GBPCurrency {
  @currency.Currency::new(
    "British pound sterling",
    "GBP",
    826,
    "£",
    "p",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn huf_currency() -> HUFCurrency {
  @currency.Currency::new(
    "Hungarian forint",
    "HUF",
    348,
    "Ft",
    "",
    1,
    @math.Rounding::new(),
  )
}

///|
pub fn isk_currency() -> ISKCurrency {
  @currency.Currency::new(
    "Iceland krona",
    "ISK",
    352,
    "IKr",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn ltl_currency() -> LTLCurrency {
  @currency.Currency::new(
    "Lithuanian litas",
    "LTL",
    440,
    "Lt",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn lvl_currency() -> LVLCurrency {
  @currency.Currency::new(
    "Latvian lat",
    "LVL",
    428,
    "Ls",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn mkd_currency() -> MKDCurrency {
  @currency.Currency::new(
    "Macedonian denar",
    "MKD",
    807,
    "den",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn nok_currency() -> NOKCurrency {
  @currency.Currency::new(
    "Norwegian krone",
    "NOK",
    578,
    "NKr",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn pln_currency() -> PLNCurrency {
  @currency.Currency::new(
    "Polish zloty",
    "PLN",
    985,
    "zl",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn rol_currency() -> ROLCurrency {
  @currency.Currency::new(
    "Romanian leu",
    "ROL",
    642,
    "L",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn ron_currency() -> RONCurrency {
  @currency.Currency::new(
    "Romanian new leu",
    "RON",
    946,
    "L",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn rub_currency() -> RUBCurrency {
  @currency.Currency::new(
    "Russian ruble",
    "RUB",
    643,
    "",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn sek_currency() -> SEKCurrency {
  @currency.Currency::new(
    "Swedish krona",
    "SEK",
    752,
    "kr",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn sit_currency() -> SITCurrency {
  @currency.Currency::new(
    "Slovenian tolar",
    "SIT",
    705,
    "SlT",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn trl_currency() -> TRLCurrency {
  @currency.Currency::new(
    "Turkish lira",
    "TRL",
    792,
    "TL",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn try_currency() -> TRYCurrency {
  @currency.Currency::new(
    "New Turkish lira",
    "TRY",
    949,
    "YTL",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn ats_currency() -> ATSCurrency {
  @currency.Currency::new(
    "Austrian shilling",
    "ATS",
    40,
    "",
    "",
    100,
    @math.Rounding::new(),
    triangulation_currency=eur_currency(),
  )
}

///|
pub fn bef_currency() -> BEFCurrency {
  @currency.Currency::new(
    "Belgian franc",
    "BEF",
    56,
    "",
    "",
    1,
    @math.Rounding::new(),
    triangulation_currency=eur_currency(),
  )
}

///|
pub fn dem_currency() -> DEMCurrency {
  @currency.Currency::new(
    "Deutsche mark",
    "DEM",
    276,
    "DM",
    "",
    100,
    @math.Rounding::new(),
    triangulation_currency=eur_currency(),
  )
}

///|
pub fn esp_currency() -> ESPCurrency {
  @currency.Currency::new(
    "Spanish peseta",
    "ESP",
    724,
    "Pta",
    "",
    100,
    @math.Rounding::new(),
    triangulation_currency=eur_currency(),
  )
}

///|
pub fn fim_currency() -> FIMCurrency {
  @currency.Currency::new(
    "Finnish markka",
    "FIM",
    246,
    "mk",
    "",
    100,
    @math.Rounding::new(),
    triangulation_currency=eur_currency(),
  )
}

///|
pub fn frf_currency() -> FRFCurrency {
  @currency.Currency::new(
    "French franc",
    "FRF",
    250,
    "",
    "",
    100,
    @math.Rounding::new(),
    triangulation_currency=eur_currency(),
  )
}

///|
pub fn grd_currency() -> GRDCurrency {
  @currency.Currency::new(
    "Greek drachma",
    "GRD",
    300,
    "",
    "",
    100,
    @math.Rounding::new(),
    triangulation_currency=eur_currency(),
  )
}

///|
pub fn iep_currency() -> IEPCurrency {
  @currency.Currency::new(
    "Irish punt",
    "IEP",
    372,
    "",
    "",
    100,
    @math.Rounding::new(),
    triangulation_currency=eur_currency(),
  )
}

///|
pub fn itl_currency() -> ITLCurrency {
  @currency.Currency::new(
    "Italian lira",
    "ITL",
    380,
    "L",
    "",
    1,
    @math.Rounding::new(),
    triangulation_currency=eur_currency(),
  )
}

///|
pub fn luf_currency() -> LUFCurrency {
  @currency.Currency::new(
    "Luxembourg franc",
    "LUF",
    442,
    "F",
    "",
    100,
    @math.Rounding::new(),
    triangulation_currency=eur_currency(),
  )
}

///|
pub fn mtl_currency() -> MTLCurrency {
  @currency.Currency::new(
    "Maltese lira",
    "MTL",
    470,
    "Lm",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn nlg_currency() -> NLGCurrency {
  @currency.Currency::new(
    "Dutch guilder",
    "NLG",
    528,
    "f",
    "",
    100,
    @math.Rounding::new(),
    triangulation_currency=eur_currency(),
  )
}

///|
pub fn pte_currency() -> PTECurrency {
  @currency.Currency::new(
    "Portuguese escudo",
    "PTE",
    620,
    "Esc",
    "",
    100,
    @math.Rounding::new(),
    triangulation_currency=eur_currency(),
  )
}

///|
pub fn skk_currency() -> SKKCurrency {
  @currency.Currency::new(
    "Slovak koruna",
    "SKK",
    703,
    "Sk",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn uah_currency() -> UAHCurrency {
  @currency.Currency::new(
    "Ukrainian hryvnia",
    "UAH",
    980,
    "hrn",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn rsd_currency() -> RSDCurrency {
  @currency.Currency::new(
    "Serbian dinar",
    "RSD",
    941,
    "RSD",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn hrk_currency() -> HRKCurrency {
  @currency.Currency::new(
    "Croatian kuna",
    "HRK",
    191,
    "HRK",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn bgn_currency() -> BGNCurrency {
  @currency.Currency::new(
    "Bulgarian lev",
    "BGN",
    975,
    "BGN",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn gel_currency() -> GELCurrency {
  @currency.Currency::new(
    "Georgian lari",
    "GEL",
    981,
    "GEL",
    "",
    100,
    @math.Rounding::new(),
  )
}
