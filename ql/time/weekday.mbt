// Ported from QuantLib v1.44 ql/time/weekday.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2004, 2005, 2006 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2006 Toyin Akin
//
// Ported from QuantLib v1.44 ql/time/weekday.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2004, 2005, 2006 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2006 Toyin Akin

///|
/// Day of the week in QuantLib order, from Sunday through Saturday.
#derive(Eq, Debug)
pub(all) enum Weekday {
  Sunday
  Monday
  Tuesday
  Wednesday
  Thursday
  Friday
  Saturday
}

///|
pub let sun : Weekday = Sunday

///|
pub let mon : Weekday = Monday

///|
pub let tue : Weekday = Tuesday

///|
pub let wed : Weekday = Wednesday

///|
pub let thu : Weekday = Thursday

///|
pub let fri : Weekday = Friday

///|
pub let sat : Weekday = Saturday

///|
/// Returns the QuantLib weekday number, with Sunday as 1 and Saturday as 7.
pub fn Weekday::to_int(self : Weekday) -> Int32 {
  match self {
    Sunday => 1
    Monday => 2
    Tuesday => 3
    Wednesday => 4
    Thursday => 5
    Friday => 6
    Saturday => 7
  }
}

///|
/// Converts a QuantLib weekday number, raising for values outside 1 through 7.
pub fn Weekday::from_int(code : Int32) -> Weekday raise @base.QlError {
  match code {
    1 => Sunday
    2 => Monday
    3 => Tuesday
    4 => Wednesday
    5 => Thursday
    6 => Friday
    7 => Saturday
    _ => @base.ql_fail("unknown weekday")
  }
}

///|
pub(all) struct LongWeekdayHolder {
  mut d : Weekday
}

///|
pub(all) struct ShortWeekdayHolder {
  mut d : Weekday
}

///|
pub(all) struct ShortestWeekdayHolder {
  mut d : Weekday
}

///|
/// Formats the weekday using its full name.
pub fn long_weekday(d : Weekday) -> LongWeekdayHolder {
  { d, }
}

///|
/// Formats the weekday using three letters.
pub fn short_weekday(d : Weekday) -> ShortWeekdayHolder {
  { d, }
}

///|
/// Formats the weekday using two letters.
pub fn shortest_weekday(d : Weekday) -> ShortestWeekdayHolder {
  { d, }
}

///|
pub impl Show for Weekday with fn to_string(self) {
  Show::to_string(long_weekday(self))
}

///|
pub impl Show for LongWeekdayHolder with fn to_string(self) {
  match self.d {
    Sunday => "Sunday"
    Monday => "Monday"
    Tuesday => "Tuesday"
    Wednesday => "Wednesday"
    Thursday => "Thursday"
    Friday => "Friday"
    Saturday => "Saturday"
  }
}

///|
pub impl Show for ShortWeekdayHolder with fn to_string(self) {
  match self.d {
    Sunday => "Sun"
    Monday => "Mon"
    Tuesday => "Tue"
    Wednesday => "Wed"
    Thursday => "Thu"
    Friday => "Fri"
    Saturday => "Sat"
  }
}

///|
pub impl Show for ShortestWeekdayHolder with fn to_string(self) {
  match self.d {
    Sunday => "Su"
    Monday => "Mo"
    Tuesday => "Tu"
    Wednesday => "We"
    Thursday => "Th"
    Friday => "Fr"
    Saturday => "Sa"
  }
}
