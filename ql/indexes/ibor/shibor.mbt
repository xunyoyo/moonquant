// Ported from QuantLib v1.44 ql/indexes/ibor/shibor.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/shibor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Cheng Li

///|
/// Shanghai Interbank Offered Rate.
pub struct Shibor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Shibor index.
pub fn Shibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Shibor raise @base.QlError {
  let settlement_days = if tenor.equal_checked(@time.Period::new(1, @time.Days)) {
    0
  } else {
    1
  }
  let convention = ibor_tenor_convention(tenor)
  {
    index: @indexes.IborIndex::new(
      "Shibor",
      tenor,
      settlement_days,
      @currencies.cny_currency(),
      @time.Calendar::new(implementation=Some(@calendars.China::new(market=IB))),
      convention,
      false,
      @daycounters.Actual360::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
/// Returns the underlying index.
pub fn Shibor::as_ibor_index(self : Shibor) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Shibor::business_day_convention(
  self : Shibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Shibor::end_of_month(self : Shibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Shibor::forwarding_term_structure(
  self : Shibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones Shibor with a different forwarding curve.
pub fn Shibor::clone(
  self : Shibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> Shibor raise @base.QlError {
  Shibor::new(@indexes.InterestRateIndex::tenor(self), forwarding~)
}

///|
pub impl @observe.Observable for Shibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Shibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Shibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Shibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Shibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Shibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Shibor with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Shibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
