// Ported from QuantLib v1.44 ql/time/calendar.hpp.
// Ported from QuantLib v1.44 ql/time/calendar.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2004 Jeff Yu
// Copyright (C) 2014 Paolo Mazzocchi
// Copyright (C) 2020 Leonardo Arcari
// Copyright (C) 2020 Kline s.r.l.

///|
/// Shared holiday overrides for an implementation. This is protected
/// implementation state in C++ and is exposed for calendar subclasses.
pub struct CalendarImplBase {
  priv mut added_holidays : @sorted_set.SortedSet[Date]
  priv mut removed_holidays : @sorted_set.SortedSet[Date]
}

///|
pub fn CalendarImplBase::new() -> CalendarImplBase {
  {
    added_holidays: @sorted_set.SortedSet([]),
    removed_holidays: @sorted_set.SortedSet([]),
  }
}

///|
/// Bridge implementation for a market calendar. `base` carries the mutable
/// holiday overrides shared by copies of a calendar implementation.
pub(open) trait CalendarImpl {
  fn base(Self) -> CalendarImplBase
  fn name(Self) -> String
  fn is_business_day(Self, Date) -> Bool raise @base.QlError
  fn is_weekend(Self, Weekday) -> Bool
}

///|
/// Abstract Western calendar implementation. The nested class is protected
/// in C++ and available here for concrete calendar implementations.
pub struct WesternImpl {
  base : CalendarImplBase
}

///|
pub fn WesternImpl::new() -> WesternImpl {
  { base: CalendarImplBase::new(), }
}

///|
pub fn WesternImpl::base(self : WesternImpl) -> CalendarImplBase {
  self.base
}

///|
pub fn WesternImpl::is_weekend(_ : WesternImpl, weekday : Weekday) -> Bool {
  weekday == Saturday || weekday == Sunday
}

///|
/// Returns the day of year of Western Easter Monday. This protected C++
/// helper is provided to concrete calendar implementations.
pub fn WesternImpl::easter_monday(year : Year) -> Day raise @base.QlError {
  @base.ql_require(year >= 1901 && year <= 2199, "year outside valid range")
  let a = year % 19
  let b = year / 100
  let c = year % 100
  let d = b / 4
  let e = b % 4
  let f = (b + 8) / 25
  let g = (b - f + 1) / 3
  let h = (19 * a + b - d - g + 15) % 30
  let i = c / 4
  let k = c % 4
  let l = (32 + 2 * e + 2 * i - h - k) % 7
  let m = (a + 11 * h + 22 * l) / 451
  let month = (h + l - 7 * m + 114) / 31
  let day = (h + l - 7 * m + 114) % 31 + 1
  Date::new(year, month, day).add_days(1).day_of_year()
}

///|
/// Abstract Orthodox calendar implementation. The nested class is protected
/// in C++ and available here for concrete calendar implementations.
pub struct OrthodoxImpl {
  base : CalendarImplBase
}

///|
pub fn OrthodoxImpl::new() -> OrthodoxImpl {
  { base: CalendarImplBase::new(), }
}

///|
pub fn OrthodoxImpl::base(self : OrthodoxImpl) -> CalendarImplBase {
  self.base
}

///|
pub fn OrthodoxImpl::is_weekend(_ : OrthodoxImpl, weekday : Weekday) -> Bool {
  weekday == Saturday || weekday == Sunday
}

///|
/// Returns the day of year of Orthodox Easter Monday. The Julian Easter date
/// is converted to the Gregorian calendar as in QuantLib's table.
pub fn OrthodoxImpl::easter_monday(year : Year) -> Day raise @base.QlError {
  @base.ql_require(year >= 1901 && year <= 2199, "year outside valid range")
  let a = year % 4
  let b = year % 7
  let c = year % 19
  let d = (19 * c + 15) % 30
  let e = (2 * a + 4 * b - d + 34) % 7
  let month = (d + e + 114) / 31
  let julian_day = (d + e + 114) % 31 + 1
  let gregorian_offset = if year < 2100 { 13 } else { 14 }
  Date::new(year, month, julian_day)
  .add_days(gregorian_offset + 1)
  .day_of_year()
}

///|
/// A calendar backed by a market-specific implementation.
pub struct Calendar {
  priv implementation : &CalendarImpl?
}

///|
/// Creates an empty placeholder or a calendar backed by an implementation.
pub fn Calendar::new(implementation~ : &CalendarImpl? = None) -> Calendar {
  { implementation, }
}

///|
pub fn Calendar::empty(self : Calendar) -> Bool {
  self.implementation is None
}

///|
pub fn Calendar::name(self : Calendar) -> String raise @base.QlError {
  match self.implementation {
    Some(implementation) => CalendarImpl::name(implementation)
    None => @base.ql_fail("no calendar implementation provided")
  }
}

///|
pub fn Calendar::added_holidays(
  self : Calendar,
) -> @sorted_set.SortedSet[Date] raise @base.QlError {
  match self.implementation {
    Some(implementation) => CalendarImpl::base(implementation).added_holidays
    None => @base.ql_fail("no calendar implementation provided")
  }
}

///|
pub fn Calendar::removed_holidays(
  self : Calendar,
) -> @sorted_set.SortedSet[Date] raise @base.QlError {
  match self.implementation {
    Some(implementation) => CalendarImpl::base(implementation).removed_holidays
    None => @base.ql_fail("no calendar implementation provided")
  }
}

///|
pub fn Calendar::reset_added_and_removed_holidays(self : Calendar) -> Unit {
  match self.implementation {
    Some(implementation) => {
      let base = CalendarImpl::base(implementation)
      base.added_holidays.clear()
      base.removed_holidays.clear()
    }
    None => ()
  }
}

///|
/// Compares calendars by implementation name, matching QuantLib's operator==.
pub fn Calendar::equal(self : Calendar, other : Calendar) -> Bool {
  match (self.implementation, other.implementation) {
    (None, None) => true
    (Some(left), Some(right)) =>
      CalendarImpl::name(left) == CalendarImpl::name(right)
    _ => false
  }
}

///|
/// Returns whether the calendars have different implementation names.
pub fn Calendar::not_equal(self : Calendar, other : Calendar) -> Bool {
  !self.equal(other)
}

///|
pub fn Calendar::is_business_day(
  self : Calendar,
  date : Date,
) -> Bool raise @base.QlError {
  match self.implementation {
    Some(implementation) => {
      let base = CalendarImpl::base(implementation)
      if base.added_holidays.contains(date) {
        false
      } else if base.removed_holidays.contains(date) {
        true
      } else {
        CalendarImpl::is_business_day(implementation, date)
      }
    }
    None => @base.ql_fail("no calendar implementation provided")
  }
}

///|
pub fn Calendar::is_holiday(
  self : Calendar,
  date : Date,
) -> Bool raise @base.QlError {
  !self.is_business_day(date)
}

///|
pub fn Calendar::is_weekend(
  self : Calendar,
  weekday : Weekday,
) -> Bool raise @base.QlError {
  match self.implementation {
    Some(implementation) => CalendarImpl::is_weekend(implementation, weekday)
    None => @base.ql_fail("no calendar implementation provided")
  }
}

///|
pub fn Calendar::is_start_of_month(
  self : Calendar,
  date : Date,
) -> Bool raise @base.QlError {
  date <= self.start_of_month(date)
}

///|
pub fn Calendar::start_of_month(
  self : Calendar,
  date : Date,
) -> Date raise @base.QlError {
  self.adjust(date.start_of_month(), convention=Following)
}

///|
pub fn Calendar::is_end_of_month(
  self : Calendar,
  date : Date,
) -> Bool raise @base.QlError {
  date >= self.end_of_month(date)
}

///|
pub fn Calendar::end_of_month(
  self : Calendar,
  date : Date,
) -> Date raise @base.QlError {
  self.adjust(date.end_of_month(), convention=Preceding)
}

///|
pub fn Calendar::add_holiday(
  self : Calendar,
  date : Date,
) -> Unit raise @base.QlError {
  let implementation = match self.implementation {
    Some(implementation) => implementation
    None => return @base.ql_fail("no calendar implementation provided")
  }
  let base = CalendarImpl::base(implementation)
  base.removed_holidays.remove(date)
  if CalendarImpl::is_business_day(implementation, date) {
    base.added_holidays.insert(date)
  }
}

///|
pub fn Calendar::remove_holiday(
  self : Calendar,
  date : Date,
) -> Unit raise @base.QlError {
  let implementation = match self.implementation {
    Some(implementation) => implementation
    None => return @base.ql_fail("no calendar implementation provided")
  }
  let base = CalendarImpl::base(implementation)
  base.added_holidays.remove(date)
  if !CalendarImpl::is_business_day(implementation, date) {
    base.removed_holidays.insert(date)
  }
}

///|
pub fn Calendar::holiday_list(
  self : Calendar,
  from : Date,
  to : Date,
  include_week_ends~ : Bool = false,
) -> Array[Date] raise @base.QlError {
  let result = []
  let mut date = from
  while date <= to {
    if self.is_holiday(date) &&
      (include_week_ends || !self.is_weekend(date.weekday())) {
      result.push(date)
    }
    if date == to {
      break
    }
    date = date.add_days(1)
  }
  result
}

///|
pub fn Calendar::business_day_list(
  self : Calendar,
  from : Date,
  to : Date,
) -> Array[Date] raise @base.QlError {
  let result = []
  let mut date = from
  while date <= to {
    if self.is_business_day(date) {
      result.push(date)
    }
    if date == to {
      break
    }
    date = date.add_days(1)
  }
  result
}

///|
pub fn Calendar::adjust(
  self : Calendar,
  date : Date,
  convention~ : BusinessDayConvention = Following,
) -> Date raise @base.QlError {
  @base.ql_require(date != Default::default(), "null date")
  if convention == Unadjusted {
    return date
  }
  let mut forward = date
  let mut backward = date
  match convention {
    Unadjusted => date
    Following | ModifiedFollowing | HalfMonthModifiedFollowing => {
      while self.is_holiday(forward) {
        forward = forward.add_days(1)
      }
      if convention != Following && forward.month() != date.month() {
        return self.adjust(date, convention=Preceding)
      }
      if convention == HalfMonthModifiedFollowing &&
        date.day() <= 15 &&
        forward.day() > 15 {
        return self.adjust(date, convention=Preceding)
      }
      forward
    }
    Preceding | ModifiedPreceding => {
      while self.is_holiday(backward) {
        backward = backward.sub_days(1)
      }
      if convention == ModifiedPreceding && backward.month() != date.month() {
        return self.adjust(date, convention=Following)
      }
      backward
    }
    Nearest => {
      while self.is_holiday(forward) && self.is_holiday(backward) {
        forward = forward.add_days(1)
        backward = backward.sub_days(1)
      }
      if self.is_holiday(forward) {
        backward
      } else {
        forward
      }
    }
  }
}

///|
pub fn Calendar::advance(
  self : Calendar,
  date : Date,
  length : Int32,
  unit : TimeUnit,
  convention~ : BusinessDayConvention = Following,
  end_of_month~ : Bool = false,
) -> Date raise @base.QlError {
  @base.ql_require(date != Default::default(), "null date")
  if length == 0 {
    return self.adjust(date, convention~)
  }
  match unit {
    Days => {
      let mut result = date
      let mut remaining = length
      while remaining > 0 {
        result = result.add_days(1)
        while self.is_holiday(result) {
          result = result.add_days(1)
        }
        remaining -= 1
      }
      while remaining < 0 {
        result = result.sub_days(1)
        while self.is_holiday(result) {
          result = result.sub_days(1)
        }
        remaining += 1
      }
      result
    }
    Weeks =>
      self.adjust(date.add_period(Period::new(length, Weeks)), convention~)
    Months | Years => {
      let result = date.add_period(Period::new(length, unit))
      if end_of_month {
        if convention == Unadjusted && date.is_end_of_month() {
          return result.end_of_month()
        }
        if convention != Unadjusted && self.is_end_of_month(date) {
          return self.end_of_month(result)
        }
      }
      self.adjust(result, convention~)
    }
    _ => @base.ql_fail("undefined time units")
  }
}

///|
pub fn Calendar::advance_period(
  self : Calendar,
  date : Date,
  period : Period,
  convention~ : BusinessDayConvention = Following,
  end_of_month~ : Bool = false,
) -> Date raise @base.QlError {
  self.advance(
    date,
    period.length(),
    period.units(),
    convention~,
    end_of_month~,
  )
}

///|
pub fn Calendar::business_days_between(
  self : Calendar,
  from : Date,
  to : Date,
  include_first~ : Bool = true,
  include_last~ : Bool = false,
) -> Int32 raise @base.QlError {
  if from < to {
    let mut count = if include_last && self.is_business_day(to) { 1 } else { 0 }
    let mut date = if include_first { from } else { from.add_days(1) }
    while date < to {
      if self.is_business_day(date) {
        count += 1
      }
      date = date.add_days(1)
    }
    count
  } else if from > to {
    -self.business_days_between(
      to,
      from,
      include_first=include_last,
      include_last=include_first,
    )
  } else if include_first && include_last && self.is_business_day(from) {
    1
  } else {
    0
  }
}
