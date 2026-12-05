// Ported from QuantLib v1.44 ql/time/calendars/weekendsonly.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/weekendsonly.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 StatPro Italia srl

///|
pub struct WeekendsOnly {
  base : @time.CalendarImplBase
}

///|
let weekends_only_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn WeekendsOnly::new() -> WeekendsOnly {
  { base: weekends_only_shared_base, }
}

///|
pub fn WeekendsOnly::base(self : WeekendsOnly) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn WeekendsOnly::name(_ : WeekendsOnly) -> String {
  "weekends only"
}

///|
pub fn WeekendsOnly::is_weekend(
  _ : WeekendsOnly,
  weekday : @time.Weekday,
) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn WeekendsOnly::is_business_day(
  self : WeekendsOnly,
  date : @time.Date,
) -> Bool {
  !self.is_weekend(date.weekday())
}

///|
pub impl @time.CalendarImpl for WeekendsOnly with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for WeekendsOnly with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for WeekendsOnly with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for WeekendsOnly with fn is_business_day(self, date) {
  self.is_business_day(date)
}
