// Ported from QuantLib v1.44 ql/time/timeunit.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
//
// Ported from QuantLib v1.44 ql/time/timeunit.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano

///|
/// Units used to describe time periods.
#derive(Eq, Debug)
pub(all) enum TimeUnit {
  Days
  Weeks
  Months
  Years
  Hours
  Minutes
  Seconds
  Milliseconds
  Microseconds
}

///|
/// Formats time units using their QuantLib stream labels.
pub impl Show for TimeUnit with fn to_string(self) {
  match self {
    Days => "Days"
    Weeks => "Weeks"
    Months => "Months"
    Years => "Years"
    Hours => "Hours"
    Minutes => "Minutes"
    Seconds => "Seconds"
    Milliseconds => "Milliseconds"
    Microseconds => "Microseconds"
  }
}
