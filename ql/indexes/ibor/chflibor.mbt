// Ported from QuantLib v1.44 ql/indexes/ibor/chflibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// CHFLibor interest-rate index.
pub struct CHFLibor {
  priv index : Libor
}

///|
/// Constructs the CHFLibor index.
pub fn CHFLibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> CHFLibor raise @base.QlError {
  let libor = Libor::new(
    "CHFLibor",
    tenor,
    2,
    @currencies.chf_currency(),
    @time.Calendar::new(implementation=Some(@calendars.Switzerland::new())),
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
  { index: libor, }
}

///|
pub fn CHFLibor::as_ibor_index(self : CHFLibor) -> @indexes.IborIndex {
  self.index.as_ibor_index()
}

///|
pub fn CHFLibor::business_day_convention(
  self : CHFLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn CHFLibor::end_of_month(self : CHFLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn CHFLibor::forwarding_term_structure(
  self : CHFLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn CHFLibor::clone(
  self : CHFLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding).as_ibor_index()
}

///|
pub impl @observe.Observable for CHFLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for CHFLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for CHFLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for CHFLibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for CHFLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for CHFLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for CHFLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for CHFLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

// Ported from QuantLib v1.44 ql/indexes/ibor/chflibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// DailyTenorCHFLibor interest-rate index.
pub struct DailyTenorCHFLibor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the DailyTenorCHFLibor index.
pub fn DailyTenorCHFLibor::new(
  settlement_days : Int32,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> DailyTenorCHFLibor raise @base.QlError {
  let daily = DailyTenorLibor::new(
    "CHFLibor",
    settlement_days,
    @currencies.chf_currency(),
    @time.Calendar::new(implementation=Some(@calendars.Switzerland::new())),
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
  { index: daily.as_ibor_index(), }
}

///|
pub fn DailyTenorCHFLibor::as_ibor_index(
  self : DailyTenorCHFLibor,
) -> @indexes.IborIndex {
  self.index
}

///|
pub fn DailyTenorCHFLibor::business_day_convention(
  self : DailyTenorCHFLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn DailyTenorCHFLibor::end_of_month(self : DailyTenorCHFLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn DailyTenorCHFLibor::forwarding_term_structure(
  self : DailyTenorCHFLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn DailyTenorCHFLibor::clone(
  self : DailyTenorCHFLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for DailyTenorCHFLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorCHFLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorCHFLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorCHFLibor with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for DailyTenorCHFLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorCHFLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorCHFLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorCHFLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
