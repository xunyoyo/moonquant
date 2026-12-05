// Ported from QuantLib v1.44 ql/quotes/multicompositequote.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Eugene Toder

///|
/// A quote calculated from an ordered collection of observable input quotes.
struct MultiCompositeQuote {
  cache : QuoteValueCache
  elements : Array[@observe.Handle[&Quote]]
  combine : (@linear_algebra.QlArray) -> Double raise
}

///|
pub fn MultiCompositeQuote::new(
  elements : ArrayView[@observe.Handle[&Quote]],
  combine : (@linear_algebra.QlArray) -> Double raise,
) -> MultiCompositeQuote raise @base.QlError {
  let cache = QuoteValueCache::new()
  for element in elements {
    cache.node.register_with(@observe.Observable::node(element))
  }
  { cache, elements: elements.to_array(), combine, }
}

///|
pub fn MultiCompositeQuote::input_value(
  self : MultiCompositeQuote,
  index : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < self.elements.length(),
    "quote input index out of range",
  )
  Quote::value(self.elements[index].get())
}

///|
pub fn MultiCompositeQuote::is_valid(self : MultiCompositeQuote) -> Bool {
  self.elements.all(linked_quote_is_valid)
}

///|
pub fn MultiCompositeQuote::value(self : MultiCompositeQuote) -> Double raise {
  self.cache.get(fn() raise {
    @base.ql_ensure(self.is_valid(), "invalid MultiCompositeQuote")
    let args = @linear_algebra.QlArray::new(self.elements.length())
    for index, element in self.elements {
      args[index] = Quote::value(element.get())
    }
    (self.combine)(args)
  })
}

///|
pub fn MultiCompositeQuote::update(self : MultiCompositeQuote) -> Unit {
  self.cache.update()
}

///|
pub impl @observe.Observable for MultiCompositeQuote with fn node(self) {
  self.cache.node
}

///|
pub impl Quote for MultiCompositeQuote with fn is_valid(self) {
  self.is_valid()
}

///|
pub impl Quote for MultiCompositeQuote with fn value(self) {
  self.value() catch {
    error => quote_callback_error(error)
  }
}
