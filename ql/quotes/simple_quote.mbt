// Ported from QuantLib v1.44 `ql/quotes/simplequote.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
struct SimpleQuote {
  node : @observe.Node
  mut value : Double?
}

///|
pub fn SimpleQuote::new(value : Double?) -> SimpleQuote {
  { node: @observe.Node::new(), value, }
}

///|
pub impl @observe.Observable for SimpleQuote with fn node(self) {
  self.node
}

///|
pub impl Quote for SimpleQuote with fn value(self) {
  ignore(self.node.verify())
  match self.value {
    Some(value) if !@base.is_null(value) => value
    None => @base.ql_fail("invalid SimpleQuote")
    Some(_) => @base.ql_fail("invalid SimpleQuote")
  }
}

///|
pub impl Quote for SimpleQuote with fn is_valid(self) {
  match self.value {
    Some(value) => !@base.is_null(value)
    None => false
  }
}

///|
/// QuantLib returns the change and defaults to Null<Real>(). D0058 approves
/// retaining the Unit return and explicit positional value because existing
/// callers outside this package cannot be updated in this task.
pub fn SimpleQuote::set_value(self : SimpleQuote, value : Double) -> Unit {
  let old_value = match self.value {
    Some(value) => value
    None => @base.null()
  }
  let diff = value - old_value
  if diff != 0.0 {
    self.value = if @base.is_null(value) { None } else { Some(value) }
    self.node.touch()
  }
}

///|
pub fn SimpleQuote::reset(self : SimpleQuote) -> Unit {
  self.set_value(@base.null())
}

///|
pub fn quote_handle(quote : &Quote) -> @observe.Handle[&Quote] {
  let handle = @observe.Handle::new(fn(link : &Quote) {
    @observe.Observable::node(link)
  })
  ignore(handle.link_to(Some(quote)) catch { _ => () })
  handle
}

///|
pub fn make_quote_handle(value : Double) -> @observe.Handle[&Quote] {
  quote_handle(SimpleQuote::new(Some(value)))
}

///|
pub fn handle_from_variant(value : QuoteHandleInput) -> @observe.Handle[&Quote] {
  match value {
    Value(x) => make_quote_handle(x)
    ExistingHandle(handle) => handle
  }
}
