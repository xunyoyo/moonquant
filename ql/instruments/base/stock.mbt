// Ported from QuantLib v1.44 ql/instruments/stock.hpp.
// Ported from QuantLib v1.44 ql/instruments/stock.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Simple instrument whose value is the current quote.
pub struct Stock {
  instrument_base : @valuation.InstrumentBase
  quote : @observe.Handle[&@quotes.Quote]
}

///|
pub fn Stock::new(
  quote : @observe.Handle[&@quotes.Quote],
) -> Stock raise @base.QlError {
  let instrument_base = @valuation.InstrumentBase::new()
  instrument_base.node().register_with(@observe.Observable::node(quote))
  { instrument_base, quote, }
}

///|
pub impl @observe.Observable for Stock with fn node(self) {
  self.instrument_base.node()
}

///|
pub impl @valuation.Instrument for Stock with fn base(self) {
  self.instrument_base
}

///|
pub impl @valuation.Instrument for Stock with fn is_expired(_) {
  false
}

///|
pub impl @valuation.Instrument for Stock with fn perform_calculations(self) raise {
  @base.ql_require(!self.quote.empty(), "null quote set")
  self.instrument_base.set_results(
    @valuation.InstrumentResults::new(value=self.quote.get().value()),
  )
}
