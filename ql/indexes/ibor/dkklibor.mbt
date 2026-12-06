// Ported from QuantLib v1.44 ql/indexes/ibor/dkklibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// DKKLibor interest-rate index.
pub struct DKKLibor {
  priv index : Libor
}

///|
/// Constructs the DKKLibor index.
pub fn DKKLibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> DKKLibor raise @base.QlError {
  let libor = Libor::new(
    "DKKLibor",
    tenor,
    2,
    @currencies.dkk_currency(),
    @time.Calendar::new(implementation=Some(@calendars.Denmark::new())),
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
  { index: libor, }
}

///|
pub fn DKKLibor::as_ibor_index(self : DKKLibor) -> @indexes.IborIndex {
  self.index.as_ibor_index()
}

///|
pub fn DKKLibor::business_day_convention(
  self : DKKLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn DKKLibor::end_of_month(self : DKKLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn DKKLibor::forwarding_term_structure(
  self : DKKLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn DKKLibor::clone(
  self : DKKLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding).as_ibor_index()
}

///|
pub impl @observe.Observable for DKKLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for DKKLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for DKKLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for DKKLibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for DKKLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for DKKLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for DKKLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for DKKLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
