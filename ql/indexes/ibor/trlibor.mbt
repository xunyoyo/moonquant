// Ported from QuantLib v1.44 ql/indexes/ibor/trlibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Sercan Atalik

///|
/// TRY LIBOR rate.
pub struct TRLibor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the TRLibor index for the supplied tenor.
pub fn TRLibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> TRLibor raise @base.QlError {
  {
    index: @indexes.IborIndex::new(
      "TRLibor",
      tenor,
      0,
      @currencies.try_currency(),
      @time.Calendar::new(implementation=Some(@calendars.Turkey::new())),
      @time.ModifiedFollowing,
      false,
      @daycounters.Actual360::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn TRLibor::as_ibor_index(self : TRLibor) -> @indexes.IborIndex {
  self.index
}

///|
pub fn TRLibor::business_day_convention(
  self : TRLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn TRLibor::end_of_month(self : TRLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn TRLibor::forwarding_term_structure(
  self : TRLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn TRLibor::clone(
  self : TRLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for TRLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for TRLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for TRLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for TRLibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for TRLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for TRLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for TRLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for TRLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
