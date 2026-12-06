// Ported from QuantLib v1.44 ql/termstructures/volatility/spreadedsmilesection.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/spreadedsmilesection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mario Pucci

///|
pub struct SpreadedSmileSection {
  underlying_ : &SmileSection
  spread_ : @observe.Handle[&@quotes.Quote]
  node_ : @observe.Node
}

///|
pub fn SpreadedSmileSection::new(
  underlying : &SmileSection,
  spread : @observe.Handle[&@quotes.Quote],
) -> SpreadedSmileSection raise @base.QlError {
  let node = @observe.Node::new()
  node.register_with(@observe.Observable::node(underlying))
  node.register_with(@observe.Observable::node(spread))
  { underlying_: underlying, spread_: spread, node_: node, }
}

///|
pub fn SpreadedSmileSection::min_strike(self : SpreadedSmileSection) -> Double {
  self.underlying_.min_strike()
}

///|
pub fn SpreadedSmileSection::max_strike(self : SpreadedSmileSection) -> Double {
  self.underlying_.max_strike()
}

///|
pub fn SpreadedSmileSection::atm_level(
  self : SpreadedSmileSection,
) -> Double raise @base.QlError {
  self.underlying_.atm_level()
}

///|
pub fn SpreadedSmileSection::base(
  self : SpreadedSmileSection,
) -> SmileSectionBase {
  self.underlying_.base()
}

///|
pub fn SpreadedSmileSection::volatility_impl(
  self : SpreadedSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  self.underlying_.volatility(strike) + @quotes.Quote::value(self.spread_.get())
}

///|
pub fn SpreadedSmileSection::update(self : SpreadedSmileSection) -> Unit {
  self.node_.touch()
}

///|
impl @observe.Observable for SpreadedSmileSection with fn node(self) {
  self.node_
}

///|
pub impl SmileSection for SpreadedSmileSection with fn base(self) {
  self.underlying_.base()
}

///|
pub impl SmileSection for SpreadedSmileSection with fn min_strike(self) {
  self.underlying_.min_strike()
}

///|
pub impl SmileSection for SpreadedSmileSection with fn max_strike(self) {
  self.underlying_.max_strike()
}

///|
pub impl SmileSection for SpreadedSmileSection with fn atm_level(self) raise @base.QlError {
  self.underlying_.atm_level()
}

///|
pub impl SmileSection for SpreadedSmileSection with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  self.volatility_impl(strike)
}

///|
pub impl SmileSection for SpreadedSmileSection with fn exercise_date(self) {
  self.underlying_.exercise_date()
}

///|
pub impl SmileSection for SpreadedSmileSection with fn exercise_time(self) raise @base.QlError {
  self.underlying_.exercise_time()
}

///|
pub impl SmileSection for SpreadedSmileSection with fn reference_date(self) raise @base.QlError {
  self.underlying_.reference_date()
}

///|
pub impl SmileSection for SpreadedSmileSection with fn day_counter(self) {
  self.underlying_.day_counter()
}

///|
pub impl SmileSection for SpreadedSmileSection with fn volatility_type(self) {
  self.underlying_.volatility_type()
}

///|
pub impl SmileSection for SpreadedSmileSection with fn shift(self) {
  self.underlying_.shift()
}

///|
pub impl SmileSection for SpreadedSmileSection with fn update(self) {
  self.update()
}
