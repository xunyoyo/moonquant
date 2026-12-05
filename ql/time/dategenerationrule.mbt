// Ported from QuantLib v1.44 ql/time/dategenerationrule.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2008 StatPro Italia srl
//
// Ported from QuantLib v1.44 ql/time/dategenerationrule.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2008 StatPro Italia srl

///|
/// Specifies how a schedule generates dates from its effective and termination dates.
#derive(Eq, Debug)
pub(all) enum DateGeneration {
  Backward
  Forward
  Zero
  ThirdWednesday
  ThirdWednesdayInclusive
  Twentieth
  TwentiethIMM
  OldCDS
  CDS
  CDS2015
}

///|
/// MoonBit alias for QuantLib's nested `DateGeneration::Rule`.
pub type Rule = DateGeneration

///|
pub impl Show for DateGeneration with fn to_string(self) {
  match self {
    Backward => "Backward"
    Forward => "Forward"
    Zero => "Zero"
    ThirdWednesday => "ThirdWednesday"
    ThirdWednesdayInclusive => "ThirdWednesdayInclusive"
    Twentieth => "Twentieth"
    TwentiethIMM => "TwentiethIMM"
    OldCDS => "OldCDS"
    CDS => "CDS"
    CDS2015 => "CDS2015"
  }
}
