// Ported from QuantLib v1.44 ql/math/rounding.hpp.
// Ported from QuantLib v1.44 ql/math/rounding.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Decillion Pty(Ltd)

///|
#derive(Eq)
pub(all) enum Type {
  None
  Up
  Down
  Closest
  Floor
  Ceiling
}

///|
pub struct Rounding {
  priv precision : Int32
  priv mode : Type
  priv digit : Int32
}

///|
/// With a precision, the default mode is Closest. The no-argument constructor
/// uses None and returns inputs unchanged.
pub fn Rounding::new(
  precision? : Int32,
  type_~ : Type = if precision is Some(_) { Closest } else { None },
  digit~ : Int32 = 5,
) -> Rounding {
  { precision: precision.unwrap_or(0), mode: type_, digit, }
}

///|
pub fn Rounding::precision(self : Rounding) -> Int32 {
  self.precision
}

///|
pub fn Rounding::rounding_type(self : Rounding) -> Type {
  self.mode
}

///|
pub fn Rounding::rounding_digit(self : Rounding) -> Int32 {
  self.digit
}

///|
let rounding_powers_of_ten : ReadOnlyArray[Double] = [
  1.0e0, 1.0e1, 1.0e2, 1.0e3, 1.0e4, 1.0e5, 1.0e6, 1.0e7, 1.0e8, 1.0e9, 1.0e10, 1.0e11,
  1.0e12, 1.0e13, 1.0e14, 1.0e15, 1.0e16, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
  0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
]

///|
/// Rounds with the configured mode and decimal precision in the range 0 to 16.
pub fn Rounding::round(self : Rounding, value : Double) -> Double {
  if self.mode == None {
    return value
  }
  let multiplier = rounding_powers_of_ten[self.precision & 0x1f]
  let negative = value < 0.0
  let scaled = value.abs() * multiplier
  // modf returns a zero fractional part for infinity.
  let fraction = if scaled.is_inf() {
    0.0
  } else {
    scaled - @core_math.trunc(scaled)
  }
  let mut rounded = scaled - fraction
  let increment = match self.mode {
    None | Down => false
    Up => fraction != 0.0
    Closest => fraction >= self.digit.to_double() / 10.0
    Floor => !negative && fraction >= self.digit.to_double() / 10.0
    Ceiling => negative && fraction >= self.digit.to_double() / 10.0
  }
  if increment {
    rounded += 1.0
  }
  let result = rounded / multiplier
  if negative {
    -result
  } else {
    result
  }
}

///|
pub type UpRounding = Rounding

///|
pub fn up_rounding(precision : Int32, digit~ : Int32 = 5) -> UpRounding {
  Rounding::new(precision~, type_=Up, digit~)
}

///|
pub type DownRounding = Rounding

///|
pub fn down_rounding(precision : Int32, digit~ : Int32 = 5) -> DownRounding {
  Rounding::new(precision~, type_=Down, digit~)
}

///|
pub type ClosestRounding = Rounding

///|
pub fn closest_rounding(
  precision : Int32,
  digit~ : Int32 = 5,
) -> ClosestRounding {
  Rounding::new(precision~, type_=Closest, digit~)
}

///|
pub type CeilingTruncation = Rounding

///|
pub fn ceiling_truncation(
  precision : Int32,
  digit~ : Int32 = 5,
) -> CeilingTruncation {
  Rounding::new(precision~, type_=Ceiling, digit~)
}

///|
pub type FloorTruncation = Rounding

///|
pub fn floor_truncation(
  precision : Int32,
  digit~ : Int32 = 5,
) -> FloorTruncation {
  Rounding::new(precision~, type_=Floor, digit~)
}
