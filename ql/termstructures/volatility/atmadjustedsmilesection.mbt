// Ported from QuantLib v1.44 ql/termstructures/volatility/atmadjustedsmilesection.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/atmadjustedsmilesection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Peter Caspers

///|
pub struct AtmAdjustedSmileSection {
  source_ : &SmileSection
  adjustment_ : Double
  atm_level_ : Double
}

///|
pub fn AtmAdjustedSmileSection::new(
  source : &SmileSection,
  atm? : Double,
  recenter_smile? : Bool,
) -> AtmAdjustedSmileSection raise @base.QlError {
  let atm_level = match atm {
    Some(level) if !@base.is_null(level) => level
    _ => source.atm_level()
  }
  let adjustment = if recenter_smile.unwrap_or(false) &&
    atm_level != @base.QL_MAX_REAL &&
    source.atm_level() != @base.QL_MAX_REAL {
    source.atm_level() - atm_level
  } else {
    0.0
  }
  { source_: source, adjustment_: adjustment, atm_level_: atm_level, }
}

///|
pub fn AtmAdjustedSmileSection::adjusted_strike(
  self : AtmAdjustedSmileSection,
  strike : Double,
) -> Double {
  strike + self.adjustment_
}

///|
pub fn AtmAdjustedSmileSection::base(
  self : AtmAdjustedSmileSection,
) -> SmileSectionBase {
  self.source_.base()
}

///|
pub fn AtmAdjustedSmileSection::min_strike(
  self : AtmAdjustedSmileSection,
) -> Double {
  self.source_.min_strike()
}

///|
pub fn AtmAdjustedSmileSection::max_strike(
  self : AtmAdjustedSmileSection,
) -> Double {
  self.source_.max_strike()
}

///|
pub fn AtmAdjustedSmileSection::atm_level(
  self : AtmAdjustedSmileSection,
) -> Double {
  self.atm_level_
}

///|
impl @observe.Observable for AtmAdjustedSmileSection with fn node(self) {
  @observe.Observable::node(self.source_)
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn base(self) {
  self.source_.base()
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn min_strike(self) {
  self.source_.min_strike()
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn max_strike(self) {
  self.source_.max_strike()
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn atm_level(self) raise @base.QlError {
  self.atm_level_
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  self.source_.volatility(self.adjusted_strike(strike))
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn variance_impl(
  self,
  strike,
) raise @base.QlError {
  self.source_.variance(self.adjusted_strike(strike))
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn exercise_date(self) {
  self.source_.exercise_date()
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn exercise_time(self) raise @base.QlError {
  self.source_.exercise_time()
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn reference_date(self) raise @base.QlError {
  self.source_.reference_date()
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn day_counter(self) {
  self.source_.day_counter()
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn volatility_type(self) {
  self.source_.volatility_type()
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn shift(self) {
  self.source_.shift()
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn option_price(
  self,
  strike,
  option_type?,
  discount?,
) raise @base.QlError {
  self.source_.option_price(
    self.adjusted_strike(strike),
    option_type=option_type.unwrap_or(Call),
    discount=discount.unwrap_or(1.0),
  )
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn digital_option_price(
  self,
  strike,
  option_type?,
  discount?,
  gap?,
) raise @base.QlError {
  self.source_.digital_option_price(
    self.adjusted_strike(strike),
    option_type=option_type.unwrap_or(Call),
    discount=discount.unwrap_or(1.0),
    gap=gap.unwrap_or(1.0e-5),
  )
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn vega(
  self,
  strike,
  discount?,
) raise @base.QlError {
  self.source_.vega(
    self.adjusted_strike(strike),
    discount=discount.unwrap_or(1.0),
  )
}

///|
pub impl SmileSection for AtmAdjustedSmileSection with fn density(
  self,
  strike,
  discount?,
  gap?,
) raise @base.QlError {
  self.source_.density(
    self.adjusted_strike(strike),
    discount=discount.unwrap_or(1.0),
    gap=gap.unwrap_or(1.0e-4),
  )
}
