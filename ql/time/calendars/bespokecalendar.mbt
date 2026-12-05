// Ported from QuantLib v1.44 ql/time/calendars/bespokecalendar.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/bespokecalendar.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 StatPro Italia srl

///|
/// Calendar implementation whose weekends can be configured by the caller.
pub struct BespokeCalendar {
  base : @time.CalendarImplBase
  name : String
  mut weekend_mask : Int32
}

///|
pub fn BespokeCalendar::new(name~ : String = "") -> BespokeCalendar {
  { base: @time.CalendarImplBase::new(), name, weekend_mask: 0, }
}

///|
pub fn BespokeCalendar::add_weekend(
  self : BespokeCalendar,
  weekday : @time.Weekday,
) -> Unit {
  self.weekend_mask = self.weekend_mask | (1 << weekday.to_int())
}

///|
pub fn BespokeCalendar::base(self : BespokeCalendar) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn BespokeCalendar::name(self : BespokeCalendar) -> String {
  self.name
}

///|
pub fn BespokeCalendar::is_weekend(
  self : BespokeCalendar,
  weekday : @time.Weekday,
) -> Bool {
  (self.weekend_mask & (1 << weekday.to_int())) != 0
}

///|
pub fn BespokeCalendar::is_business_day(
  self : BespokeCalendar,
  date : @time.Date,
) -> Bool {
  !self.is_weekend(date.weekday())
}

///|
pub impl @time.CalendarImpl for BespokeCalendar with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for BespokeCalendar with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for BespokeCalendar with fn is_weekend(
  self,
  weekday,
) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for BespokeCalendar with fn is_business_day(
  self,
  date,
) {
  self.is_business_day(date)
}
