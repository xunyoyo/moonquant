// Ported from QuantLib v1.44 ql/indexes/ibor/fedfunds.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/fedfunds.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 StatPro Italia srl

///|
/// US Federal Funds overnight rate.
pub struct FedFunds {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the FedFunds index.
pub fn FedFunds::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> FedFunds raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "FedFunds",
      0,
      @currencies.usd_currency(),
      @time.Calendar::new(
        implementation=Some(@calendars.UnitedStates::new(market=FederalReserve)),
      ),
      @daycounters.Actual360::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
/// Returns the underlying index.
pub fn FedFunds::as_overnight_index(self : FedFunds) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn FedFunds::business_day_convention(
  self : FedFunds,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn FedFunds::end_of_month(self : FedFunds) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn FedFunds::forwarding_term_structure(
  self : FedFunds,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn FedFunds::clone(
  self : FedFunds,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for FedFunds with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for FedFunds with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for FedFunds with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for FedFunds with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for FedFunds with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for FedFunds with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for FedFunds with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for FedFunds with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
