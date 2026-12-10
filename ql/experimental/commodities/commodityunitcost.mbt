// Ported from QuantLib v1.44 ql/experimental/commodities/commodityunitcost.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/commodityunitcost.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
pub struct CommodityUnitCost {
  priv amount_ : @money.Money
  priv unit_of_measure_ : UnitOfMeasure
}

///|
pub fn CommodityUnitCost::new(
  amount? : @money.Money,
  unit_of_measure? : UnitOfMeasure,
) -> CommodityUnitCost raise @base.QlError {
  match (amount, unit_of_measure) {
    (None, None) =>
      { amount_: Default::default(), unit_of_measure_: UnitOfMeasure::new(), }
    (Some(amount), Some(unit)) =>
      { amount_: copy_commodity_money(amount), unit_of_measure_: unit, }
    _ => @base.ql_fail("amount and unit of measure must be provided together")
  }
}

///|
pub fn CommodityUnitCost::amount(self : CommodityUnitCost) -> @money.Money {
  copy_commodity_money(self.amount_)
}

///|
pub fn CommodityUnitCost::unitOfMeasure(
  self : CommodityUnitCost,
) -> UnitOfMeasure {
  self.unit_of_measure_
}

///|
/// Default ostream precision is six significant digits. Round the exact binary
/// value before choosing fixed or scientific notation, including carry to a new decade.
fn format_unit_price(value : Double) -> String {
  let bits = value.reinterpret_as_uint64()
  let sign = if bits >> 63 == 0 { "" } else { "-" }
  if value.is_nan() {
    return sign + "nan"
  }
  if !value.is_finite() {
    return sign + "inf"
  }
  if value == 0.0 {
    return sign + "0"
  }
  let biased = ((bits >> 52) & 0x7ff).to_int()
  let fraction = bits & 0x000f_ffff_ffff_ffff
  let (mantissa, shift) = if biased == 0 {
    (fraction, -1074)
  } else {
    (fraction | 0x0010_0000_0000_0000, biased - 1075)
  }
  let mantissa = @bigint.BigInt::from_uint64(mantissa)
  // For a negative shift, m / 2^k = (m * 5^k) / 10^k.
  let scale = if shift < 0 { -shift } else { 0 }
  let coefficient = if shift < 0 {
    mantissa * (5 : @bigint.BigInt).pow(@bigint.BigInt::from_int(scale))
  } else {
    mantissa << shift
  }
  let length = coefficient.to_string().length()
  let mut exponent = length - scale - 1
  let rounded = if length > 6 {
    let divisor = (10 : @bigint.BigInt).pow(
      @bigint.BigInt::from_int(length - 6),
    )
    let leading = coefficient / divisor
    let twice_remainder = (coefficient % divisor) << 1
    if twice_remainder > divisor ||
      (twice_remainder == divisor && (leading & 1) == 1) {
      leading + 1
    } else {
      leading
    }
  } else {
    coefficient
  }
  if rounded == 1000000 {
    exponent += 1
  }
  let digits = rounded.to_string().trim_end(chars="0")
  if exponent < -4 || exponent >= 6 {
    let decimal = if digits.length() == 1 { "" } else { ".\{digits[1:]}" }
    let exp_sign = if exponent < 0 { "-" } else { "+" }
    let magnitude = exponent.abs().to_string().pad_start(2, '0')
    "\{sign}\{digits[:1]}\{decimal}e\{exp_sign}\{magnitude}"
  } else {
    let point = exponent + 1
    if point <= 0 {
      sign + "0." + "0".repeat(-point) + digits.to_owned()
    } else if point >= digits.length() {
      sign + digits.to_owned().pad_end(point, '0')
    } else {
      "\{sign}\{digits[:point]}.\{digits[point:]}"
    }
  }
}

///|
pub fn CommodityUnitCost::format(
  self : CommodityUnitCost,
) -> String raise @base.QlError {
  "\{format_unit_price(self.amount_.value())} \{self.amount_.currency().code()}/\{self.unit_of_measure_.code()}"
}
