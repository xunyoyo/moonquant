// Ported from QuantLib v1.44 `ql/quote.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
pub(open) trait Quote: @observe.Observable {
  fn value(Self) -> Double raise @base.QlError
}
