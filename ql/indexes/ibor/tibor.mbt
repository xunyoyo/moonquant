// Ported from QuantLib v1.44 ql/indexes/ibor/tibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 QuantLib contributors

///|
/// Tibor interest-rate index.
pub struct Tibor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Tibor index.
pub fn Tibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Tibor raise @base.QlError {
  {
    index: @indexes.IborIndex::new(
      "Tibor",
      tenor,
      2,
      @currencies.jpy_currency(),
      @time.Calendar::new(implementation=Some(@calendars.Japan::new())),
      @time.ModifiedFollowing,
      false,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Tibor::as_ibor_index(self : Tibor) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Tibor::business_day_convention(
  self : Tibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Tibor::end_of_month(self : Tibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Tibor::forwarding_term_structure(
  self : Tibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Tibor::clone(
  self : Tibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Tibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Tibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Tibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Tibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Tibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Tibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Tibor with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Tibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
