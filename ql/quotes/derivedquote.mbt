// Ported from QuantLib v1.44 ql/quotes/derivedquote.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 François du Vignaud
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// A quote calculated by transforming another observable quote.
struct DerivedQuote {
  cache : QuoteValueCache
  element : @observe.Handle[&Quote]
  transform : (Double) -> Double raise
}

///|
pub fn DerivedQuote::new(
  element : @observe.Handle[&Quote],
  transform : (Double) -> Double raise,
) -> DerivedQuote raise @base.QlError {
  let cache = QuoteValueCache::new()
  cache.node.register_with(@observe.Observable::node(element))
  { cache, element, transform, }
}

///|
pub fn make_derived_quote(
  element : @observe.Handle[&Quote],
  transform : (Double) -> Double raise,
) -> DerivedQuote raise @base.QlError {
  DerivedQuote::new(element, transform)
}

///|
pub fn DerivedQuote::is_valid(self : DerivedQuote) -> Bool {
  linked_quote_is_valid(self.element)
}

///|
pub fn DerivedQuote::value(self : DerivedQuote) -> Double raise {
  self.cache.get(fn() raise {
    @base.ql_ensure(self.is_valid(), "invalid DerivedQuote")
    (self.transform)(Quote::value(self.element.get()))
  })
}

///|
pub fn DerivedQuote::update(self : DerivedQuote) -> Unit {
  self.cache.update()
}

///|
pub impl @observe.Observable for DerivedQuote with fn node(self) {
  self.cache.node
}

///|
pub impl Quote for DerivedQuote with fn is_valid(self) {
  self.is_valid()
}

///|
pub impl Quote for DerivedQuote with fn value(self) {
  self.value() catch {
    error => quote_callback_error(error)
  }
}
