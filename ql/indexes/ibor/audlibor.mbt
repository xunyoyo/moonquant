// Ported from QuantLib v1.44 ql/indexes/ibor/audlibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// AUDLibor interest-rate index.
pub struct AUDLibor {
  priv index : Libor
}

///|
/// Constructs the AUDLibor index.
pub fn AUDLibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> AUDLibor raise @base.QlError {
  let libor = Libor::new(
    "AUDLibor",
    tenor,
    2,
    @currencies.aud_currency(),
    @time.Calendar::new(implementation=Some(@calendars.Australia::new())),
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
  { index: libor, }
}

///|
pub fn AUDLibor::as_ibor_index(self : AUDLibor) -> @indexes.IborIndex {
  self.index.as_ibor_index()
}

///|
pub fn AUDLibor::business_day_convention(
  self : AUDLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn AUDLibor::end_of_month(self : AUDLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn AUDLibor::forwarding_term_structure(
  self : AUDLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn AUDLibor::clone(
  self : AUDLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding).as_ibor_index()
}

///|
pub impl @observe.Observable for AUDLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for AUDLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for AUDLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for AUDLibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for AUDLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for AUDLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for AUDLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for AUDLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
