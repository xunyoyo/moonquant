// Ported from QuantLib v1.44 ql/indexes/ibor/tonar.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 QuantLib contributors

///|
/// Tonar interest-rate index.
pub struct Tonar {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Tonar index.
pub fn Tonar::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Tonar raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "Tonar",
      0,
      @currencies.jpy_currency(),
      @time.Calendar::new(implementation=Some(@calendars.Japan::new())),
      @daycounters.Actual365Fixed::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Tonar::as_overnight_index(self : Tonar) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Tonar::business_day_convention(
  self : Tonar,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Tonar::end_of_month(self : Tonar) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Tonar::forwarding_term_structure(
  self : Tonar,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
pub fn Tonar::clone(
  self : Tonar,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Tonar with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Tonar with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Tonar with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Tonar with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Tonar with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Tonar with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Tonar with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Tonar with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
