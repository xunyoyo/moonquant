// Ported from QuantLib v1.44 ql/event.hpp.
// Ported from QuantLib v1.44 ql/event.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Ferdinando Ametrano
// Copyright (C) 2005 Joseph Wang

///|
/// An event associated with a date.
pub(open) trait Event: Observable {
  fn date(Self) -> @time.Date
  fn has_occurred(Self, ref_date? : @time.Date, include_ref_date? : Bool?) -> Bool raise @base.QlError = _
  fn accept(Self, Visitor[&Event]) -> Unit raise = _
}

///|
impl Event with fn has_occurred(
  self,
  ref_date~ : @time.Date = @base.null(),
  include_ref_date~ : Bool? = None,
) raise @base.QlError {
  event_has_occurred(self, ref_date, include_ref_date)
}

///|
fn event_has_occurred(
  event : &Event,
  ref_date : @time.Date,
  include_ref_date : Bool?,
) -> Bool raise @base.QlError {
  let reference_date = if @base.is_null(ref_date) {
    match Settings::current().evaluation_date() {
      Some(date) => date
      None => @time.Date::todays_date()
    }
  } else {
    ref_date
  }
  let include_reference_date_event = match include_ref_date {
    Some(included) => included
    None => Settings::current().include_reference_date_events()
  }
  if include_reference_date_event {
    event.date() < reference_date
  } else {
    event.date() <= reference_date
  }
}

///|
impl Event with fn accept(self, visitor) raise {
  (visitor.visit)(self)
}

///|
/// A minimal event that stores its date.
pub struct SimpleEvent {
  event_date : @time.Date
  event_node : Node
}

///|
pub fn SimpleEvent::new(date : @time.Date) -> SimpleEvent {
  { event_date: date, event_node: Node::new(), }
}

///|
pub impl Observable for SimpleEvent with fn node(self) {
  self.event_node
}

///|
pub impl Event for SimpleEvent with fn date(self) {
  self.event_date
}

///|
pub impl Event for SimpleEvent with fn has_occurred(
  self,
  ref_date~ : @time.Date = @base.null(),
  include_ref_date~ : Bool? = None,
) raise @base.QlError {
  event_has_occurred(self, ref_date, include_ref_date)
}
