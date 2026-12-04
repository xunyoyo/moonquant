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
    Some(value) => value
    None => @base.ql_fail("invalid SimpleQuote")
  }
}

///|
pub fn SimpleQuote::set_value(self : SimpleQuote, value : Double) -> Unit {
  if self.value != Some(value) {
    self.value = Some(value)
    self.node.touch()
  }
}

///|
pub fn SimpleQuote::reset(self : SimpleQuote) -> Unit {
  if self.value is Some(_) {
    self.value = None
    self.node.touch()
  }
}

///|
pub fn quote_handle(
  quote : &Quote,
) -> @observe.Handle[&Quote] raise @base.QlError {
  let handle = @observe.Handle::new(fn(link : &Quote) {
    @observe.Observable::node(link)
  })
  handle.link_to(Some(quote))
  handle
}
