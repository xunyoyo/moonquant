// Ported from QuantLib v1.44 ql/instruments/doublebarriertype.hpp.
// Ported from QuantLib v1.44 ql/instruments/doublebarriertype.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Thema Consulting SA

///|
/// Double-barrier activation style (`DoubleBarrier::Type` in QuantLib).
#derive(Eq)
pub(all) enum DoubleBarrier {
  KnockIn
  KnockOut
  KIKO
  KOKI
}

///|
pub impl Show for DoubleBarrier with fn to_string(self) {
  match self {
    KnockIn => "KnockIn"
    KnockOut => "KnockOut"
    KIKO => "KI lo+KO up"
    KOKI => "KO lo+KI up"
  }
}
