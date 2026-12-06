// Ported from QuantLib v1.44 ql/indexes/ibor/swestr.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 QuantLib contributors

///|
/// Swestr interest-rate index.
pub struct Swestr {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Swestr index.
pub fn Swestr::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Swestr raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "SWESTR",
      0,
      @currencies.sek_currency(),
      @time.Calendar::new(implementation=Some(@calendars.Sweden::new())),
      @daycounters.Actual360::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Swestr::as_overnight_index(self : Swestr) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Swestr::business_day_convention(
  self : Swestr,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Swestr::end_of_month(self : Swestr) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Swestr::forwarding_term_structure(
  self : Swestr,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
pub fn Swestr::clone(
  self : Swestr,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Swestr with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Swestr with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Swestr with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Swestr with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Swestr with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Swestr with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Swestr with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Swestr with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
