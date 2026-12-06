// Ported from QuantLib v1.44 ql/time/calendars/israel.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/israel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Paolo Mazzocchi
// Copyright (C) 2015 Riccardo Barone

///|
#derive(Eq)
pub(all) enum IsraelMarket {
  Settlement
  TASE
  SHIR
  Telbor
}

///|
pub struct Israel {
  base : @time.CalendarImplBase
  market : IsraelMarket
}

///|
let israel_tase_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let israel_shir_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let israel_telbor_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Israel::new(market~ : IsraelMarket = TASE) -> Israel {
  let base = match market {
    Settlement | TASE => israel_tase_base
    SHIR => israel_shir_base
    Telbor => israel_telbor_base
  }
  { base, market, }
}

///|
pub fn Israel::base(self : Israel) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Israel::name(self : Israel) -> String {
  match self.market {
    Settlement | TASE => "Tel Aviv stock exchange"
    SHIR => "SHIR fixing calendar"
    Telbor => "Telbor fixing calendar"
  }
}

///|
pub fn Israel::is_weekend(self : Israel, weekday : @time.Weekday) -> Bool {
  match self.market {
    Settlement | TASE | SHIR | Telbor =>
      weekday == @time.Saturday || weekday == @time.Sunday
  }
}

///|
fn israel_known_date(date : @time.Date, dates : String) -> Bool {
  let (year, month, day) = date.year_month_day()
  let key = year * 10000 + month * 100 + day
  dates.contains("|" + key.to_string() + "|")
}

///|
fn israel_purim(date : @time.Date) -> Bool {
  israel_known_date(
    date, "|20000321|20010309|20020226|20030318|20040307|20050325|20060314|20070304|20080321|20090310|20100228|20110320|20120308|20130224|20140316|20150305|20160324|20170312|20180301|20190321|20200310|20210226|20220317|20230307|20240324|20250314|20260303|20270323|20280312|20290301|20300319|20310309|20320226|20330315|20340305|20350325|20360313|20370301|20380321|20390310|20400228|20410317|20420306|20430326|20440313|20450303|20460322|20470312|20480228|20490318|20500308|",
  )
}

///|
fn israel_passover_first(date : @time.Date) -> Bool {
  israel_known_date(
    date, "|20000420|20010408|20020328|20030417|20040406|20050424|20060413|20070403|20080420|20090409|20100330|20110419|20120407|20130326|20140415|20150404|20160423|20170411|20180331|20190420|20200409|20210328|20220416|20230406|20240423|20250413|20260402|20270422|20280411|20290331|20300418|20310408|20320327|20330414|20340404|20350424|20360412|20370331|20380420|20390409|20400329|20410416|20420405|20430425|20440412|20450402|20460421|20470411|20480329|20490417|20500407|",
  )
}

///|
fn israel_independence_day(date : @time.Date) -> Bool {
  israel_known_date(
    date, "|20000510|20010426|20020417|20030507|20040427|20050512|20060503|20070424|20080508|20090429|20100420|20110510|20120426|20130416|20140506|20150423|20160512|20170502|20180419|20190509|20200429|20210415|20220505|20230426|20240514|20250501|20260422|20270512|20280502|20290419|20300508|20310429|20320415|20330504|20340425|20350515|20360501|20370421|20380510|20390428|20400418|20410507|20420424|20430514|20440503|20450420|20460510|20470501|20480416|20490506|20500427|",
  )
}

///|
fn israel_shavuot(date : @time.Date) -> Bool {
  israel_known_date(
    date, "|20000609|20010528|20020517|20030606|20040526|20050613|20060602|20070523|20080609|20090529|20100519|20110608|20120527|20130515|20140604|20150524|20160612|20170531|20180520|20190609|20200529|20210517|20220605|20230526|20240612|20250602|20260522|20270611|20280531|20290520|20300607|20310528|20320516|20330603|20340524|20350613|20360601|20370520|20380609|20390529|20400518|20410605|20420525|20430614|20440601|20450522|20460610|20470531|20480518|20490606|20500527|",
  )
}

///|
fn israel_fast_day(date : @time.Date) -> Bool {
  israel_known_date(
    date, "|20000810|20010729|20020718|20030807|20040727|20050814|20060803|20070724|20080810|20090730|20100720|20110809|20120729|20130716|20140805|20150726|20160814|20170801|20180722|20190811|20200730|20210718|20220807|20230727|20240813|20250803|20260723|20270812|20280801|20290722|20300808|20310729|20320718|20330804|20340725|20350814|20360803|20370721|20380810|20390731|20400719|20410806|20420727|20430816|20440802|20450723|20460812|20470801|20480719|20490808|20500728|",
  )
}

///|
fn israel_new_year(date : @time.Date) -> Bool {
  israel_known_date(
    date, "|20000930|20010917|20020907|20030927|20040916|20051004|20060923|20070913|20080930|20090919|20100909|20110929|20120917|20130905|20140925|20150914|20161003|20170921|20180910|20190930|20200919|20210907|20220926|20230916|20241003|20250923|20260912|20271002|20280921|20290910|20300928|20310918|20320906|20330924|20340914|20351004|20360922|20370910|20380930|20390919|20400908|20410926|20420915|20431005|20440922|20450912|20461001|20470921|20480908|20490927|20500917|",
  )
}

///|
fn israel_yom_kippur(date : @time.Date) -> Bool raise @base.QlError {
  israel_new_year(date.add_days(-9))
}

///|
fn israel_sukkot(date : @time.Date) -> Bool raise @base.QlError {
  israel_yom_kippur(date.add_days(-5))
}

///|
fn israel_simchat_torah(date : @time.Date) -> Bool raise @base.QlError {
  israel_sukkot(date.add_days(-7))
}

///|
fn israel_memorial_day(date : @time.Date) -> Bool raise @base.QlError {
  israel_independence_day(date.add_days(1))
}

///|
fn israel_tase_business_day(date : @time.Date) -> Bool raise @base.QlError {
  let weekday = date.weekday()
  let year = date.year()
  let switch_date = @time.Date::new(2026, 1, 5)
  let weekend = if date >= switch_date {
    weekday == @time.Saturday || weekday == @time.Sunday
  } else {
    weekday == @time.Friday || weekday == @time.Saturday
  }
  !(weekend ||
  israel_purim(date) ||
  (year <= 2020 && israel_passover_first(date.add_days(1))) ||
  israel_passover_first(date) ||
  israel_passover_first(date.add_days(-5)) ||
  israel_passover_first(date.add_days(-6)) ||
  israel_memorial_day(date) ||
  israel_independence_day(date) ||
  (year <= 2020 && israel_shavuot(date.add_days(1))) ||
  israel_shavuot(date) ||
  israel_fast_day(date) ||
  (year <= 2019 && israel_new_year(date.add_days(1))) ||
  israel_new_year(date) ||
  israel_new_year(date.add_days(-1)) ||
  israel_yom_kippur(date.add_days(1)) ||
  israel_yom_kippur(date) ||
  israel_sukkot(date.add_days(1)) ||
  israel_sukkot(date) ||
  israel_simchat_torah(date.add_days(1)) ||
  israel_simchat_torah(date))
}

///|
fn israel_telbor_business_day(date : @time.Date) -> Bool raise @base.QlError {
  let weekday = date.weekday()
  let day = date.day()
  let month = date.month()
  let year = date.year()
  let weekend = weekday == @time.Saturday || weekday == @time.Sunday
  let election = (
      ((day == 9 && month == 4) || (day == 17 && month == 9)) && year == 2019
    ) ||
    (day == 2 && month == 3 && year == 2020)
  let abroad_holiday = (
      ((day == 22 && month == 4) || (day == 27 && month == 5)) && year == 2019
    ) ||
    (
      (
        ((day == 10 || day == 13) && month == 4) ||
        ((day == 8 || day == 25) && month == 5)
      ) &&
      year == 2020
    )
  let spring_bank_holiday = day >= 25 &&
    weekday == @time.Monday &&
    month == 5 &&
    year != 2002 &&
    year != 2012
  !(weekend ||
  (day == 1 && month == 1) ||
  election ||
  abroad_holiday ||
  israel_purim(date) ||
  israel_purim(date.add_days(-1)) ||
  israel_passover_first(date.add_days(1)) ||
  israel_passover_first(date) ||
  israel_passover_first(date.add_days(-6)) ||
  israel_independence_day(date) ||
  israel_shavuot(date) ||
  israel_fast_day(date) ||
  israel_new_year(date) ||
  israel_new_year(date.add_days(-1)) ||
  israel_yom_kippur(date) ||
  israel_sukkot(date) ||
  israel_simchat_torah(date) ||
  spring_bank_holiday ||
  (day == 25 && month == 12) ||
  (day == 26 && month == 12 && year >= 2000 && year != 2020))
}

///|
fn israel_shir_business_day(date : @time.Date) -> Bool raise @base.QlError {
  let weekday = date.weekday()
  let day = date.day()
  let month = date.month()
  let year = date.year()
  let day_of_year = date.day_of_year()
  let weekend = weekday == @time.Saturday || weekday == @time.Sunday
  let spring_bank_holiday = day >= 25 &&
    weekday == @time.Monday &&
    month == 5 &&
    year != 2022
  let abroad_holiday = (day == 1 && month == 1) ||
    day_of_year == @time.WesternImpl::easter_monday(year) - 3 ||
    spring_bank_holiday ||
    (day == 3 && month == 6 && year == 2022) ||
    (day == 25 && month == 12) ||
    (day == 26 && month == 12)
  let unpublished_fixing = (day == 27 && month == 2 && year == 2024) ||
    (day == 1 && month == 11 && year == 2022) ||
    (day == 2 && month == 1 && year == 2023) ||
    (day == 10 && month == 4 && year == 2023)
  !(weekend ||
  israel_purim(date) ||
  israel_purim(date.add_days(-1)) ||
  israel_passover_first(date.add_days(1)) ||
  israel_passover_first(date) ||
  israel_passover_first(date.add_days(-6)) ||
  israel_independence_day(date) ||
  israel_shavuot(date) ||
  israel_fast_day(date) ||
  israel_new_year(date.add_days(1)) ||
  israel_new_year(date) ||
  israel_new_year(date.add_days(-1)) ||
  israel_yom_kippur(date.add_days(1)) ||
  israel_yom_kippur(date) ||
  israel_sukkot(date) ||
  israel_simchat_torah(date) ||
  unpublished_fixing ||
  abroad_holiday)
}

///|
pub fn Israel::is_business_day(
  self : Israel,
  date : @time.Date,
) -> Bool raise @base.QlError {
  match self.market {
    Settlement | TASE => israel_tase_business_day(date)
    SHIR => israel_shir_business_day(date)
    Telbor => israel_telbor_business_day(date)
  }
}

///|
pub impl @time.CalendarImpl for Israel with fn base(self) {
  self.base
}

///|
pub impl @time.CalendarImpl for Israel with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Israel with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Israel with fn is_business_day(self, date) {
  self.is_business_day(date)
}
