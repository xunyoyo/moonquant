// Ported from QuantLib v1.44 ql/time/calendars/jointcalendar.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/jointcalendar.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2020 Piotr Siejda

///|
/// Rule used to combine the calendars in a joint calendar.
pub(all) enum JointCalendarRule {
  JoinHolidays
  JoinBusinessDays
}

///|
pub struct JointCalendar {
  base : @time.CalendarImplBase
  calendars : Array[@time.Calendar]
  rule : JointCalendarRule
}

///|
pub fn JointCalendar::new(
  calendars : Array[@time.Calendar],
  rule~ : JointCalendarRule = JoinHolidays,
) -> JointCalendar {
  { base: @time.CalendarImplBase::new(), calendars: calendars.copy(), rule, }
}

///|
pub fn JointCalendar::from_two(
  first : @time.Calendar,
  second : @time.Calendar,
  rule~ : JointCalendarRule = JoinHolidays,
) -> JointCalendar {
  JointCalendar::new([first, second], rule~)
}

///|
pub fn JointCalendar::from_three(
  first : @time.Calendar,
  second : @time.Calendar,
  third : @time.Calendar,
  rule~ : JointCalendarRule = JoinHolidays,
) -> JointCalendar {
  JointCalendar::new([first, second, third], rule~)
}

///|
pub fn JointCalendar::from_four(
  first : @time.Calendar,
  second : @time.Calendar,
  third : @time.Calendar,
  fourth : @time.Calendar,
  rule~ : JointCalendarRule = JoinHolidays,
) -> JointCalendar {
  JointCalendar::new([first, second, third, fourth], rule~)
}

///|
pub fn JointCalendar::base(self : JointCalendar) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn JointCalendar::name(self : JointCalendar) -> String raise @base.QlError {
  let prefix = match self.rule {
    JoinHolidays => "JoinHolidays("
    JoinBusinessDays => "JoinBusinessDays("
  }
  let names = self.calendars.map(fn(calendar) { calendar.name() })
  prefix + names.join(", ") + ")"
}

///|
pub fn JointCalendar::is_weekend(
  self : JointCalendar,
  weekday : @time.Weekday,
) -> Bool raise @base.QlError {
  match self.rule {
    JoinHolidays =>
      self.calendars.any(fn(calendar) { calendar.is_weekend(weekday) })
    JoinBusinessDays =>
      self.calendars.all(fn(calendar) { calendar.is_weekend(weekday) })
  }
}

///|
pub fn JointCalendar::is_business_day(
  self : JointCalendar,
  date : @time.Date,
) -> Bool {
  match self.rule {
    JoinHolidays =>
      self.calendars.all(fn(calendar) {
        !(calendar.is_holiday(date) catch { _ => true })
      })
    JoinBusinessDays =>
      self.calendars.any(fn(calendar) {
        calendar.is_business_day(date) catch {
          _ => false
        }
      })
  }
}

///|
pub impl @time.CalendarImpl for JointCalendar with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for JointCalendar with fn name(self) {
  self.name() catch {
    _ => "JointCalendar()"
  }
}

///|
pub impl @time.CalendarImpl for JointCalendar with fn is_weekend(self, weekday) {
  self.is_weekend(weekday) catch {
    _ => false
  }
}

///|
pub impl @time.CalendarImpl for JointCalendar with fn is_business_day(
  self,
  date,
) {
  self.is_business_day(date)
}
