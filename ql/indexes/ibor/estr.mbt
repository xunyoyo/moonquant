// Ported from QuantLib v1.44 ql/indexes/ibor/estr.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/estr.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Magnus Mencke

///|
/// Euro Short-Term Rate.
pub struct Estr {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Estr index.
pub fn Estr::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Estr raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "ESTR",
      0,
      @currencies.eur_currency(),
      @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
      @daycounters.Actual360::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
/// Returns the underlying index.
pub fn Estr::as_overnight_index(self : Estr) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Estr::business_day_convention(
  self : Estr,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Estr::end_of_month(self : Estr) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Estr::forwarding_term_structure(
  self : Estr,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Estr::clone(
  self : Estr,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Estr with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Estr with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Estr with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Estr with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Estr with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Estr with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Estr with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Estr with fn forecast_fixing(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
