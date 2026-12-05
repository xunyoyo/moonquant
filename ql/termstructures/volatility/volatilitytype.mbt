// Ported from QuantLib v1.44 ql/termstructures/volatility/volatilitytype.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Peter Caspers

///|
/// Volatility distribution used by a term structure.
#derive(Eq)
pub(all) enum VolatilityType {
  /// Shifted lognormal volatility, with an additive displacement.
  ShiftedLognormal
  /// Normal volatility, with an additive displacement in price units.
  Normal
}

///|
/// Formats the volatility type using QuantLib's stream representation.
pub impl Show for VolatilityType with fn output(self, logger) {
  match self {
    ShiftedLognormal => logger.write_string("ShiftedLognormal")
    Normal => logger.write_string("Normal")
  }
}
