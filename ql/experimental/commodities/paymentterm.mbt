// Ported from QuantLib v1.44 ql/experimental/commodities/paymentterm.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/paymentterm.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
#derive(Eq)
pub(all) enum EventType {
  TradeDate
  PricingDate
}

///|
pub struct PaymentTermData {
  name : String
  event_type : EventType
  offset_days : Int32
  calendar_ : @time.Calendar
}

///|
pub struct PaymentTerm {
  priv data : PaymentTermData?
}

///|
let payment_terms : Ref[Map[String, PaymentTermData]] = Ref(Map([], capacity=0))

///|
pub fn PaymentTerm::new(
  name? : String,
  event_type? : EventType,
  offset_days? : Int32,
  calendar? : @time.Calendar,
) -> PaymentTerm raise @base.QlError {
  match (name, event_type, offset_days, calendar) {
    (None, None, None, None) => { data: None, }
    (Some(name), Some(event_type), Some(offset_days), Some(calendar)) =>
      match payment_terms.val.get(name) {
        Some(data) => { data: Some(data), }
        None => {
          let data = { name, event_type, offset_days, calendar_: calendar, }
          payment_terms.val.set(name, data)
          { data: Some(data), }
        }
      }
    _ => @base.ql_fail("payment term fields must be provided together")
  }
}

///|
fn PaymentTerm::checked_data(
  self : PaymentTerm,
) -> PaymentTermData raise @base.QlError {
  match self.data {
    Some(data) => data
    None => @base.ql_fail("empty payment term")
  }
}

///|
pub fn PaymentTerm::name(self : PaymentTerm) -> String raise @base.QlError {
  self.checked_data().name
}

///|
pub fn PaymentTerm::event_type(
  self : PaymentTerm,
) -> EventType raise @base.QlError {
  self.checked_data().event_type
}

///|
pub fn PaymentTerm::offset_days(
  self : PaymentTerm,
) -> Int32 raise @base.QlError {
  self.checked_data().offset_days
}

///|
pub fn PaymentTerm::calendar(
  self : PaymentTerm,
) -> @time.Calendar raise @base.QlError {
  self.checked_data().calendar_
}

///|
pub fn PaymentTerm::empty(self : PaymentTerm) -> Bool {
  self.data is None
}

///|
pub fn PaymentTerm::get_payment_date(
  self : PaymentTerm,
  date : @time.Date,
) -> @time.Date raise @base.QlError {
  let data = self.checked_data()
  data.calendar_.adjust(date.add_days(data.offset_days))
}

///|
pub impl Eq for PaymentTerm with fn equal(self, other) {
  match (self.data, other.data) {
    (Some(left), Some(right)) => left.name == right.name
    _ => false
  }
}

///|
pub impl Show for PaymentTerm with fn output(self, out) {
  match self.data {
    Some(data) => out.write_string(data.name)
    None => out.write_string("null payment term type")
  }
}
