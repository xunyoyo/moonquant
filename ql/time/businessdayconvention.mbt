// Ported from QuantLib v1.44 ql/time/businessdayconvention.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2006 Piter Dias
// Copyright (C) 2014 Paolo Mazzocchi
//
// Ported from QuantLib v1.44 ql/time/businessdayconvention.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2004 Jeff Yu
// Copyright (C) 2014 Paolo Mazzocchi

///|
/// Specifies how a calendar adjusts a date that falls on a holiday.
#derive(Eq, Debug)
pub(all) enum BusinessDayConvention {
  Following
  ModifiedFollowing
  Preceding
  ModifiedPreceding
  Unadjusted
  HalfMonthModifiedFollowing
  Nearest
}

///|
pub impl Show for BusinessDayConvention with fn to_string(self) {
  match self {
    Following => "Following"
    ModifiedFollowing => "Modified Following"
    Preceding => "Preceding"
    ModifiedPreceding => "Modified Preceding"
    Unadjusted => "Unadjusted"
    HalfMonthModifiedFollowing => "Half-Month Modified Following"
    Nearest => "Nearest"
  }
}
