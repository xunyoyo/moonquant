// Ported from QuantLib v1.44 `ql/quote.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// An observable market quote.
pub(open) trait Quote: @observe.Observable {
  fn value(Self) -> Double raise @base.QlError
  fn is_valid(Self) -> Bool
}

///|
/// `std::variant<Real, Handle<Quote>>` maps to this enum, as approved by D0056.
pub(all) enum QuoteHandleInput {
  Value(Double)
  ExistingHandle(@observe.Handle[&Quote])
}
