// Ported from QuantLib v1.44 `ql/pricingengine.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2007 StatPro Italia srl

///|
/// The C++ interface is named PricingEngine, but that name is already used by
/// the existing callback object in this package. D0049 approves this name.
pub(open) trait AbstractPricingEngine: @observe.Observable {
  fn reset(Self) -> Unit
  fn calculate(Self) -> Unit raise
}

///|
pub(open) trait PricingEngineArguments {
  fn validate(Self) -> Unit raise
}

///|
pub(open) trait PricingEngineResults {
  fn reset(Self) -> Unit
}

///|
pub struct GenericEngine[A, R] {
  node : @observe.Node
  arguments : A
  results : R
}

///|
pub fn[A, R] GenericEngine::new(
  arguments : A,
  results : R,
) -> GenericEngine[A, R] {
  { node: @observe.Node::new(), arguments, results, }
}

///|
pub impl[A, R] @observe.Observable for GenericEngine[A, R] with fn node(self) {
  self.node
}

///|
pub fn[A, R] GenericEngine::get_arguments(self : GenericEngine[A, R]) -> A {
  self.arguments
}

///|
pub fn[A, R] GenericEngine::get_results(self : GenericEngine[A, R]) -> R {
  self.results
}

///|
pub fn[A, R : PricingEngineResults] GenericEngine::reset(
  self : GenericEngine[A, R],
) -> Unit {
  PricingEngineResults::reset(self.results)
}

///|
pub fn[A, R] GenericEngine::update(self : GenericEngine[A, R]) -> Unit {
  self.node.touch()
}
