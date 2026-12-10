// Ported from QuantLib v1.44 ql/experimental/mcbasket/pathpayoff.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andrea Odetti

///|
/// Abstract interface for path-dependent option payoffs.
pub(open) trait PathPayoff {
  fn name(Self) -> String
  fn description(Self) -> String
  fn value(
    Self,
    @linear_algebra.Matrix,
    Array[@observe.Handle[&@yield.YieldTermStructure]],
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
    Array[@linear_algebra.QlArray],
  ) -> Unit raise
  fn basis_system_dimension(Self) -> Int32
  // The typed visitor replaces C++'s dynamic cross-cast from AcyclicVisitor.
  fn accept(Self, @observe.Visitor[&PathPayoff]) -> Unit raise = _
}

///|
impl PathPayoff with fn accept(self, visitor) {
  (visitor.visit)(self)
}
