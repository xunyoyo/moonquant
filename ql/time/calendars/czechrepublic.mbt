// Ported from QuantLib v1.44 ql/time/calendars/czechrepublic.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/czechrepublic.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 StatPro Italia srl

///|
#derive(Eq)
pub(all) enum CzechRepublicMarket {
  PSE
}

///|
pub struct CzechRepublic {
  base : @time.CalendarImplBase
}

///|
let czech_republic_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn CzechRepublic::new(market~ : CzechRepublicMarket = PSE) -> CzechRepublic {
  match market {
    PSE => { base: czech_republic_base, }
  }
}

///|
pub fn CzechRepublic::base(self : CzechRepublic) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn CzechRepublic::name(_ : CzechRepublic) -> String {
  "Prague stock exchange"
}

///|
pub fn CzechRepublic::is_weekend(
  _ : CzechRepublic,
  weekday : @time.Weekday,
) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn CzechRepublic::is_business_day(
  self : CzechRepublic,
  date : @time.Date,
) -> Bool {
  let (year, month, day) = date.year_month_day()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  !(self.is_weekend(date.weekday()) ||
  (day == 1 && month == 1) ||
  (day_of_year == easter_monday - 3 && year >= 2016) ||
  day_of_year == easter_monday ||
  ((day == 1 || day == 8) && month == 5) ||
  ((day == 5 || day == 6) && month == 7) ||
  (day == 28 && (month == 9 || month == 10)) ||
  (day == 17 && month == 11) ||
  ((day == 24 || day == 25 || day == 26) && month == 12) ||
  (day == 2 && month == 1 && year == 2004) ||
  (day == 31 && month == 12 && year == 2004))
}

///|
pub impl @time.CalendarImpl for CzechRepublic with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for CzechRepublic with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for CzechRepublic with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for CzechRepublic with fn is_business_day(
  self,
  date,
) {
  self.is_business_day(date)
}
