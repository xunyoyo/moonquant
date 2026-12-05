// Ported from QuantLib v1.44 ql/time/daycounters/business252.hpp.
// Ported from QuantLib v1.44 ql/time/daycounters/business252.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Piter Dias
// Copyright (C) 2011 StatPro Italia srl

///|
pub struct Business252 {
  priv counter : @time.DayCounter
}

///|
priv struct Business252Impl {
  calendar : @time.Calendar
}

///|
let business252_monthly_counts : Map[(String, Int32, Int32), Int32] = Map([])

///|
let business252_yearly_counts : Map[(String, Int32), Int32] = Map([])

///|
fn default_brazil_calendar() -> @time.Calendar {
  let implementation : &@time.CalendarImpl = @calendars.Brazil::new()
  @time.Calendar::new(implementation=Some(implementation))
}

///|
pub fn Business252::new(
  calendar~ : @time.Calendar = default_brazil_calendar(),
) -> Business252 {
  let implementation : &@time.DayCounterImpl = Business252Impl::{ calendar, }
  { counter: @time.DayCounter::new(implementation=Some(implementation)), }
}

///|
pub fn Business252::name(self : Business252) -> String raise @base.QlError {
  self.counter.name()
}

///|
pub fn Business252::to_day_counter(self : Business252) -> @time.DayCounter {
  self.counter
}

///|
pub fn Business252::day_count(
  self : Business252,
  first : @time.Date,
  second : @time.Date,
) -> Int32 raise @base.QlError {
  self.counter.day_count(first, second)
}

///|
pub fn Business252::year_fraction(
  self : Business252,
  first : @time.Date,
  second : @time.Date,
  reference_period_start~ : @time.Date = Default::default(),
  reference_period_end~ : @time.Date = Default::default(),
) -> Double raise @base.QlError {
  self.counter.year_fraction(
    first,
    second,
    reference_period_start~,
    reference_period_end~,
  )
}

///|
impl @time.DayCounterImpl for Business252Impl with fn name(self) raise @base.QlError {
  "Business/252(" + self.calendar.name() + ")"
}

///|
fn business252_month_days(
  calendar : @time.Calendar,
  calendar_name : String,
  year : Int32,
  month : Int32,
) -> Int32 raise @base.QlError {
  let key = (calendar_name, year, month)
  match business252_monthly_counts.get(key) {
    Some(count) => count
    None => {
      let start = @time.Date::new(year, month, 1)
      let end = start.add_period(@time.Period::new(1, @time.Months))
      let count = calendar.business_days_between(start, end)
      // QuantLib treats zero as an uncached result.
      if count != 0 {
        business252_monthly_counts[key] = count
      }
      count
    }
  }
}

///|
fn business252_year_days(
  calendar : @time.Calendar,
  calendar_name : String,
  year : Int32,
) -> Int32 raise @base.QlError {
  let key = (calendar_name, year)
  match business252_yearly_counts.get(key) {
    Some(count) => count
    None => {
      let mut total = 0
      for month in 1..<=12 {
        total += business252_month_days(calendar, calendar_name, year, month)
      }
      if total != 0 {
        business252_yearly_counts[key] = total
      }
      total
    }
  }
}

///|
impl @time.DayCounterImpl for Business252Impl with fn day_count(
  self,
  first,
  second,
) raise @base.QlError {
  let (first_year, first_month, _) = first.year_month_day()
  let (last_year, last_month, _) = second.year_month_day()
  let calendar = self.calendar
  if (first_year == last_year && first_month == last_month) || first >= second {
    return calendar.business_days_between(first, second)
  }

  let calendar_name = calendar.name()
  let next_month = @time.Date::new(first_year, first_month, 1).add_period(
    @time.Period::new(1, @time.Months),
  )
  let mut total = calendar.business_days_between(first, next_month)
  if first_year == last_year {
    for month in (first_month + 1)..<last_month {
      total += business252_month_days(
        calendar, calendar_name, first_year, month,
      )
    }
  } else {
    for month in (first_month + 1)..<=12 {
      total += business252_month_days(
        calendar, calendar_name, first_year, month,
      )
    }
    for year in (first_year + 1)..<last_year {
      total += business252_year_days(calendar, calendar_name, year)
    }
    for month in 1..<last_month {
      total += business252_month_days(calendar, calendar_name, last_year, month)
    }
  }
  let last_month_start = @time.Date::new(last_year, last_month, 1)
  total + calendar.business_days_between(last_month_start, second)
}

///|
impl @time.DayCounterImpl for Business252Impl with fn year_fraction(
  self,
  first,
  second,
  _,
  _,
) raise @base.QlError {
  @time.DayCounterImpl::day_count(self, first, second).to_double() / 252.0
}
