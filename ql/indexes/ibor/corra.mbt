// Ported from QuantLib v1.44 ql/indexes/ibor/corra.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/corra.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Aditya Narayan Das

///|
/// Canadian Overnight Repo Rate Average.
pub struct Corra {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Corra index.
pub fn Corra::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Corra raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "CORRA",
      0,
      @currencies.cad_currency(),
      @time.Calendar::new(implementation=Some(@calendars.Canada::new())),
      @daycounters.Actual365Fixed::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
/// Returns the underlying index.
pub fn Corra::as_overnight_index(self : Corra) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Corra::business_day_convention(
  self : Corra,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Corra::end_of_month(self : Corra) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Corra::forwarding_term_structure(
  self : Corra,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Corra::clone(
  self : Corra,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Corra with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Corra with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Corra with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Corra with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Corra with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Corra with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Corra with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Corra with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
