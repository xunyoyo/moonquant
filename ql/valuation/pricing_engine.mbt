// Ported from QuantLib v1.44 `ql/pricingengine.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2007 StatPro Italia srl

///|
struct PricingEngine[A, R] {
  node : @observe.Node
  calculate : (A) -> R raise
  mut calculation_count : UInt64
}

///|
pub fn[A, R] PricingEngine::new(
  calculate : (A) -> R raise,
) -> PricingEngine[A, R] {
  { node: @observe.Node::new(), calculate, calculation_count: 0UL, }
}

///|
pub impl[A, R] @observe.Observable for PricingEngine[A, R] with fn node(self) {
  self.node
}

///|
pub fn[A, R] PricingEngine::calculate(
  self : PricingEngine[A, R],
  arguments : A,
) -> R raise {
  ignore(self.node.verify())
  let result = (self.calculate)(arguments)
  self.calculation_count += 1UL
  result
}

///|
pub fn[A, R] PricingEngine::calculation_count(
  self : PricingEngine[A, R],
) -> UInt64 {
  self.calculation_count
}
