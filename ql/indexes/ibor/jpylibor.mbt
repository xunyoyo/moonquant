// Ported from QuantLib v1.44 ql/indexes/ibor/jpylibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// JPYLibor interest-rate index.
pub struct JPYLibor {
  priv index : Libor
}

///|
/// Constructs the JPYLibor index.
pub fn JPYLibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> JPYLibor raise @base.QlError {
  let libor = Libor::new(
    "JPYLibor",
    tenor,
    2,
    @currencies.jpy_currency(),
    @time.Calendar::new(implementation=Some(@calendars.Japan::new())),
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
  { index: libor, }
}

///|
pub fn JPYLibor::as_ibor_index(self : JPYLibor) -> @indexes.IborIndex {
  self.index.as_ibor_index()
}

///|
pub fn JPYLibor::business_day_convention(
  self : JPYLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn JPYLibor::end_of_month(self : JPYLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn JPYLibor::forwarding_term_structure(
  self : JPYLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn JPYLibor::clone(
  self : JPYLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding).as_ibor_index()
}

///|
pub impl @observe.Observable for JPYLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for JPYLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for JPYLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for JPYLibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for JPYLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for JPYLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for JPYLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for JPYLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

// Ported from QuantLib v1.44 ql/indexes/ibor/jpylibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// DailyTenorJPYLibor interest-rate index.
pub struct DailyTenorJPYLibor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the DailyTenorJPYLibor index.
pub fn DailyTenorJPYLibor::new(
  settlement_days : Int32,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> DailyTenorJPYLibor raise @base.QlError {
  let daily = DailyTenorLibor::new(
    "JPYLibor",
    settlement_days,
    @currencies.jpy_currency(),
    @time.Calendar::new(implementation=Some(@calendars.Japan::new())),
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
  { index: daily.as_ibor_index(), }
}

///|
pub fn DailyTenorJPYLibor::as_ibor_index(
  self : DailyTenorJPYLibor,
) -> @indexes.IborIndex {
  self.index
}

///|
pub fn DailyTenorJPYLibor::business_day_convention(
  self : DailyTenorJPYLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn DailyTenorJPYLibor::end_of_month(self : DailyTenorJPYLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn DailyTenorJPYLibor::forwarding_term_structure(
  self : DailyTenorJPYLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn DailyTenorJPYLibor::clone(
  self : DailyTenorJPYLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for DailyTenorJPYLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorJPYLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorJPYLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorJPYLibor with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for DailyTenorJPYLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorJPYLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorJPYLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorJPYLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
