// Ported from QuantLib v1.44 ql/indexes/ibor/zibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 StatPro Italia srl

///|
/// Zurich Interbank Offered Rate.
pub struct Zibor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Zibor index for the supplied tenor.
pub fn Zibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Zibor raise @base.QlError {
  {
    index: @indexes.IborIndex::new(
      "Zibor",
      tenor,
      2,
      @currencies.chf_currency(),
      @time.Calendar::new(implementation=Some(@calendars.Switzerland::new())),
      @time.ModifiedFollowing,
      false,
      @daycounters.Actual360::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Zibor::as_ibor_index(self : Zibor) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Zibor::business_day_convention(
  self : Zibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Zibor::end_of_month(self : Zibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Zibor::forwarding_term_structure(
  self : Zibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Zibor::clone(
  self : Zibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Zibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Zibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Zibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Zibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Zibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Zibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Zibor with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Zibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
