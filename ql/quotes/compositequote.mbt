// Ported from QuantLib v1.44 ql/quotes/compositequote.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
priv struct QuoteValueCache {
  node : @observe.Node
  mut revision : UInt64
  mut value : Double
}

///|
fn QuoteValueCache::new() -> QuoteValueCache {
  { node: @observe.Node::new(), revision: 0UL, value: @base.null(), }
}

///|
fn QuoteValueCache::get(
  self : QuoteValueCache,
  calculate : () -> Double raise,
) -> Double raise {
  let revision = self.node.verify()
  if self.revision != revision {
    self.value = @base.null()
    self.revision = revision
  }
  if @base.is_null(self.value) {
    let value = calculate()
    // A callback can change a dependency or explicitly update this quote.
    // Keep the result only if the revisions still match the input revision.
    if self.node.verify() == revision && self.revision == revision {
      self.value = value
    }
    value
  } else {
    self.value
  }
}

///|
fn QuoteValueCache::update(self : QuoteValueCache) -> Unit {
  self.value = @base.null()
  self.node.touch()
}

///|
fn linked_quote_is_valid(handle : @observe.Handle[&Quote]) -> Bool {
  Quote::is_valid(handle.get()) catch {
    _ => false
  }
}

///|
/// Adapts arbitrary callback errors to the typed Quote trait boundary.
fn quote_callback_error(error : Error) -> Double raise @base.QlError {
  match error {
    @base.QlError::_ as ql_error => raise ql_error
    _ => @base.ql_fail(error.to_string())
  }
}

///|
/// A quote calculated from two observable input quotes.
struct CompositeQuote {
  cache : QuoteValueCache
  element1 : @observe.Handle[&Quote]
  element2 : @observe.Handle[&Quote]
  combine : (Double, Double) -> Double raise
}

///|
pub fn CompositeQuote::new(
  element1 : @observe.Handle[&Quote],
  element2 : @observe.Handle[&Quote],
  combine : (Double, Double) -> Double raise,
) -> CompositeQuote raise @base.QlError {
  let cache = QuoteValueCache::new()
  cache.node.register_with(@observe.Observable::node(element1))
  cache.node.register_with(@observe.Observable::node(element2))
  { cache, element1, element2, combine, }
}

///|
pub fn make_composite_quote(
  element1 : @observe.Handle[&Quote],
  element2 : @observe.Handle[&Quote],
  combine : (Double, Double) -> Double raise,
) -> CompositeQuote raise @base.QlError {
  CompositeQuote::new(element1, element2, combine)
}

///|
pub fn CompositeQuote::value1(
  self : CompositeQuote,
) -> Double raise @base.QlError {
  Quote::value(self.element1.get())
}

///|
pub fn CompositeQuote::value2(
  self : CompositeQuote,
) -> Double raise @base.QlError {
  Quote::value(self.element2.get())
}

///|
pub fn CompositeQuote::is_valid(self : CompositeQuote) -> Bool {
  !self.element1.empty() &&
  !self.element2.empty() &&
  linked_quote_is_valid(self.element1) &&
  linked_quote_is_valid(self.element2)
}

///|
pub fn CompositeQuote::value(self : CompositeQuote) -> Double raise {
  self.cache.get(fn() raise {
    @base.ql_ensure(self.is_valid(), "invalid CompositeQuote")
    (self.combine)(self.value1(), self.value2())
  })
}

///|
pub fn CompositeQuote::update(self : CompositeQuote) -> Unit {
  self.cache.update()
}

///|
pub impl @observe.Observable for CompositeQuote with fn node(self) {
  self.cache.node
}

///|
pub impl Quote for CompositeQuote with fn is_valid(self) {
  self.is_valid()
}

///|
pub impl Quote for CompositeQuote with fn value(self) {
  self.value() catch {
    error => quote_callback_error(error)
  }
}
