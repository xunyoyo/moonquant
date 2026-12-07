// Ported from QuantLib v1.44 ql/payoff.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2006 Ferdinando Ametrano
// Copyright (C) 2006 StatPro Italia srl

///|
/// Abstract interface for option payoffs.
pub(open) trait Payoff {
  // Use the name for output and comparison. Dispatch belongs in trait methods.
  fn name(Self) -> String
  fn description(Self) -> String
  fn evaluate(Self, Double) -> Double raise
  /// Cross-package downcast hook. A downstream package that owns a child
  /// trait overrides this and publishes self to its typed slot (K0056).
  fn publish_self(Self) -> Unit = _
  // Models the dynamic cast to FloatingTypePayoff in partial lookback options.
  fn floating_option_type(Self) -> OptionType? = _
  // The typed visitor replaces the C++ dynamic cross-cast. Incompatible
  // visitors are rejected at compile time.
  fn accept(Self, @observe.Visitor[&Payoff]) -> Unit raise = _
}

///|
impl Payoff with fn publish_self(_) {
  ()
}

///|
impl Payoff with fn floating_option_type(_) {
  None
}

///|
impl Payoff with fn accept(self, visitor) {
  accept_default(self, visitor)
}

///|
/// Run the base implementation of `Payoff::accept`. An override can delegate
/// here to pass the payoff to the visitor without dispatching again.
///
/// ```mbt nocheck
/// impl @valuation.Payoff for CountingPayoff with fn accept(self, visitor) {
///   self.accepts += 1
///   @valuation.accept_default(self, visitor)
/// }
/// ```
pub fn accept_default(
  payoff : &Payoff,
  visitor : @observe.Visitor[&Payoff],
) -> Unit raise {
  (visitor.visit)(payoff)
}
