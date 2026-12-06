// Ported from QuantLib v1.44 ql/indexes/ibor/destr.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Skandinaviska Enskilda Banken AB (publ)

///|
/// Denmark Short-Term Rate.
pub struct Destr {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Destr index.
pub fn Destr::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Destr raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "DESTR",
      0,
      @currencies.dkk_currency(),
      @time.Calendar::new(implementation=Some(@calendars.Denmark::new())),
      @daycounters.Actual360::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
/// Returns the underlying index.
pub fn Destr::as_overnight_index(self : Destr) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Destr::business_day_convention(
  self : Destr,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Destr::end_of_month(self : Destr) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Destr::forwarding_term_structure(
  self : Destr,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Destr::clone(
  self : Destr,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Destr with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Destr with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Destr with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Destr with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Destr with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Destr with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Destr with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Destr with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
