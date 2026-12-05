// Ported from QuantLib v1.44 ql/time/frequency.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2008 StatPro Italia srl
//
// Ported from QuantLib v1.44 ql/time/frequency.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2008 StatPro Italia srl

///|
/// Frequency of events on a schedule.
#derive(Eq, Debug)
pub(all) enum Frequency {
  NoFrequency
  Once
  Annual
  Semiannual
  EveryFourthMonth
  Quarterly
  Bimonthly
  Monthly
  EveryFourthWeek
  Biweekly
  Weekly
  Daily
  OtherFrequency
}

///|
/// Returns the integer code assigned by QuantLib to this frequency.
pub fn Frequency::to_int(self : Frequency) -> Int32 {
  match self {
    NoFrequency => -1
    Once => 0
    Annual => 1
    Semiannual => 2
    EveryFourthMonth => 3
    Quarterly => 4
    Bimonthly => 6
    Monthly => 12
    EveryFourthWeek => 13
    Biweekly => 26
    Weekly => 52
    Daily => 365
    OtherFrequency => 999
  }
}

///|
/// Converts a QuantLib frequency code, raising for an unrecognized code.
pub fn Frequency::from_int(code : Int32) -> Frequency raise @base.QlError {
  match code {
    -1 => NoFrequency
    0 => Once
    1 => Annual
    2 => Semiannual
    3 => EveryFourthMonth
    4 => Quarterly
    6 => Bimonthly
    12 => Monthly
    13 => EveryFourthWeek
    26 => Biweekly
    52 => Weekly
    365 => Daily
    999 => OtherFrequency
    _ => @base.ql_fail("unknown frequency (\{code})")
  }
}

///|
pub impl Show for Frequency with fn to_string(self) {
  match self {
    NoFrequency => "No-Frequency"
    Once => "Once"
    Annual => "Annual"
    Semiannual => "Semiannual"
    EveryFourthMonth => "Every-Fourth-Month"
    Quarterly => "Quarterly"
    Bimonthly => "Bimonthly"
    Monthly => "Monthly"
    EveryFourthWeek => "Every-fourth-week"
    Biweekly => "Biweekly"
    Weekly => "Weekly"
    Daily => "Daily"
    OtherFrequency => "Unknown frequency"
  }
}
