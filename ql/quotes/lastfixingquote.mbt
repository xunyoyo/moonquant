// Ported from QuantLib v1.44 ql/quotes/lastfixingquote.hpp.
// Ported from QuantLib v1.44 ql/quotes/lastfixingquote.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2014 Ferdinando Ametrano

///|
/// A quote for an index's latest fixing, capped at the evaluation date.
struct LastFixingQuote {
  node : @observe.Node
  index_ : &@curvebase.Index
}

///|
pub fn LastFixingQuote::new(
  index : &@curvebase.Index,
) -> LastFixingQuote raise @base.QlError {
  let node = @observe.Node::new()
  node.register_with(@observe.Observable::node(index))
  { node, index_: index, }
}

///|
/// Returns the shared index without exposing the stored binding (K0033).
pub fn LastFixingQuote::index(self : LastFixingQuote) -> &@curvebase.Index {
  self.index_
}

///|
pub fn LastFixingQuote::reference_date(
  self : LastFixingQuote,
) -> @time.Date raise @base.QlError {
  let last_date = @fixings.TimeSeries::last_date(
    @curvebase.Index::time_series(self.index_),
  )
  let evaluation_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  if last_date < evaluation_date {
    last_date
  } else {
    evaluation_date
  }
}

///|
pub fn LastFixingQuote::is_valid(self : LastFixingQuote) -> Bool {
  !@fixings.TimeSeries::empty(@curvebase.Index::time_series(self.index_))
}

///|
pub fn LastFixingQuote::value(
  self : LastFixingQuote,
) -> Double raise @base.QlError {
  ignore(self.node.verify())
  if !self.is_valid() {
    @base.ql_ensure(
      false,
      @curvebase.Index::name(self.index_) + " has no fixing",
    )
  }
  @curvebase.Index::fixing(self.index_, self.reference_date())
}

///|
pub fn LastFixingQuote::update(self : LastFixingQuote) -> Unit {
  self.node.touch()
}

///|
pub impl @observe.Observable for LastFixingQuote with fn node(self) {
  self.node
}

///|
pub impl Quote for LastFixingQuote with fn is_valid(self) {
  self.is_valid()
}

///|
pub impl Quote for LastFixingQuote with fn value(self) {
  self.value()
}
