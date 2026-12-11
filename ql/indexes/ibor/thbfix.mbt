// Ported from QuantLib v1.44 ql/indexes/ibor/thbfix.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Matthias Groncki

///|
/// THB THBFIX rate.
pub struct THBFIX {
  priv index : @indexes.IborIndex
}

///|
/// Constructs a THBFIX index for the supplied tenor.
pub fn THBFIX::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> THBFIX raise @base.QlError {
  {
    index: @indexes.IborIndex::new(
      "THBFIX",
      tenor,
      2,
      @currencies.thb_currency(),
      @time.Calendar::new(implementation=Some(@calendars.Thailand::new())),
      @time.ModifiedFollowing,
      true,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn THBFIX::as_ibor_index(self : THBFIX) -> @indexes.IborIndex {
  self.index
}

///|
pub fn THBFIX::business_day_convention(
  self : THBFIX,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn THBFIX::end_of_month(self : THBFIX) -> Bool {
  self.index.end_of_month()
}

///|
pub fn THBFIX::forwarding_term_structure(
  self : THBFIX,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn THBFIX::clone(
  self : THBFIX,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for THBFIX with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for THBFIX with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for THBFIX with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for THBFIX with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for THBFIX with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for THBFIX with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for THBFIX with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for THBFIX with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
