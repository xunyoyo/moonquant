// Ported from QuantLib v1.44 ql/instruments/compositeinstrument.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 StatPro Italia srl

///|
priv struct CompositeTestInstrument {
  base : @valuation.InstrumentBase
  price_node : @observe.Node
  mut price : Double
}

///|
impl @observe.Observable for CompositeTestInstrument with fn node(self) {
  self.base.node()
}

///|
impl @valuation.Instrument for CompositeTestInstrument with fn base(self) {
  self.base
}

///|
impl @valuation.Instrument for CompositeTestInstrument with fn is_expired(_) {
  false
}

///|
impl @valuation.Instrument for CompositeTestInstrument with fn perform_calculations(
  self,
) {
  self.base.set_results(@valuation.InstrumentResults::new(value=self.price))
}

///|
impl @valuation.Instrument for CompositeTestInstrument with fn deep_update(self) {
  self.price_node.touch()
  @valuation.Instrument::update(self)
}

///|
fn nested_composites() -> (
  CompositeTestInstrument,
  CompositeInstrument,
  CompositeInstrument,
) raise {
  let leaf = {
    base: @valuation.InstrumentBase::new(),
    price_node: @observe.Node::new(),
    price: 10.0,
  }
  leaf.base.node().register_with(leaf.price_node)
  let inner = CompositeInstrument::new()
  inner.add(leaf, multiplier=2.0)
  let outer = CompositeInstrument::new()
  outer.add(inner, multiplier=3.0)
  (leaf, inner, outer)
}

///|
test "CompositeInstrument update leaves component caches intact" {
  let (leaf, inner, outer) = nested_composites()
  let leaf_node = @observe.Observable::node(leaf)
  let inner_node = @observe.Observable::node(inner)
  let outer_node = @observe.Observable::node(outer)
  assert_eq(@valuation.Instrument::npv(outer), 60.0)
  let leaf_before = leaf_node.changed_at()
  let inner_before = inner_node.changed_at()
  let outer_before = outer_node.changed_at()
  leaf.price = 20.0

  @valuation.Instrument::update(outer)

  assert_eq(leaf_node.changed_at(), leaf_before)
  assert_eq(inner_node.changed_at(), inner_before)
  assert_true(outer_node.changed_at() > outer_before)
  assert_true(@valuation.Instrument::is_calculated(leaf))
  assert_true(@valuation.Instrument::is_calculated(inner))
  assert_false(@valuation.Instrument::is_calculated(outer))
  assert_eq(@valuation.Instrument::npv(outer), 60.0)
}

///|
test "CompositeInstrument deep update reaches nested pricing data" {
  let (leaf, inner, outer) = nested_composites()
  let price_observer = @observe.Node::new()
  price_observer.register_with(leaf.price_node)
  let leaf_node = @observe.Observable::node(leaf)
  let inner_node = @observe.Observable::node(inner)
  let outer_node = @observe.Observable::node(outer)
  let inner_observer = @observe.Node::new()
  inner_observer.register_with(inner_node)
  let outer_observer = @observe.Node::new()
  outer_observer.register_with(outer_node)
  assert_eq(@valuation.Instrument::npv(outer), 60.0)
  let price_before = price_observer.verify()
  let inner_before = inner_observer.verify()
  let outer_before = outer_observer.verify()
  leaf.price = 20.0

  let instrument : &@valuation.Instrument = outer
  @valuation.Instrument::deep_update(instrument)

  let leaf_after = leaf_node.changed_at()
  let inner_after = inner_node.changed_at()
  let outer_after = outer_node.changed_at()
  assert_true(price_observer.verify() > price_before)
  assert_true(inner_observer.verify() > inner_before)
  assert_true(outer_observer.verify() > outer_before)
  assert_true(leaf_after < inner_after)
  assert_true(inner_after < outer_after)
  assert_eq(@valuation.Instrument::npv(outer), 120.0)
}

///|
test "Instrument deep update uses the default update for a stock" {
  let stock = Stock::new(@quotes.make_quote_handle(10.0))
  let instrument : &@valuation.Instrument = stock
  assert_eq(@valuation.Instrument::npv(instrument), 10.0)
  let node = @observe.Observable::node(instrument)
  let before = node.changed_at()

  @valuation.Instrument::deep_update(instrument)

  assert_false(@valuation.Instrument::is_calculated(instrument))
  assert_true(node.changed_at() > before)
}
