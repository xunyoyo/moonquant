// Ported from QuantLib v1.44 ql/indexes/ibor/cdor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 StatPro Italia srl

///|
/// Canadian Dollar Offered Rate.
pub struct Cdor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Cdor index.
pub fn Cdor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Cdor raise @base.QlError {
  {
    index: @indexes.IborIndex::new(
      "CDOR",
      tenor,
      0,
      @currencies.cad_currency(),
      @time.Calendar::new(implementation=Some(@calendars.Canada::new())),
      @time.ModifiedFollowing,
      false,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
/// Returns the underlying index.
pub fn Cdor::as_ibor_index(self : Cdor) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Cdor::business_day_convention(
  self : Cdor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Cdor::end_of_month(self : Cdor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Cdor::forwarding_term_structure(
  self : Cdor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Cdor::clone(
  self : Cdor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Cdor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Cdor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Cdor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Cdor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Cdor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Cdor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Cdor with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Cdor with fn forecast_fixing(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
