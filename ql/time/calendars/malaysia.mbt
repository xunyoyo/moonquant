// Ported from QuantLib v1.44 ql/time/calendars/malaysia.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/malaysia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Lawrenz Law

///|
/// The supported market for the Kuala Lumpur stock exchange calendar.
#derive(Eq)
pub(all) enum MalaysiaMarket {
  KLSE
}

///|
/// Holiday calendar for the Kuala Lumpur stock exchange.
pub struct Malaysia {
  base : @time.CalendarImplBase
}

///|
let malaysia_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// Creates a calendar for the supported Bursa Malaysia market (K0036).
pub fn Malaysia::new(market~ : MalaysiaMarket = KLSE) -> Malaysia {
  ignore(market)
  { base: malaysia_base, }
}

///|
pub fn Malaysia::base(self : Malaysia) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Malaysia::name(_ : Malaysia) -> String {
  "Kuala Lumpur stock exchange"
}

///|
pub fn Malaysia::is_weekend(_ : Malaysia, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
// The source dates are kept as sorted YYYYMMDD keys, matching the upstream
// binary-search lookup over its tabulated holiday dates.
let malaysia_tabulated_holidays : Array[Int32] = [
  // 2015
  20150103, 20150202, 20150203, 20150219, 20150220, 20150504, 20150606, 20150704,
  20150717, 20150718, 20150924, 20151014, 20151110, 20151224,
  // 2016
   20160124, 20160125, 20160208, 20160209, 20160502, 20160521, 20160604, 20160622,
  20160706, 20160707, 20160912, 20161002, 20161003, 20161029, 20161212, 20161226,
  // 2017
   20170102, 20170128, 20170129, 20170130, 20170209, 20170211, 20170424, 20170510,
  20170603, 20170611, 20170612, 20170625, 20170626, 20170627, 20170901, 20170904,
  20170922, 20171018, 20171201,
  // 2018
   20180131, 20180216, 20180217, 20180509, 20180510, 20180511, 20180529, 20180602,
  20180615, 20180616, 20180822, 20180910, 20180911, 20180917, 20181106, 20181120,
  // 2019
   20190121, 20190205, 20190206, 20190520, 20190522, 20190605, 20190606, 20190730,
  20190811, 20190812, 20190901, 20190902, 20190909, 20191027, 20191028, 20191109,
  // 2020
   20200125, 20200126, 20200127, 20200209, 20200507, 20200510, 20200511, 20200524,
  20200525, 20200526, 20200608, 20200731, 20200820, 20201029, 20201114,
  // 2021
   20210128, 20210212, 20210213, 20210429, 20210513, 20210514, 20210526, 20210607,
  20210720, 20210810, 20211019, 20211104, 20211203,
  // 2022
   20220118, 20220201, 20220202, 20220203, 20220419, 20220502, 20220503, 20220504,
  20220515, 20220516, 20220606, 20220710, 20220711, 20220730, 20221009, 20221010,
  20221024, 20221118, 20221128, 20221226,
  // 2023
   20230102, 20230122, 20230123, 20230124, 20230205, 20230206, 20230408, 20230421,
  20230422, 20230423, 20230424, 20230504, 20230605, 20230629, 20230719, 20230928,
  20231112, 20231113,
  // 2024
   20240125, 20240210, 20240211, 20240212, 20240328, 20240410, 20240411, 20240522,
  20240603, 20240617, 20240707, 20240708, 20240916, 20241031,
  // 2025
   20250129, 20250130, 20250211, 20250318, 20250330, 20250331, 20250401, 20250512,
  20250602, 20250607, 20250627, 20250901, 20250905, 20250915, 20251020,
  // 2026
   20260201, 20260202, 20260217, 20260218, 20260307, 20260320, 20260321, 20260322,
  20260323, 20260527, 20260531, 20260601, 20260617, 20260825, 20261108, 20261109,
  // 2027
   20270122, 20270206, 20270207, 20270224, 20270310, 20270311, 20270517, 20270520,
  20270605, 20270606, 20270815, 20271030,
]

///|
fn malaysia_is_tabulated_holiday(key : Int32) -> Bool {
  let mut lower = 0
  let mut upper = malaysia_tabulated_holidays.length()
  while lower < upper {
    let middle = lower + (upper - lower) / 2
    let holiday = malaysia_tabulated_holidays[middle]
    if holiday < key {
      lower = middle + 1
    } else {
      upper = middle
    }
  }
  lower < malaysia_tabulated_holidays.length() &&
  malaysia_tabulated_holidays[lower] == key
}

///|
pub fn Malaysia::is_business_day(self : Malaysia, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let key = year * 10000 + month * 100 + day
  let is_fixed_holiday = (day == 1 && month == 1) ||
    (day == 1 && month == 2) ||
    (day == 1 && month == 5) ||
    (day == 31 && month == 8) ||
    (day == 16 && month == 9 && year >= 2010) ||
    (day == 25 && month == 12)
  !(self.is_weekend(date.weekday()) ||
  is_fixed_holiday ||
  malaysia_is_tabulated_holiday(key))
}

///|
pub impl @time.CalendarImpl for Malaysia with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Malaysia with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Malaysia with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Malaysia with fn is_business_day(self, date) {
  self.is_business_day(date)
}
