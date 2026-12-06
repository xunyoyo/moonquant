// Ported from QuantLib v1.44 ql/termstructures/volatility/atmsmilesection.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/atmsmilesection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Peter Caspers

///|
pub struct AtmSmileSection {
  source_ : &SmileSection
  atm_level_ : Double
}

///|
pub fn AtmSmileSection::new(
  source : &SmileSection,
  atm? : Double,
) -> AtmSmileSection raise @base.QlError {
  let level = match atm {
    Some(level) if !@base.is_null(level) => level
    _ => source.atm_level()
  }
  { source_: source, atm_level_: level, }
}

///|
pub fn AtmSmileSection::base(self : AtmSmileSection) -> SmileSectionBase {
  self.source_.base()
}

///|
pub fn AtmSmileSection::min_strike(self : AtmSmileSection) -> Double {
  self.source_.min_strike()
}

///|
pub fn AtmSmileSection::max_strike(self : AtmSmileSection) -> Double {
  self.source_.max_strike()
}

///|
pub fn AtmSmileSection::atm_level(self : AtmSmileSection) -> Double {
  self.atm_level_
}

///|
impl @observe.Observable for AtmSmileSection with fn node(self) {
  @observe.Observable::node(self.source_)
}

///|
pub impl SmileSection for AtmSmileSection with fn base(self) {
  self.source_.base()
}

///|
pub impl SmileSection for AtmSmileSection with fn min_strike(self) {
  self.source_.min_strike()
}

///|
pub impl SmileSection for AtmSmileSection with fn max_strike(self) {
  self.source_.max_strike()
}

///|
pub impl SmileSection for AtmSmileSection with fn atm_level(self) raise @base.QlError {
  self.atm_level_
}

///|
pub impl SmileSection for AtmSmileSection with fn volatility_impl(self, strike) raise @base.QlError {
  self.source_.volatility(strike)
}

///|
pub impl SmileSection for AtmSmileSection with fn variance_impl(self, strike) raise @base.QlError {
  self.source_.variance(strike)
}

///|
pub impl SmileSection for AtmSmileSection with fn exercise_date(self) {
  self.source_.exercise_date()
}

///|
pub impl SmileSection for AtmSmileSection with fn exercise_time(self) raise @base.QlError {
  self.source_.exercise_time()
}

///|
pub impl SmileSection for AtmSmileSection with fn reference_date(self) raise @base.QlError {
  self.source_.reference_date()
}

///|
pub impl SmileSection for AtmSmileSection with fn day_counter(self) {
  self.source_.day_counter()
}

///|
pub impl SmileSection for AtmSmileSection with fn volatility_type(self) {
  self.source_.volatility_type()
}

///|
pub impl SmileSection for AtmSmileSection with fn shift(self) {
  self.source_.shift()
}
