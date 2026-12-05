// Ported from QuantLib v1.44 ql/position.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 StatPro Italia srl
//
// Ported from QuantLib v1.44 ql/position.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Cristina Duminuco

///|
/// Long or short position in a financial instrument.
#derive(Eq)
pub(all) enum Position {
  Long
  Short
}

///|
/// MoonBit alias for QuantLib's nested `Position::Type`.
pub type Type = Position

///|
/// Formats the position using QuantLib's stream representation.
pub impl Show for Position with fn output(self, logger) {
  match self {
    Long => logger.write_string("Long")
    Short => logger.write_string("Short")
  }
}
