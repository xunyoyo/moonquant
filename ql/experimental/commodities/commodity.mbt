// Ported from QuantLib v1.44 ql/experimental/commodities/commodity.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/commodity.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
#derive(Eq)
pub(all) enum Level {
  Info
  Warning
  Error
  Fatal
}

///|
pub(all) struct PricingError {
  error_level : Level
  trade_id : String
  error : String
  detail : String
}

///|
pub fn PricingError::new(
  error_level : Level,
  error : String,
  detail~ : String = "",
) -> PricingError {
  { error_level, trade_id: "", error, detail, }
}

///|
pub impl Show for PricingError with fn output(self, out) {
  let prefix = match self.error_level {
    Info => "info: "
    Warning => "warning: "
    Error => "*** error: "
    Fatal => "*** fatal: "
  }
  out.write_string(prefix)
  out.write_string(self.error)
  if !self.detail.is_empty() {
    out.write_string(": ")
    out.write_string(self.detail)
  }
}

///|
pub type PricingErrors = Array[PricingError]

///|
pub fn format_pricing_errors(errors : PricingErrors) -> String {
  if errors.is_empty() {
    return ""
  }
  let out = StringBuilder::StringBuilder()
  out.write_string("*** pricing errors\n")
  for error in errors {
    Show::output(error, out)
    out.write_char('\n')
  }
  out.to_string()
}

///|
/// QuantLib's commodity.hpp uses std::map<std::string, ext::any> for
/// SecondaryCosts (std::any in v1.44). D0281 defers UnitCost until
/// CommodityUnitCost is ported. Other describes a value skipped by calculation.
pub(all) enum SecondaryCost {
  Amount(@money.Money)
  Other(String)
}

///|
pub type SecondaryCosts = Map[String, SecondaryCost]

///|
pub type SecondaryCostAmounts = @sorted_map.SortedMap[String, @money.Money]

///|
pub fn format_secondary_cost_amounts(
  amounts : SecondaryCostAmounts,
) -> String raise @base.QlError {
  let out = StringBuilder::StringBuilder()
  out.write_string("secondary costs\n")
  let mut currency_code = ""
  let mut total = 0.0
  for name, money in amounts.iter2() {
    let amount = money.value()
    if currency_code.is_empty() {
      currency_code = money.currency().code()
    }
    total += amount
    out.write_string(name)
    let padding = 28 - @utf8.encode(name[:]).length()
    if padding > 0 {
      out.write_string(" ".repeat(padding))
    }
    out.write_string(format_commodity_amount(amount, 12))
    out.write_string(" \{currency_code}\n")
  }
  out.write_string("total".pad_end(28, ' '))
  out.write_string(format_commodity_amount(total, 12))
  out.write_string(" \{currency_code}\n")
  out.to_string()
}

///|
fn copy_commodity_money(amount : @money.Money) -> @money.Money {
  @money.Money::new(amount.currency(), amount.value())
}

///|
/// Formats IEEE-754 values with two decimal places and ties-to-even rounding.
fn format_commodity_amount(value : Double, width : Int32) -> String {
  let bits = value.reinterpret_as_uint64()
  let sign = if bits >> 63 == 0 { "" } else { "-" }
  if value.is_nan() {
    return (sign + "nan").pad_start(width, ' ')
  }
  if !value.is_finite() {
    return (sign + "inf").pad_start(width, ' ')
  }
  let exponent_bits = ((bits >> 52) & 0x7FF).to_int()
  let fraction = bits & 0x000F_FFFF_FFFF_FFFF
  let (significand, exponent) = if exponent_bits == 0 {
    (fraction, -1074)
  } else {
    (fraction | 0x0010_0000_0000_0000, exponent_bits - 1075)
  }
  // Scale exactly by 100 (= 25 * 2^2) before rounding to cents.
  let scaled = @bigint.BigInt::from_uint64(significand * 25UL)
  let shift = exponent + 2
  let cents = if shift >= 0 {
    scaled << shift
  } else {
    let quotient = scaled >> -shift
    let remainder = scaled - (quotient << -shift)
    let halfway = (1 : @bigint.BigInt) << (-shift - 1)
    if remainder > halfway || (remainder == halfway && (quotient & 1) == 1) {
      quotient + 1
    } else {
      quotient
    }
  }
  let digits = cents.to_string().pad_start(3, '0')
  let point = digits.length() - 2
  let amount = "\{sign}\{digits[:point]}.\{digits[point:]}"
  amount.pad_start(width, ' ')
}

///|
/// Shared protected state for the C++ abstract Commodity base class.
pub struct CommodityBase {
  priv instrument_base_ : @valuation.InstrumentBase
  priv mut secondary_costs_ : SecondaryCosts?
  priv mut pricing_errors_ : PricingErrors
  priv mut secondary_cost_amounts_ : SecondaryCostAmounts
}

///|
pub fn CommodityBase::new(
  secondary_costs : SecondaryCosts?,
) -> CommodityBase raise @base.QlError {
  {
    instrument_base_: @valuation.InstrumentBase::new(),
    secondary_costs_: secondary_costs,
    pricing_errors_: [],
    secondary_cost_amounts_: @sorted_map.SortedMap([]),
  }
}

///|
pub fn CommodityBase::instrument_base(
  self : CommodityBase,
) -> @valuation.InstrumentBase {
  self.instrument_base_
}

///|
/// Returns the shared map or None for a null pointer. The C++ const reference
/// applies to the shared pointer, and its pointee remains mutable.
pub fn CommodityBase::secondary_costs(self : CommodityBase) -> SecondaryCosts? {
  self.secondary_costs_
}

///|
/// Rebinds the protected secondaryCosts_ pointer on an existing commodity.
pub fn CommodityBase::set_secondary_costs(
  self : CommodityBase,
  costs : SecondaryCosts?,
) -> Unit {
  self.secondary_costs_ = costs
}

///|
/// Returns a snapshot of the protected amounts map (K0033).
pub fn CommodityBase::secondary_cost_amounts(
  self : CommodityBase,
) -> SecondaryCostAmounts {
  let snapshot = @sorted_map.SortedMap([])
  for key, value in self.secondary_cost_amounts_.iter2() {
    snapshot.set(key, copy_commodity_money(value))
  }
  snapshot
}

///|
/// Clears the protected amounts map before a derived commodity recalculates it.
pub fn CommodityBase::clear_secondary_cost_amounts(
  self : CommodityBase,
) -> Unit {
  self.secondary_cost_amounts_ = @sorted_map.SortedMap([])
}

///|
/// Updates a protected calculated secondary cost amount.
pub fn CommodityBase::set_secondary_cost_amount(
  self : CommodityBase,
  name : String,
  amount : @money.Money,
) -> Unit {
  self.secondary_cost_amounts_.set(name, copy_commodity_money(amount))
}

///|
/// Returns a snapshot of the protected pricing error list (K0033).
pub fn CommodityBase::pricing_errors(self : CommodityBase) -> PricingErrors {
  self.pricing_errors_.copy()
}

///|
/// Clears the protected pricingErrors_ list before repricing.
pub fn CommodityBase::clear_pricing_errors(self : CommodityBase) -> Unit {
  self.pricing_errors_ = []
}

///|
/// Appends a complete record to the protected pricingErrors_ list.
pub fn CommodityBase::append_pricing_error(
  self : CommodityBase,
  error : PricingError,
) -> Unit {
  self.pricing_errors_.push(error)
}

///|
/// Records a pricing error, matching the C++ const method's mutable state.
pub fn CommodityBase::add_pricing_error(
  self : CommodityBase,
  error_level : Level,
  error : String,
  detail~ : String = "",
) -> Unit {
  self.append_pricing_error(PricingError::new(error_level, error, detail~))
}

///|
/// Commodity extends Instrument and stores the shared state in CommodityBase.
pub(open) trait Commodity: @valuation.Instrument {
  fn commodity_base(Self) -> CommodityBase
}

///|
pub fn[T : Commodity] secondary_costs(commodity : T) -> SecondaryCosts? {
  commodity.commodity_base().secondary_costs()
}

///|
pub fn[T : Commodity] secondary_cost_amounts(
  commodity : T,
) -> SecondaryCostAmounts {
  commodity.commodity_base().secondary_cost_amounts()
}

///|
pub fn[T : Commodity] pricing_errors(commodity : T) -> PricingErrors {
  commodity.commodity_base().pricing_errors()
}

///|
pub fn[T : Commodity] add_pricing_error(
  commodity : T,
  error_level : Level,
  error : String,
  detail~ : String = "",
) -> Unit {
  commodity.commodity_base().add_pricing_error(error_level, error, detail~)
}
