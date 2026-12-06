// Ported from QuantLib v1.44 ql/indexes/ibor/nibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 QuantLib contributors

///|
/// Nibor interest-rate index.
pub struct Nibor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Nibor index.
pub fn Nibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Nibor raise @base.QlError {
  {
    index: @indexes.IborIndex::new(
      "NOK-NIBOR",
      tenor,
      2,
      @currencies.nok_currency(),
      @time.Calendar::new(implementation=Some(@calendars.Norway::new())),
      @time.ModifiedFollowing,
      false,
      @daycounters.Actual360::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Nibor::as_ibor_index(self : Nibor) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Nibor::business_day_convention(
  self : Nibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Nibor::end_of_month(self : Nibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Nibor::forwarding_term_structure(
  self : Nibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Nibor::clone(
  self : Nibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Nibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Nibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Nibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Nibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Nibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Nibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Nibor with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Nibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
