// Ported from QuantLib v1.44 ql/time/calendars/nullcalendar.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2007 StatPro Italia srl

///|
/// Calendar for theoretical calculations, with no holidays or weekends.
pub struct NullCalendar {
  base : CalendarImplBase
}

///|
pub fn NullCalendar::new() -> NullCalendar {
  { base: CalendarImplBase::new(), }
}

///|
pub impl CalendarImpl for NullCalendar with fn base(self) {
  self.base
}

///|
pub impl CalendarImpl for NullCalendar with fn name(_) {
  "Null"
}

///|
pub impl CalendarImpl for NullCalendar with fn is_business_day(_, _) {
  true
}

///|
pub impl CalendarImpl for NullCalendar with fn is_weekend(_, _) {
  false
}
