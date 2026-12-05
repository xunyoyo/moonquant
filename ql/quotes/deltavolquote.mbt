// Ported from QuantLib v1.44 ql/quotes/deltavolquote.hpp.
// Ported from QuantLib v1.44 ql/quotes/deltavolquote.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Dimitri Reiswich

///|
/// FX delta convention.
#derive(Eq)
pub(all) enum DeltaType {
  Spot
  Fwd
  PaSpot
  PaFwd
}

///|
/// FX at-the-money convention.
#derive(Eq)
pub(all) enum AtmType {
  AtmNull
  AtmSpot
  AtmFwd
  AtmDeltaNeutral
  AtmVegaMax
  AtmGammaMax
  AtmPutCall50
}

///|
/// A volatility quote with an FX delta or at-the-money convention.
struct DeltaVolQuote {
  node : @observe.Node
  delta_ : Double
  vol : @observe.Handle[&Quote]
  maturity_ : Double
  delta_type_ : DeltaType
  atm_type_ : AtmType
}

///|
fn DeltaVolQuote::create(
  delta : Double,
  vol : @observe.Handle[&Quote],
  maturity : Double,
  delta_type : DeltaType,
  atm_type : AtmType,
) -> DeltaVolQuote raise @base.QlError {
  let node = @observe.Node::new()
  node.register_with(@observe.Observable::node(vol))
  {
    node,
    delta_: delta,
    vol,
    maturity_: maturity,
    delta_type_: delta_type,
    atm_type_: atm_type,
  }
}

///|
pub fn DeltaVolQuote::new(
  delta : Double,
  vol : @observe.Handle[&Quote],
  maturity : Double,
  delta_type : DeltaType,
) -> DeltaVolQuote raise @base.QlError {
  DeltaVolQuote::create(delta, vol, maturity, delta_type, AtmNull)
}

///|
/// Creates an ATM quote. No numeric delta is specified, so `delta()` returns
/// the QuantLib null sentinel for this constructor.
pub fn DeltaVolQuote::with_atm(
  vol : @observe.Handle[&Quote],
  delta_type : DeltaType,
  maturity : Double,
  atm_type : AtmType,
) -> DeltaVolQuote raise @base.QlError {
  DeltaVolQuote::create(@base.null(), vol, maturity, delta_type, atm_type)
}

///|
pub fn DeltaVolQuote::delta(self : DeltaVolQuote) -> Double {
  self.delta_
}

///|
pub fn DeltaVolQuote::maturity(self : DeltaVolQuote) -> Double {
  self.maturity_
}

///|
pub fn DeltaVolQuote::delta_type(self : DeltaVolQuote) -> DeltaType {
  self.delta_type_
}

///|
pub fn DeltaVolQuote::atm_type(self : DeltaVolQuote) -> AtmType {
  self.atm_type_
}

///|
pub fn DeltaVolQuote::value(self : DeltaVolQuote) -> Double raise @base.QlError {
  ignore(self.node.verify())
  Quote::value(self.vol.get())
}

///|
pub fn DeltaVolQuote::is_valid(self : DeltaVolQuote) -> Bool {
  linked_quote_is_valid(self.vol)
}

///|
pub fn DeltaVolQuote::update(self : DeltaVolQuote) -> Unit {
  self.node.touch()
}

///|
pub impl @observe.Observable for DeltaVolQuote with fn node(self) {
  self.node
}

///|
pub impl Quote for DeltaVolQuote with fn is_valid(self) {
  self.is_valid()
}

///|
pub impl Quote for DeltaVolQuote with fn value(self) {
  self.value()
}
