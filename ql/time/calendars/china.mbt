// Ported from QuantLib v1.44 ql/time/calendars/china.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/china.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2009, 2010, 2011 StatPro Italia srl
// Copyright (C) 2004 FIMAT Group
// Copyright (C) 2007, 2009, 2010, 2011 StatPro Italia srl
// 
// This file is part of QuantLib, a free-software/open-source library
// for financial quantitative analysts and developers - http://quantlib.org/
// 
// QuantLib is free software: you can redistribute it and/or modify it
// under the terms of the QuantLib license.  You should have received a
// copy of the license along with this program; if not, please email
// <quantlib-dev@lists.sf.net>. The license is also available online at
// <https://www.quantlib.org/license.shtml>.
// 
// This program is distributed in the hope that it will be useful, but WITHOUT
// ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
// FOR A PARTICULAR PURPOSE.  See the license for more details.

///|
#derive(Eq)
pub(all) enum ChinaMarket {
  SSE
  IB
}

///|
pub struct China {
  base : @time.CalendarImplBase
  market : ChinaMarket
}

///|
let china_sse_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let china_ib_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn China::new(market~ : ChinaMarket = SSE) -> China {
  let base = match market {
    SSE => china_sse_shared_base
    IB => china_ib_shared_base
  }
  { base, market, }
}

///|
pub fn China::base(self : China) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn China::name(self : China) -> String {
  match self.market {
    SSE => "Shanghai stock exchange"
    IB => "China inter bank market"
  }
}

///|
pub fn China::is_weekend(_ : China, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn China::is_business_day(self : China, date : @time.Date) -> Bool {
  match self.market {
    SSE => china_sse_business_day(self, date)
    IB => china_sse_business_day(self, date) || is_working_weekend(date)
  }
}

///|
fn china_sse_business_day(calendar : China, date : @time.Date) -> Bool {
  let weekday = date.weekday()
  let (y, m, d) = date.year_month_day()
  !(calendar.is_weekend(weekday) ||
  (d == 1 && m == 1) ||
  (y == 2005 && d == 3 && m == 1) ||
  (y == 2006 && (d == 2 || d == 3) && m == 1) ||
  (y == 2007 && d <= 3 && m == 1) ||
  (y == 2007 && d == 31 && m == 12) ||
  (y == 2009 && d == 2 && m == 1) ||
  (y == 2011 && d == 3 && m == 1) ||
  (y == 2012 && (d == 2 || d == 3) && m == 1) ||
  (y == 2013 && d <= 3 && m == 1) ||
  (y == 2014 && d == 1 && m == 1) ||
  (y == 2015 && d <= 3 && m == 1) ||
  (y == 2017 && d == 2 && m == 1) ||
  (y == 2018 && d == 1 && m == 1) ||
  (y == 2018 && d == 31 && m == 12) ||
  (y == 2019 && d == 1 && m == 1) ||
  (y == 2020 && d == 1 && m == 1) ||
  (y == 2021 && d == 1 && m == 1) ||
  (y == 2022 && d == 3 && m == 1) ||
  (y == 2023 && d == 2 && m == 1) ||
  (y == 2026 && (d == 1 || d == 2) && m == 1) ||
  (y == 2004 && d >= 19 && d <= 28 && m == 1) ||
  (y == 2005 && d >= 7 && d <= 15 && m == 2) ||
  (y == 2006 && ((d >= 26 && m == 1) || (d <= 3 && m == 2))) ||
  (y == 2007 && d >= 17 && d <= 25 && m == 2) ||
  (y == 2008 && d >= 6 && d <= 12 && m == 2) ||
  (y == 2009 && d >= 26 && d <= 30 && m == 1) ||
  (y == 2010 && d >= 15 && d <= 19 && m == 2) ||
  (y == 2011 && d >= 2 && d <= 8 && m == 2) ||
  (y == 2012 && d >= 23 && d <= 28 && m == 1) ||
  (y == 2013 && d >= 11 && d <= 15 && m == 2) ||
  (y == 2014 && d >= 31 && m == 1) ||
  (y == 2014 && d <= 6 && m == 2) ||
  (y == 2015 && d >= 18 && d <= 24 && m == 2) ||
  (y == 2016 && d >= 8 && d <= 12 && m == 2) ||
  (y == 2017 && ((d >= 27 && m == 1) || (d <= 2 && m == 2))) ||
  (y == 2018 && d >= 15 && d <= 21 && m == 2) ||
  (y == 2019 && d >= 4 && d <= 8 && m == 2) ||
  (y == 2020 && (d == 24 || (d >= 27 && d <= 31)) && m == 1) ||
  (y == 2021 && (d == 11 || d == 12 || d == 15 || d == 16 || d == 17) && m == 2) ||
  (y == 2022 && ((d == 31 && m == 1) || (d <= 4 && m == 2))) ||
  (y == 2023 && d >= 23 && d <= 27 && m == 1) ||
  (y == 2024 && (d == 9 || (d >= 12 && d <= 16)) && m == 2) ||
  (
    y == 2025 &&
    ((d >= 28 && d <= 31 && m == 1) || (d >= 3 && d <= 4 && m == 2))
  ) ||
  (y == 2026 && ((d >= 16 && d <= 20) || d == 23) && m == 2) ||
  (y <= 2008 && d == 4 && m == 4) ||
  (y == 2009 && d == 6 && m == 4) ||
  (y == 2010 && d == 5 && m == 4) ||
  (y == 2011 && d >= 3 && d <= 5 && m == 4) ||
  (y == 2012 && d >= 2 && d <= 4 && m == 4) ||
  (y == 2013 && d >= 4 && d <= 5 && m == 4) ||
  (y == 2014 && d == 7 && m == 4) ||
  (y == 2015 && d >= 5 && d <= 6 && m == 4) ||
  (y == 2016 && d == 4 && m == 4) ||
  (y == 2017 && d >= 3 && d <= 4 && m == 4) ||
  (y == 2018 && d >= 5 && d <= 6 && m == 4) ||
  (y == 2019 && d == 5 && m == 4) ||
  (y == 2020 && d == 6 && m == 4) ||
  (y == 2021 && d == 5 && m == 4) ||
  (y == 2022 && d >= 4 && d <= 5 && m == 4) ||
  (y == 2023 && d == 5 && m == 4) ||
  (y == 2024 && d >= 4 && d <= 5 && m == 4) ||
  (y == 2025 && d == 4 && m == 4) ||
  (y == 2026 && d == 6 && m == 4) ||
  (y <= 2007 && d >= 1 && d <= 7 && m == 5) ||
  (y == 2008 && d >= 1 && d <= 2 && m == 5) ||
  (y == 2009 && d == 1 && m == 5) ||
  (y == 2010 && d == 3 && m == 5) ||
  (y == 2011 && d == 2 && m == 5) ||
  (y == 2012 && ((d == 30 && m == 4) || (d == 1 && m == 5))) ||
  (y == 2013 && ((d >= 29 && m == 4) || (d == 1 && m == 5))) ||
  (y == 2014 && d >= 1 && d <= 3 && m == 5) ||
  (y == 2015 && d == 1 && m == 5) ||
  (y == 2016 && d >= 1 && d <= 2 && m == 5) ||
  (y == 2017 && d == 1 && m == 5) ||
  (y == 2018 && ((d == 30 && m == 4) || (d == 1 && m == 5))) ||
  (y == 2019 && d >= 1 && d <= 3 && m == 5) ||
  (y == 2020 && (d == 1 || d == 4 || d == 5) && m == 5) ||
  (y == 2021 && (d == 3 || d == 4 || d == 5) && m == 5) ||
  (y == 2022 && d >= 2 && d <= 4 && m == 5) ||
  (y == 2023 && d >= 1 && d <= 3 && m == 5) ||
  (y == 2024 && d >= 1 && d <= 3 && m == 5) ||
  (y == 2025 && (d == 1 || d == 2 || d == 5) && m == 5) ||
  (y == 2026 && (d == 1 || d == 4 || d == 5) && m == 5) ||
  (y <= 2008 && d == 9 && m == 6) ||
  (y == 2009 && (d == 28 || d == 29) && m == 5) ||
  (y == 2010 && d >= 14 && d <= 16 && m == 6) ||
  (y == 2011 && d >= 4 && d <= 6 && m == 6) ||
  (y == 2012 && d >= 22 && d <= 24 && m == 6) ||
  (y == 2013 && d >= 10 && d <= 12 && m == 6) ||
  (y == 2014 && d == 2 && m == 6) ||
  (y == 2015 && d == 22 && m == 6) ||
  (y == 2016 && d >= 9 && d <= 10 && m == 6) ||
  (y == 2017 && d >= 29 && d <= 30 && m == 5) ||
  (y == 2018 && d == 18 && m == 6) ||
  (y == 2019 && d == 7 && m == 6) ||
  (y == 2020 && d >= 25 && d <= 26 && m == 6) ||
  (y == 2021 && d == 14 && m == 6) ||
  (y == 2022 && d == 3 && m == 6) ||
  (y == 2023 && d >= 22 && d <= 23 && m == 6) ||
  (y == 2024 && d == 10 && m == 6) ||
  (y == 2025 && d == 2 && m == 6) ||
  (y == 2026 && d == 19 && m == 6) ||
  (y <= 2008 && d == 15 && m == 9) ||
  (y == 2010 && d >= 22 && d <= 24 && m == 9) ||
  (y == 2011 && d >= 10 && d <= 12 && m == 9) ||
  (y == 2012 && d == 30 && m == 9) ||
  (y == 2013 && d >= 19 && d <= 20 && m == 9) ||
  (y == 2014 && d == 8 && m == 9) ||
  (y == 2015 && d == 27 && m == 9) ||
  (y == 2016 && d >= 15 && d <= 16 && m == 9) ||
  (y == 2018 && d == 24 && m == 9) ||
  (y == 2019 && d == 13 && m == 9) ||
  (y == 2021 && (d == 20 || d == 21) && m == 9) ||
  (y == 2022 && d == 12 && m == 9) ||
  (y == 2023 && d == 29 && m == 9) ||
  (y == 2024 && d >= 16 && d <= 17 && m == 9) ||
  (y == 2026 && d == 25 && m == 9) ||
  (y <= 2007 && d >= 1 && d <= 7 && m == 10) ||
  (y == 2008 && ((d >= 29 && m == 9) || (d <= 3 && m == 10))) ||
  (y == 2009 && d >= 1 && d <= 8 && m == 10) ||
  (y == 2010 && d >= 1 && d <= 7 && m == 10) ||
  (y == 2011 && d >= 1 && d <= 7 && m == 10) ||
  (y == 2012 && d >= 1 && d <= 7 && m == 10) ||
  (y == 2013 && d >= 1 && d <= 7 && m == 10) ||
  (y == 2014 && d >= 1 && d <= 7 && m == 10) ||
  (y == 2015 && d >= 1 && d <= 7 && m == 10) ||
  (y == 2016 && d >= 3 && d <= 7 && m == 10) ||
  (y == 2017 && d >= 2 && d <= 6 && m == 10) ||
  (y == 2018 && d >= 1 && d <= 5 && m == 10) ||
  (y == 2019 && d >= 1 && d <= 7 && m == 10) ||
  (y == 2020 && d >= 1 && d <= 2 && m == 10) ||
  (y == 2020 && d >= 5 && d <= 8 && m == 10) ||
  (y == 2021 && (d == 1 || d == 4 || d == 5 || d == 6 || d == 7) && m == 10) ||
  (y == 2022 && d >= 3 && d <= 7 && m == 10) ||
  (y == 2023 && d >= 2 && d <= 6 && m == 10) ||
  (y == 2024 && ((d >= 1 && d <= 4) || d == 7) && m == 10) ||
  (y == 2025 && ((d >= 1 && d <= 3) || (d >= 6 && d <= 8)) && m == 10) ||
  (y == 2026 && ((d >= 1 && d <= 2) || (d >= 5 && d <= 7)) && m == 10) ||
  (y == 2015 && d >= 3 && d <= 4 && m == 9))
}

///|
let china_working_weekends : Array[Int32] = [
  20050205, 20050206, 20050430, 20050508, 20051008, 20051009, 20051231, 20060128,
  20060429, 20060430, 20060930, 20061230, 20061231, 20070217, 20070225, 20070428,
  20070429, 20070929, 20070930, 20071229, 20080202, 20080203, 20080504, 20080927,
  20080928, 20090104, 20090124, 20090201, 20090531, 20090927, 20091010, 20100220,
  20100221, 20100612, 20100613, 20100919, 20100925, 20100926, 20101009, 20110130,
  20110212, 20110402, 20111008, 20111009, 20111231, 20120121, 20120129, 20120331,
  20120401, 20120428, 20120929, 20130105, 20130106, 20130216, 20130217, 20130407,
  20130427, 20130428, 20130608, 20130609, 20130922, 20130929, 20131012, 20140126,
  20140208, 20140504, 20140928, 20141011, 20150104, 20150215, 20150228, 20150906,
  20151010, 20160206, 20160214, 20160612, 20160918, 20161008, 20161009, 20170122,
  20170204, 20170401, 20170527, 20170930, 20180211, 20180224, 20180408, 20180428,
  20180929, 20180930, 20181229, 20190202, 20190203, 20190428, 20190505, 20190929,
  20191012, 20200119, 20200426, 20200509, 20200628, 20200927, 20201010, 20210207,
  20210220, 20210425, 20210508, 20210918, 20210926, 20211009, 20220129, 20220130,
  20220402, 20220424, 20220507, 20221008, 20221009, 20230128, 20230129, 20230423,
  20230506, 20230625, 20231007, 20231008, 20240204, 20240209, 20240218, 20240407,
  20240428, 20240511, 20240914, 20240929, 20241012, 20250126, 20250208, 20250427,
  20250928, 20251011, 20260104, 20260214, 20260228, 20260509, 20260920, 20261010,
]

///|
fn is_working_weekend(date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let key = year * 10000 + month * 100 + day
  let mut low = 0
  let mut high = china_working_weekends.length()
  while low < high {
    let middle = low + (high - low) / 2
    let candidate = china_working_weekends[middle]
    if candidate < key {
      low = middle + 1
    } else {
      high = middle
    }
  }
  low < china_working_weekends.length() && china_working_weekends[low] == key
}

///|
pub impl @time.CalendarImpl for China with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for China with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for China with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for China with fn is_business_day(self, date) {
  self.is_business_day(date)
}
