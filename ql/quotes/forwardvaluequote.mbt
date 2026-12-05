// Ported from QuantLib v1.44 ql/quotes/forwardvaluequote.hpp.
// Ported from QuantLib v1.44 ql/quotes/forwardvaluequote.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006 François du Vignaud

///|
/// A quote for an index fixing on a specified date.
struct ForwardValueQuote {
  node : @observe.Node
  index : &@curvebase.Index
  fixing_date : @time.Date
}

///|
pub fn ForwardValueQuote::new(
  index : &@curvebase.Index,
  fixing_date : @time.Date,
) -> ForwardValueQuote raise @base.QlError {
  let node = @observe.Node::new()
  node.register_with(@observe.Observable::node(index))
  { node, index, fixing_date, }
}

///|
pub fn ForwardValueQuote::value(
  self : ForwardValueQuote,
) -> Double raise @base.QlError {
  ignore(self.node.verify())
  @curvebase.Index::fixing(self.index, self.fixing_date)
}

///|
pub fn ForwardValueQuote::is_valid(_self : ForwardValueQuote) -> Bool {
  true
}

///|
pub fn ForwardValueQuote::update(self : ForwardValueQuote) -> Unit {
  self.node.touch()
}

///|
pub impl @observe.Observable for ForwardValueQuote with fn node(self) {
  self.node
}

///|
pub impl Quote for ForwardValueQuote with fn is_valid(self) {
  self.is_valid()
}

///|
pub impl Quote for ForwardValueQuote with fn value(self) {
  self.value()
}
