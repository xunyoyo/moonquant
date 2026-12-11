// Ported from QuantLib v1.44 ql/instruments/callabilityschedule.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Joseph Wang
// Copyright (C) 2005, 2006 Theo Boafo

///|
/// The type of a bond callability.
#derive(Eq)
pub(all) enum CallabilityType {
  Call
  Put
}

///|
/// A put or call event attached to a bond.
pub struct Callability {
  price_ : @bonds.BondPrice
  type_ : CallabilityType
  date_ : @time.Date
  node_ : @observe.Node
}

///|
pub fn Callability::new(
  price : @bonds.BondPrice,
  type_ : CallabilityType,
  date : @time.Date,
) -> Self {
  { price_: price, type_, date_: date, node_: @observe.Node::new(), }
}

///|
pub fn Callability::price(self : Self) -> @bonds.BondPrice raise @base.QlError {
  @base.ql_require(self.price_.is_valid(), "no price given")
  self.price_
}

///|
pub fn Callability::type_(self : Self) -> CallabilityType {
  self.type_
}

///|
pub fn Callability::date(self : Self) -> @time.Date {
  self.date_
}

///|
/// K0001 maps the C++ acyclic visitor dispatch to a typed visitor.
pub fn Callability::accept(
  self : Self,
  visitor : @observe.Visitor[Self],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for Callability with fn node(self) {
  self.node_
}

///|
pub impl @observe.Event for Callability with fn date(self) {
  self.date_
}

///|
/// A callability clause backed by the common C++ Callability state (K0016).
pub(open) trait CallabilityEvent: @observe.Event {
  fn callability_base(Self) -> Callability
  fn publish_self(Self) -> Unit = _
}

///|
pub fn &CallabilityEvent::price(
  self : &CallabilityEvent,
) -> @bonds.BondPrice raise @base.QlError {
  self.callability_base().price()
}

///|
pub fn &CallabilityEvent::type_(self : &CallabilityEvent) -> CallabilityType {
  self.callability_base().type_()
}

///|
/// Derived clauses can publish their dynamic type in a downstream package (K0056).
impl CallabilityEvent with fn publish_self(_self) {
  ()
}

///|
pub impl CallabilityEvent for Callability with fn callability_base(self) {
  self
}

///|
pub type CallabilitySchedule = Array[&CallabilityEvent]
