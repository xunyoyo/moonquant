// Ported from QuantLib v1.44 ql/utilities/dataformatters.hpp.
// Ported from QuantLib v1.44 ql/utilities/dataformatters.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2009 StatPro Italia srl
// Copyright (C) 2005 StatPro Italia srl

///|
pub struct NullChecker[T] {
  value : T
}

///|
/// Displays the type's null sentinel as "null" and other values using Show.
pub fn[T] checknull(value : T) -> NullChecker[T] {
  { value, }
}

///|
pub impl[T : QlNull + Eq + Show] Show for NullChecker[T] with fn output(
  self,
  out,
) {
  if is_null(self.value) {
    out.write_string("null")
  } else {
    out.write_object(self.value)
  }
}

///|
pub struct OrdinalHolder {
  n : Size
}

///|
/// Displays a size with its QuantLib ordinal suffix.
pub fn ordinal(n : Size) -> OrdinalHolder {
  { n, }
}

///|
pub impl Show for OrdinalHolder with fn output(self, out) {
  out.write_object(self.n)
  let suffix = match self.n {
    11 | 12 | 13 => "th"
    n =>
      match n % 10 {
        1 => "st"
        2 => "nd"
        3 => "rd"
        _ => "th"
      }
  }
  out.write_string(suffix)
}

///|
pub struct PowerOfTwoHolder[T] {
  n : T
}

///|
/// Displays an integer as a coefficient followed by "*2^" and an exponent.
pub fn[T] power_of_two(n : T) -> PowerOfTwoHolder[T] {
  { n, }
}

///|
pub impl[T : QlNull + Eq + Default + Shl + Shr + Show] Show for PowerOfTwoHolder[
  T,
] with fn output(self, out) {
  if is_null(self.n) {
    out.write_string("null")
    return
  }
  let mut n = self.n
  let mut power = 0
  if n != Default::default() {
    // Shifting back restores the value exactly when its low bit was zero.
    while n >> 1 << 1 == n {
      power += 1
      n = n >> 1
    }
  }
  out.write_object(n)
  out.write_string("*2^")
  out.write_object(power)
}

///|
pub struct PercentHolder {
  value : Real
}

///|
/// Displays a real as a percentage with six fractional digits by default.
pub fn percent(value : Real) -> PercentHolder {
  { value, }
}

///|
/// Displays an interest rate or spread as a percentage.
pub fn rate(value : Rate) -> PercentHolder {
  percent(value)
}

///|
/// Displays a volatility as a percentage.
pub fn volatility(value : Volatility) -> PercentHolder {
  percent(value)
}

///|
pub impl Show for PercentHolder with fn to_string(self) {
  self.format()
}

///|
/// Formats with fixed precision and space padding, as on a default C++ stream.
/// QuantLib reduces a width greater than two by two before inserting the value.
pub fn PercentHolder::format(
  self : PercentHolder,
  precision~ : Int32 = 6,
  width~ : Size = 0,
) -> String {
  let value_width = if width > 2 { width - 2 } else { width }
  if is_null(self.value) {
    return "null".pad_start(value_width, ' ')
  }
  let precision = if precision < 0 { 6 } else { precision }
  let number = format_fixed(self.value * 100.0, precision)
  number.pad_start(value_width, ' ') + " %"
}

///|
fn format_fixed(value : Double, precision : Int32) -> String {
  let bits = value.reinterpret_as_uint64()
  let sign = if bits >> 63 == 0 { "" } else { "-" }
  if value.is_nan() {
    return sign + "nan"
  }
  if !value.is_finite() {
    return sign + "inf"
  }

  let exponent_bits = ((bits >> 52) & 0x7FF).to_int()
  let fraction_bits = bits & 0x000F_FFFF_FFFF_FFFF
  let (significand, exponent) = if exponent_bits == 0 {
    (fraction_bits, -1074)
  } else {
    (fraction_bits | 0x0010_0000_0000_0000, exponent_bits - 1075)
  }
  // Every finite double is an integer times a power of two. Scale it by
  // 10^places exactly before rounding to avoid a second floating-point round.
  let places = if precision > 1074 { 1074 } else { precision }
  let scaled = @bigint.BigInt::from_uint64(significand) *
    (5 : @bigint.BigInt).pow(@bigint.BigInt::from_int(places))
  let shift = exponent + places
  let rounded = if shift >= 0 {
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
  let digits = rounded.to_string()
  if places == 0 {
    return sign + digits
  }
  let digits = digits.pad_start(places + 1, '0')
  let point = digits.length() - places
  sign +
  digits[:point].to_owned() +
  "." +
  digits[point:].to_owned() +
  "0".repeat(precision - places)
}

///|
pub struct SequenceHolder[T] {
  values : ArrayView[T]
}

///|
/// Displays an array view as a space-separated sequence.
pub fn[T] sequence(values : ArrayView[T]) -> SequenceHolder[T] {
  { values, }
}

///|
pub impl[T : Show] Show for SequenceHolder[T] with fn output(self, out) {
  out.write_iter(
    self.values.iter(),
    prefix="( ",
    suffix=")",
    sep=" ",
    trailing=true,
  )
}
