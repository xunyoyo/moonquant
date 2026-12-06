// Ported from QuantLib v1.44 ql/time/calendars/southkorea.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/southkorea.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 FIMAT Group
// Copyright (C) 2007, 2011 StatPro Italia srl
// Copyright (C) 2008, 2011 Charles Chongseok Hyun
// Copyright (C) 2015 Riccardo Barone
// Copyright (C) 2015 Paolo Mazzocchi
// Copyright (C) 2023 Skandinaviska Enskilda Banken AB (publ)
// Copyright (C) 2023 Jonghee Lee

///|
#derive(Eq)
pub(all) enum SouthKoreaMarket {
  Settlement
  KRX
}

///|
pub struct SouthKorea {
  base : @time.CalendarImplBase
  market : SouthKoreaMarket
}

///|
let south_korea_settlement_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let south_korea_krx_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn SouthKorea::new(market~ : SouthKoreaMarket = KRX) -> SouthKorea {
  let base = match market {
    Settlement => south_korea_settlement_base
    KRX => south_korea_krx_base
  }
  { base, market, }
}

///|
pub fn SouthKorea::base(self : SouthKorea) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn SouthKorea::name(self : SouthKorea) -> String {
  match self.market {
    Settlement => "South-Korean settlement"
    KRX => "South-Korea exchange"
  }
}

///|
pub fn SouthKorea::is_weekend(
  _self : SouthKorea,
  weekday : @time.Weekday,
) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn SouthKorea::is_business_day(
  self : SouthKorea,
  date : @time.Date,
) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let settlement_business = south_korea_settlement_business_day(
    year, month, day, weekday,
  )
  match self.market {
    Settlement => settlement_business
    KRX =>
      settlement_business &&
      south_korea_krx_business_day(year, month, day, weekday)
  }
}

///|
fn south_korea_settlement_business_day(
  y : Int32,
  m : Int32,
  d : Int32,
  w : @time.Weekday,
) -> Bool {
  !(w == @time.Saturday ||
  w == @time.Sunday ||
  (d == 1 && m == 1) ||
  (d == 1 && m == 3) ||
  (w == @time.Monday && (d == 2 || d == 3) && m == 3 && y > 2021) ||
  (d == 5 && m == 4 && y <= 2005) ||
  (d == 1 && m == 5) ||
  (d == 5 && m == 5) ||
  (w == @time.Monday && (d == 6 || d == 7) && m == 5 && y > 2013) ||
  (d == 6 && m == 6) ||
  (d == 17 && m == 7 && y <= 2007) ||
  (d == 15 && m == 8) ||
  (w == @time.Monday && (d == 16 || d == 17) && m == 8 && y > 2020) ||
  (d == 3 && m == 10) ||
  (w == @time.Monday && (d == 4 || d == 5) && m == 10 && y > 2020) ||
  (d == 25 && m == 12) ||
  (w == @time.Monday && (d == 26 || d == 27) && m == 12 && y > 2022) ||
  ((d == 21 || d == 22 || d == 23) && m == 1 && y == 2004) ||
  ((d == 8 || d == 9 || d == 10) && m == 2 && y == 2005) ||
  ((d == 28 || d == 29 || d == 30) && m == 1 && y == 2006) ||
  (d == 19 && m == 2 && y == 2007) ||
  ((d == 6 || d == 7 || d == 8) && m == 2 && y == 2008) ||
  ((d == 25 || d == 26 || d == 27) && m == 1 && y == 2009) ||
  ((d == 13 || d == 14 || d == 15) && m == 2 && y == 2010) ||
  ((d == 2 || d == 3 || d == 4) && m == 2 && y == 2011) ||
  ((d == 23 || d == 24) && m == 1 && y == 2012) ||
  (d == 11 && m == 2 && y == 2013) ||
  ((d == 30 || d == 31) && m == 1 && y == 2014) ||
  ((d == 18 || d == 19 || d == 20) && m == 2 && y == 2015) ||
  ((d >= 7 && d <= 10) && m == 2 && y == 2016) ||
  ((d >= 27 && d <= 30) && m == 1 && y == 2017) ||
  ((d == 15 || d == 16 || d == 17) && m == 2 && y == 2018) ||
  ((d == 4 || d == 5 || d == 6) && m == 2 && y == 2019) ||
  ((d >= 24 && d <= 27) && m == 1 && y == 2020) ||
  ((d == 11 || d == 12 || d == 13) && m == 2 && y == 2021) ||
  (((d == 31 && m == 1) || ((d == 1 || d == 2) && m == 2)) && y == 2022) ||
  ((d == 23 || d == 24) && m == 1 && y == 2023) ||
  ((d >= 9 && d <= 12) && m == 2 && y == 2024) ||
  ((d == 28 || d == 29 || d == 30) && m == 1 && y == 2025) ||
  ((d == 16 || d == 17 || d == 18) && m == 2 && y == 2026) ||
  ((d == 8 || d == 9) && m == 2 && y == 2027) ||
  ((d == 26 || d == 27 || d == 28) && m == 1 && y == 2028) ||
  ((d == 12 || d == 13 || d == 14) && m == 2 && y == 2029) ||
  ((d == 4 || d == 5) && m == 2 && y == 2030) ||
  ((d == 22 || d == 23 || d == 24) && m == 1 && y == 2031) ||
  ((d == 10 || d == 11 || d == 12) && m == 2 && y == 2032) ||
  (((d == 31 && m == 1) || ((d == 1 || d == 2) && m == 2)) && y == 2033) ||
  ((d == 20 || d == 21) && m == 2 && y == 2034) ||
  ((d == 7 || d == 8 || d == 9) && m == 2 && y == 2035) ||
  ((d == 28 || d == 29 || d == 30) && m == 1 && y == 2036) ||
  ((d == 16 || d == 17) && m == 2 && y == 2037) ||
  ((d == 3 || d == 4 || d == 5) && m == 2 && y == 2038) ||
  ((d == 24 || d == 25 || d == 26) && m == 1 && y == 2039) ||
  ((d == 13 || d == 14) && m == 2 && y == 2040) ||
  (((d == 31 && m == 1) || ((d == 1 || d == 2) && m == 2)) && y == 2041) ||
  ((d == 21 || d == 22 || d == 23) && m == 1 && y == 2042) ||
  ((d == 9 || d == 10 || d == 11) && m == 2 && y == 2043) ||
  (
    (((d == 29 || d == 30 || d == 31) && m == 1) || (d == 1 && m == 2)) &&
    y == 2044
  ) ||
  ((d == 16 || d == 17 || d == 18) && m == 2 && y == 2045) ||
  ((d == 5 || d == 6 || d == 7) && m == 2 && y == 2046) ||
  ((d >= 25 && d <= 28) && m == 1 && y == 2047) ||
  ((d == 13 || d == 14 || d == 15) && m == 2 && y == 2048) ||
  ((d == 1 || d == 2 || d == 3) && m == 2 && y == 2049) ||
  ((d == 24 || d == 25) && m == 1 && y == 2050) ||
  (d == 15 && m == 4 && y == 2004) ||
  (d == 31 && m == 5 && y == 2006) ||
  (d == 19 && m == 12 && y == 2007) ||
  (d == 9 && m == 4 && y == 2008) ||
  (d == 2 && m == 6 && y == 2010) ||
  (d == 11 && m == 4 && y == 2012) ||
  (d == 19 && m == 12 && y == 2012) ||
  (d == 4 && m == 6 && y == 2014) ||
  (d == 13 && m == 4 && y == 2016) ||
  (d == 9 && m == 5 && y == 2017) ||
  (d == 13 && m == 6 && y == 2018) ||
  (d == 15 && m == 4 && y == 2020) ||
  (d == 9 && m == 3 && y == 2022) ||
  (d == 1 && m == 6 && y == 2022) ||
  (d == 10 && m == 4 && y == 2024) ||
  (d == 26 && m == 5 && y == 2004) ||
  (d == 15 && m == 5 && y == 2005) ||
  (d == 5 && m == 5 && y == 2006) ||
  (d == 24 && m == 5 && y == 2007) ||
  (d == 12 && m == 5 && y == 2008) ||
  (d == 2 && m == 5 && y == 2009) ||
  (d == 21 && m == 5 && y == 2010) ||
  (d == 10 && m == 5 && y == 2011) ||
  (d == 28 && m == 5 && y == 2012) ||
  (d == 17 && m == 5 && y == 2013) ||
  (d == 6 && m == 5 && y == 2014) ||
  (d == 25 && m == 5 && y == 2015) ||
  (d == 14 && m == 5 && y == 2016) ||
  (d == 3 && m == 5 && y == 2017) ||
  (d == 22 && m == 5 && y == 2018) ||
  (d == 12 && m == 5 && y == 2019) ||
  (d == 30 && m == 4 && y == 2020) ||
  (d == 19 && m == 5 && y == 2021) ||
  (d == 8 && m == 5 && y == 2022) ||
  (d == 29 && m == 5 && y == 2023) ||
  (d == 15 && m == 5 && y == 2024) ||
  (d == 6 && m == 5 && y == 2025) ||
  (d == 25 && m == 5 && y == 2026) ||
  (d == 13 && m == 5 && y == 2027) ||
  (d == 2 && m == 5 && y == 2028) ||
  (d == 21 && m == 5 && y == 2029) ||
  (d == 9 && m == 5 && y == 2030) ||
  (d == 28 && m == 5 && y == 2031) ||
  (d == 17 && m == 5 && y == 2032) ||
  (d == 6 && m == 5 && y == 2033) ||
  (d == 25 && m == 5 && y == 2034) ||
  (d == 15 && m == 5 && y == 2035) ||
  (d == 6 && m == 5 && y == 2036) ||
  (d == 22 && m == 5 && y == 2037) ||
  (d == 11 && m == 5 && y == 2038) ||
  (d == 2 && m == 5 && y == 2039) ||
  (d == 18 && m == 5 && y == 2040) ||
  (d == 7 && m == 5 && y == 2041) ||
  (d == 26 && m == 5 && y == 2042) ||
  (d == 18 && m == 5 && y == 2043) ||
  (d == 6 && m == 5 && y == 2044) ||
  (d == 24 && m == 5 && y == 2045) ||
  (d == 14 && m == 5 && y == 2046) ||
  (d == 2 && m == 5 && y == 2047) ||
  (d == 20 && m == 5 && y == 2048) ||
  (d == 10 && m == 5 && y == 2049) ||
  (d == 30 && m == 5 && y == 2050) ||
  (d == 14 && m == 8 && y == 2015) ||
  (d == 17 && m == 8 && y == 2020) ||
  (d == 2 && m == 10 && y == 2023) ||
  (d == 1 && m == 10 && y == 2024) ||
  (d == 27 && m == 1 && y == 2025) ||
  ((d == 27 || d == 28 || d == 29) && m == 9 && y == 2004) ||
  ((d == 17 || d == 18 || d == 19) && m == 9 && y == 2005) ||
  ((d == 5 || d == 6 || d == 7) && m == 10 && y == 2006) ||
  ((d == 24 || d == 25 || d == 26) && m == 9 && y == 2007) ||
  ((d == 13 || d == 14 || d == 15) && m == 9 && y == 2008) ||
  ((d == 2 || d == 3 || d == 4) && m == 10 && y == 2009) ||
  ((d == 21 || d == 22 || d == 23) && m == 9 && y == 2010) ||
  ((d == 12 || d == 13) && m == 9 && y == 2011) ||
  (d == 1 && m == 10 && y == 2012) ||
  ((d == 18 || d == 19 || d == 20) && m == 9 && y == 2013) ||
  ((d == 8 || d == 9 || d == 10) && m == 9 && y == 2014) ||
  ((d == 28 || d == 29) && m == 9 && y == 2015) ||
  ((d == 14 || d == 15 || d == 16) && m == 9 && y == 2016) ||
  ((d >= 3 && d <= 6) && m == 10 && y == 2017) ||
  ((d >= 23 && d <= 26) && m == 9 && y == 2018) ||
  ((d == 12 || d == 13 || d == 14) && m == 9 && y == 2019) ||
  (((d == 30 && m == 9) || ((d == 1 || d == 2) && m == 10)) && y == 2020) ||
  ((d == 20 || d == 21 || d == 22) && m == 9 && y == 2021) ||
  ((d == 9 || d == 10 || d == 11) && m == 9 && y == 2022) ||
  ((d >= 9 && d <= 12) && m == 9 && y == 2022) ||
  ((d == 28 || d == 29 || d == 30) && m == 9 && y == 2023) ||
  ((d == 16 || d == 17 || d == 18) && m == 9 && y == 2024) ||
  ((d == 6 || d == 7 || d == 8) && m == 10 && y == 2025) ||
  ((d == 24 || d == 25 || d == 26) && m == 9 && y == 2026) ||
  ((d == 14 || d == 15 || d == 16) && m == 9 && y == 2027) ||
  ((d >= 2 && d <= 5) && m == 10 && y == 2028) ||
  ((d >= 21 && d <= 24) && m == 9 && y == 2029) ||
  ((d == 11 || d == 12 || d == 13) && m == 9 && y == 2030) ||
  (((d == 30 && m == 9) || ((d == 1 || d == 2) && m == 10)) && y == 2031) ||
  ((d == 20 || d == 21) && m == 9 && y == 2032) ||
  ((d == 7 || d == 8 || d == 9) && m == 9 && y == 2033) ||
  ((d == 26 || d == 27 || d == 28) && m == 9 && y == 2034) ||
  ((d == 17 || d == 18) && m == 9 && y == 2035) ||
  ((d >= 3 && d <= 7) && m == 10 && y == 2036) ||
  ((d == 23 || d == 24 || d == 25) && m == 9 && y == 2037) ||
  ((d == 13 || d == 14 || d == 15) && m == 9 && y == 2038) ||
  ((d == 3 || d == 4 || d == 5) && m == 10 && y == 2039) ||
  ((d == 20 || d == 21 || d == 22) && m == 9 && y == 2040) ||
  ((d == 9 || d == 10 || d == 11) && m == 9 && y == 2041) ||
  ((d == 29 || d == 30) && m == 9 && y == 2042) ||
  ((d == 16 || d == 17 || d == 18) && m == 9 && y == 2043) ||
  ((d == 4 || d == 5 || d == 6) && m == 10 && y == 2044) ||
  ((d == 25 || d == 26 || d == 27) && m == 9 && y == 2045) ||
  ((d >= 14 && d <= 17) && m == 9 && y == 2046) ||
  ((d == 4 || d == 5 || d == 7) && m == 10 && y == 2047) ||
  ((d == 21 || d == 22 || d == 23) && m == 9 && y == 2048) ||
  ((d >= 10 && d <= 13) && m == 9 && y == 2049) ||
  ((((d == 29 || d == 30) && m == 9) || (d == 1 && m == 10)) && y == 2050) ||
  (d == 9 && m == 10 && y >= 2013) ||
  (w == @time.Monday && (d == 10 || d == 11) && m == 10 && y > 2020))
}

///|
fn south_korea_krx_business_day(
  y : Int32,
  m : Int32,
  d : Int32,
  w : @time.Weekday,
) -> Bool {
  let year_end_closing = (
      ((d == 29 || d == 30) && w == @time.Friday) || d == 31
    ) &&
    m == 12
  let occasional_closing = (d == 6 && m == 5 && y == 2016) ||
    (d == 2 && m == 10 && y == 2017)
  !year_end_closing && !occasional_closing
}

///|
pub impl @time.CalendarImpl for SouthKorea with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for SouthKorea with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for SouthKorea with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for SouthKorea with fn is_business_day(self, date) {
  self.is_business_day(date)
}
