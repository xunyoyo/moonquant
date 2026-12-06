// Ported from QuantLib v1.44 ql/indexes/ibor/seklibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// SEKLibor interest-rate index.
pub struct SEKLibor {
  priv index : Libor
}

///|
/// Constructs the SEKLibor index.
pub fn SEKLibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> SEKLibor raise @base.QlError {
  let libor = Libor::new(
    "SEKLibor",
    tenor,
    2,
    @currencies.sek_currency(),
    @time.Calendar::new(implementation=Some(@calendars.Sweden::new())),
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
  { index: libor, }
}

///|
pub fn SEKLibor::as_ibor_index(self : SEKLibor) -> @indexes.IborIndex {
  self.index.as_ibor_index()
}

///|
pub fn SEKLibor::business_day_convention(
  self : SEKLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn SEKLibor::end_of_month(self : SEKLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn SEKLibor::forwarding_term_structure(
  self : SEKLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn SEKLibor::clone(
  self : SEKLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding).as_ibor_index()
}

///|
pub impl @observe.Observable for SEKLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for SEKLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for SEKLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for SEKLibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for SEKLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for SEKLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for SEKLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for SEKLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
