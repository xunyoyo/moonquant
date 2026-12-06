// Ported from QuantLib v1.44 ql/indexes/ibor/robor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 QuantLib contributors

///|
/// Robor interest-rate index.
pub struct Robor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Robor index.
pub fn Robor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Robor raise @base.QlError {
  {
    index: @indexes.IborIndex::new(
      "ROBOR",
      tenor,
      if tenor == @time.Period::new(1, @time.Days) {
        0
      } else {
        2
      },
      @currencies.ron_currency(),
      @time.Calendar::new(implementation=Some(@calendars.Romania::new())),
      @time.ModifiedFollowing,
      false,
      @daycounters.Actual360::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Robor::as_ibor_index(self : Robor) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Robor::business_day_convention(
  self : Robor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Robor::end_of_month(self : Robor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Robor::forwarding_term_structure(
  self : Robor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Robor::clone(
  self : Robor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Robor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Robor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Robor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Robor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Robor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Robor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Robor with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Robor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
