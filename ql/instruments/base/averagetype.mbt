// Ported from QuantLib v1.44 ql/instruments/averagetype.hpp.
// Ported from QuantLib v1.44 ql/instruments/averagetype.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004, 2007 Ferdinando Ametrano
// Copyright (C) 2004, 2007 StatPro Italia srl

///|
/// Averaging algorithm (`Average::Type` in QuantLib).
#derive(Eq)
pub(all) enum Average {
  Arithmetic
  Geometric
}

///|
pub impl Show for Average with fn to_string(self) {
  match self {
    Arithmetic => "Arithmetic"
    Geometric => "Geometric"
  }
}
