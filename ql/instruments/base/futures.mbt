// Ported from QuantLib v1.44 ql/instruments/futures.hpp.
// Ported from QuantLib v1.44 ql/instruments/futures.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Ferdinando Ametrano
// Copyright (C) 2015 Maddalena Zanzi

///|
/// Futures date convention (`Futures::Type` in QuantLib).
#derive(Eq)
pub(all) enum Futures {
  IMM
  ASX
  Custom
}

///|
pub impl Show for Futures with fn to_string(self) {
  match self {
    IMM => "IMM"
    ASX => "ASX"
    Custom => "Custom"
  }
}
