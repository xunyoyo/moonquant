// Ported from QuantLib v1.44 ql/indexes/ibor/usdlibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// USDLibor interest-rate index.
pub struct USDLibor {
  priv index : Libor
}

///|
/// Constructs the USDLibor index.
pub fn USDLibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> USDLibor raise @base.QlError {
  let libor = Libor::new(
    "USDLibor",
    tenor,
    2,
    @currencies.usd_currency(),
    @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(
          market=@calendars.UnitedStatesMarket::LiborImpact,
        ),
      ),
    ),
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
  { index: libor, }
}

///|
pub fn USDLibor::as_ibor_index(self : USDLibor) -> @indexes.IborIndex {
  self.index.as_ibor_index()
}

///|
pub fn USDLibor::business_day_convention(
  self : USDLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn USDLibor::end_of_month(self : USDLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn USDLibor::forwarding_term_structure(
  self : USDLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn USDLibor::clone(
  self : USDLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> Libor raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for USDLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for USDLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for USDLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for USDLibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for USDLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for USDLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for USDLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  self.index.maturity_date(date)
}

///|
pub impl @indexes.InterestRateIndex for USDLibor with fn value_date(self, date) raise @base.QlError {
  self.index.value_date(date)
}

///|
pub impl @indexes.InterestRateIndex for USDLibor with fn fixing_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::fixing_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for USDLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

// Ported from QuantLib v1.44 ql/indexes/ibor/usdlibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// DailyTenorUSDLibor interest-rate index.
pub struct DailyTenorUSDLibor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the DailyTenorUSDLibor index.
pub fn DailyTenorUSDLibor::new(
  settlement_days : Int32,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> DailyTenorUSDLibor raise @base.QlError {
  let daily = DailyTenorLibor::new(
    "USDLibor",
    settlement_days,
    @currencies.usd_currency(),
    @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(
          market=@calendars.UnitedStatesMarket::LiborImpact,
        ),
      ),
    ),
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
  { index: daily.as_ibor_index(), }
}

///|
pub fn DailyTenorUSDLibor::as_ibor_index(
  self : DailyTenorUSDLibor,
) -> @indexes.IborIndex {
  self.index
}

///|
pub fn DailyTenorUSDLibor::business_day_convention(
  self : DailyTenorUSDLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn DailyTenorUSDLibor::end_of_month(self : DailyTenorUSDLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn DailyTenorUSDLibor::forwarding_term_structure(
  self : DailyTenorUSDLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn DailyTenorUSDLibor::clone(
  self : DailyTenorUSDLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for DailyTenorUSDLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorUSDLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorUSDLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorUSDLibor with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for DailyTenorUSDLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorUSDLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorUSDLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorUSDLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

// Ported from QuantLib v1.44 ql/indexes/ibor/usdlibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// USDLiborON interest-rate index.
pub struct USDLiborON {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the USDLiborON index.
pub fn USDLiborON::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> USDLiborON raise @base.QlError {
  let daily = DailyTenorUSDLibor::new(0, forwarding?)
  { index: daily.as_ibor_index(), }
}

///|
pub fn USDLiborON::as_ibor_index(self : USDLiborON) -> @indexes.IborIndex {
  self.index
}

///|
pub fn USDLiborON::business_day_convention(
  self : USDLiborON,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn USDLiborON::end_of_month(self : USDLiborON) -> Bool {
  self.index.end_of_month()
}

///|
pub fn USDLiborON::forwarding_term_structure(
  self : USDLiborON,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn USDLiborON::clone(
  self : USDLiborON,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for USDLiborON with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for USDLiborON with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for USDLiborON with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for USDLiborON with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for USDLiborON with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for USDLiborON with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for USDLiborON with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for USDLiborON with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
