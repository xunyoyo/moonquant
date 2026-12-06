// Ported from QuantLib v1.44 ql/indexes/ibor/sofr.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/sofr.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Roy Zywina

///|
/// Secured Overnight Financing Rate.
pub struct Sofr {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Sofr index.
pub fn Sofr::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Sofr raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "SOFR",
      0,
      @currencies.usd_currency(),
      @time.Calendar::new(
        implementation=Some(@calendars.UnitedStates::new(market=SOFR)),
      ),
      @daycounters.Actual360::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
/// Returns the underlying index.
pub fn Sofr::as_overnight_index(self : Sofr) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Sofr::business_day_convention(
  self : Sofr,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Sofr::end_of_month(self : Sofr) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Sofr::forwarding_term_structure(
  self : Sofr,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Sofr::clone(
  self : Sofr,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Sofr with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Sofr with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Sofr with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Sofr with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Sofr with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Sofr with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Sofr with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Sofr with fn forecast_fixing(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
