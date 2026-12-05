// Ported from QuantLib v1.44 ql/currencies/asia.hpp and asia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005 StatPro Italia srl
// Copyright (C) 2016 Quaternion Risk Management Ltd

///|
pub type AEDCurrency = @currency.Currency

///|
pub type BDTCurrency = @currency.Currency

///|
pub type BHDCurrency = @currency.Currency

///|
pub type CNHCurrency = @currency.Currency

///|
pub type CNYCurrency = @currency.Currency

///|
pub type HKDCurrency = @currency.Currency

///|
pub type IDRCurrency = @currency.Currency

///|
pub type ILSCurrency = @currency.Currency

///|
pub type INRCurrency = @currency.Currency

///|
pub type IQDCurrency = @currency.Currency

///|
pub type IRRCurrency = @currency.Currency

///|
pub type JODCurrency = @currency.Currency

///|
pub type JPYCurrency = @currency.Currency

///|
pub type KRWCurrency = @currency.Currency

///|
pub type KWDCurrency = @currency.Currency

///|
pub type KZTCurrency = @currency.Currency

///|
pub type LKRCurrency = @currency.Currency

///|
pub type MYRCurrency = @currency.Currency

///|
pub type NPRCurrency = @currency.Currency

///|
pub type OMRCurrency = @currency.Currency

///|
pub type PHPCurrency = @currency.Currency

///|
pub type PKRCurrency = @currency.Currency

///|
pub type QARCurrency = @currency.Currency

///|
pub type SARCurrency = @currency.Currency

///|
pub type SGDCurrency = @currency.Currency

///|
pub type THBCurrency = @currency.Currency

///|
pub type TWDCurrency = @currency.Currency

///|
pub type UZSCurrency = @currency.Currency

///|
pub type VNDCurrency = @currency.Currency

///|
pub fn aed_currency() -> AEDCurrency {
  @currency.Currency::new(
    "United Arab Emirates dirham",
    "AED",
    784,
    "AED",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn bdt_currency() -> BDTCurrency {
  @currency.Currency::new(
    "Bangladesh taka",
    "BDT",
    50,
    "Bt",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn bhd_currency() -> BHDCurrency {
  @currency.Currency::new(
    "Bahraini dinar",
    "BHD",
    48,
    "BHD",
    "",
    1000,
    @math.Rounding::new(),
  )
}

///|
pub fn cnh_currency() -> CNHCurrency {
  @currency.Currency::new(
    "Chinese yuan (Hong Kong)",
    "CNH",
    156,
    "CNH",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn cny_currency() -> CNYCurrency {
  @currency.Currency::new(
    "Chinese yuan",
    "CNY",
    156,
    "Y",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn hkd_currency() -> HKDCurrency {
  @currency.Currency::new(
    "Hong Kong dollar",
    "HKD",
    344,
    "HK$",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn idr_currency() -> IDRCurrency {
  @currency.Currency::new(
    "Indonesian Rupiah",
    "IDR",
    360,
    "Rp",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn ils_currency() -> ILSCurrency {
  @currency.Currency::new(
    "Israeli shekel",
    "ILS",
    376,
    "NIS",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn inr_currency() -> INRCurrency {
  @currency.Currency::new(
    "Indian rupee",
    "INR",
    356,
    "Rs",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn iqd_currency() -> IQDCurrency {
  @currency.Currency::new(
    "Iraqi dinar",
    "IQD",
    368,
    "ID",
    "",
    1000,
    @math.Rounding::new(),
  )
}

///|
pub fn irr_currency() -> IRRCurrency {
  @currency.Currency::new(
    "Iranian rial",
    "IRR",
    364,
    "Rls",
    "",
    1,
    @math.Rounding::new(),
  )
}

///|
pub fn jod_currency() -> JODCurrency {
  @currency.Currency::new(
    "Jordanian dinar",
    "JOD",
    400,
    "JOD",
    "",
    1000,
    @math.Rounding::new(),
  )
}

///|
pub fn jpy_currency() -> JPYCurrency {
  @currency.Currency::new(
    "Japanese yen",
    "JPY",
    392,
    "\u{00A5}",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn krw_currency() -> KRWCurrency {
  @currency.Currency::new(
    "South-Korean won",
    "KRW",
    410,
    "W",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn kwd_currency() -> KWDCurrency {
  @currency.Currency::new(
    "Kuwaiti dinar",
    "KWD",
    414,
    "KD",
    "",
    1000,
    @math.Rounding::new(),
  )
}

///|
pub fn kzt_currency() -> KZTCurrency {
  @currency.Currency::new(
    "Kazakstanti Tenge",
    "KZT",
    398,
    "Kzt",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn lkr_currency() -> LKRCurrency {
  @currency.Currency::new(
    "Sri Lankan rupee",
    "LKR",
    144,
    "LKR",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn myr_currency() -> MYRCurrency {
  @currency.Currency::new(
    "Malaysian Ringgit",
    "MYR",
    458,
    "RM",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn npr_currency() -> NPRCurrency {
  @currency.Currency::new(
    "Nepal rupee",
    "NPR",
    524,
    "NRs",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn omr_currency() -> OMRCurrency {
  @currency.Currency::new(
    "Omani rial",
    "OMR",
    512,
    "OMR",
    "",
    1000,
    @math.Rounding::new(),
  )
}

///|
pub fn php_currency() -> PHPCurrency {
  @currency.Currency::new(
    "Philippine peso",
    "PHP",
    608,
    "PHP",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn pkr_currency() -> PKRCurrency {
  @currency.Currency::new(
    "Pakistani rupee",
    "PKR",
    586,
    "Rs",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn qar_currency() -> QARCurrency {
  @currency.Currency::new(
    "Qatari riyal",
    "QAR",
    634,
    "QAR",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn sar_currency() -> SARCurrency {
  @currency.Currency::new(
    "Saudi riyal",
    "SAR",
    682,
    "SRls",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn sgd_currency() -> SGDCurrency {
  @currency.Currency::new(
    "Singapore dollar",
    "SGD",
    702,
    "S$",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn thb_currency() -> THBCurrency {
  @currency.Currency::new(
    "Thai baht",
    "THB",
    764,
    "Bht",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn twd_currency() -> TWDCurrency {
  @currency.Currency::new(
    "Taiwan dollar",
    "TWD",
    901,
    "NT$",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn uzs_currency() -> UZSCurrency {
  @currency.Currency::new(
    "Uzbekistani Som",
    "UZS",
    860,
    "UZS",
    "",
    100,
    @math.Rounding::new(),
  )
}

///|
pub fn vnd_currency() -> VNDCurrency {
  @currency.Currency::new(
    "Vietnamese Dong",
    "VND",
    704,
    "",
    "",
    100,
    @math.Rounding::new(),
  )
}
