// Ported from QuantLib v1.44 ql/instruments/barriertype.hpp.
// Ported from QuantLib v1.44 ql/instruments/barriertype.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Neil Firth
// Copyright (C) 2003, 2004, 2007 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2007 StatPro Italia srl

///|
/// Barrier direction and activation style (`Barrier::Type` in QuantLib).
#derive(Eq)
pub(all) enum Barrier {
  DownIn
  UpIn
  DownOut
  UpOut
}

///|
pub impl Show for Barrier with fn to_string(self) {
  match self {
    DownIn => "Down&In"
    UpIn => "Up&In"
    DownOut => "Down&Out"
    UpOut => "Up&Out"
  }
}
