// Ported from QuantLib v1.44 ql/indexes/ibor/eonia.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/eonia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Ferdinando Ametrano

///|
/// Euro Overnight Index Average.
pub struct Eonia {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Eonia index.
pub fn Eonia::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Eonia raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "Eonia",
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
pub fn Eonia::as_overnight_index(self : Eonia) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Eonia::business_day_convention(
  self : Eonia,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Eonia::end_of_month(self : Eonia) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Eonia::forwarding_term_structure(
  self : Eonia,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Eonia::clone(
  self : Eonia,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Eonia with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Eonia with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Eonia with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Eonia with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Eonia with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Eonia with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Eonia with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Eonia with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
