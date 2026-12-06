// Ported from QuantLib v1.44 ql/indexes/ibor/saron.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 QuantLib contributors

///|
/// Saron interest-rate index.
pub struct Saron {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Saron index.
pub fn Saron::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Saron raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "SARON",
      0,
      @currencies.chf_currency(),
      @time.Calendar::new(implementation=Some(@calendars.Switzerland::new())),
      @daycounters.Actual360::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Saron::as_overnight_index(self : Saron) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Saron::business_day_convention(
  self : Saron,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Saron::end_of_month(self : Saron) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Saron::forwarding_term_structure(
  self : Saron,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
pub fn Saron::clone(
  self : Saron,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Saron with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Saron with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Saron with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Saron with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Saron with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Saron with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Saron with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Saron with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
