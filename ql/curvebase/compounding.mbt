// Ported from QuantLib v1.44 ql/compounding.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006, 2007 Ferdinando Ametrano

///|
/// Interest rate compounding rule.
/// `SimpleThenCompounded` and `CompoundedThenSimple` depend on a cashflow's
/// position and should not be used without that context.
#derive(Eq)
pub(all) enum Compounding {
  /// The factor is `1 + r*t`.
  Simple
  /// The factor is `(1 + r)^t`.
  Compounded
  /// The factor is `e^(r*t)`.
  Continuous
  /// Simple up to the first period, then compounded.
  SimpleThenCompounded
  /// Compounded up to the first period, then simple.
  CompoundedThenSimple
}

///|
/// Formats the compounding rule using QuantLib's stream representation.
pub impl Show for Compounding with fn output(self, logger) {
  match self {
    Simple => logger.write_string("Simple")
    Compounded => logger.write_string("Compounded")
    Continuous => logger.write_string("Continuous")
    SimpleThenCompounded => logger.write_string("SimpleThenCompounded")
    CompoundedThenSimple => logger.write_string("CompoundedThenSimple")
  }
}
