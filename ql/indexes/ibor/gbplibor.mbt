// Ported from QuantLib v1.44 ql/indexes/ibor/gbplibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// GBPLibor interest-rate index.
pub struct GBPLibor {
  priv index : Libor
}

///|
/// Constructs the GBPLibor index.
pub fn GBPLibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> GBPLibor raise @base.QlError {
  let libor = Libor::new(
    "GBPLibor",
    tenor,
    0,
    @currencies.gbp_currency(),
    @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedKingdom::new(market=@calendars.Market::Exchange),
      ),
    ),
    @daycounters.Actual365Fixed::new().to_day_counter(),
    forwarding?,
  )
  { index: libor, }
}

///|
pub fn GBPLibor::as_ibor_index(self : GBPLibor) -> @indexes.IborIndex {
  self.index.as_ibor_index()
}

///|
pub fn GBPLibor::business_day_convention(
  self : GBPLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn GBPLibor::end_of_month(self : GBPLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn GBPLibor::forwarding_term_structure(
  self : GBPLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn GBPLibor::clone(
  self : GBPLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding).as_ibor_index()
}

///|
pub impl @observe.Observable for GBPLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for GBPLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for GBPLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for GBPLibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for GBPLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for GBPLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for GBPLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for GBPLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

// Ported from QuantLib v1.44 ql/indexes/ibor/gbplibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// DailyTenorGBPLibor interest-rate index.
pub struct DailyTenorGBPLibor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the DailyTenorGBPLibor index.
pub fn DailyTenorGBPLibor::new(
  settlement_days : Int32,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> DailyTenorGBPLibor raise @base.QlError {
  let daily = DailyTenorLibor::new(
    "GBPLibor",
    settlement_days,
    @currencies.gbp_currency(),
    @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedKingdom::new(market=@calendars.Market::Exchange),
      ),
    ),
    @daycounters.Actual365Fixed::new().to_day_counter(),
    forwarding?,
  )
  { index: daily.as_ibor_index(), }
}

///|
pub fn DailyTenorGBPLibor::as_ibor_index(
  self : DailyTenorGBPLibor,
) -> @indexes.IborIndex {
  self.index
}

///|
pub fn DailyTenorGBPLibor::business_day_convention(
  self : DailyTenorGBPLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn DailyTenorGBPLibor::end_of_month(self : DailyTenorGBPLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn DailyTenorGBPLibor::forwarding_term_structure(
  self : DailyTenorGBPLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn DailyTenorGBPLibor::clone(
  self : DailyTenorGBPLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for DailyTenorGBPLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorGBPLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorGBPLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorGBPLibor with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for DailyTenorGBPLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorGBPLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorGBPLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorGBPLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

// Ported from QuantLib v1.44 ql/indexes/ibor/gbplibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// GBPLiborON interest-rate index.
pub struct GBPLiborON {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the GBPLiborON index.
pub fn GBPLiborON::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> GBPLiborON raise @base.QlError {
  let daily = DailyTenorGBPLibor::new(0, forwarding?)
  { index: daily.as_ibor_index(), }
}

///|
pub fn GBPLiborON::as_ibor_index(self : GBPLiborON) -> @indexes.IborIndex {
  self.index
}

///|
pub fn GBPLiborON::business_day_convention(
  self : GBPLiborON,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn GBPLiborON::end_of_month(self : GBPLiborON) -> Bool {
  self.index.end_of_month()
}

///|
pub fn GBPLiborON::forwarding_term_structure(
  self : GBPLiborON,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn GBPLiborON::clone(
  self : GBPLiborON,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for GBPLiborON with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for GBPLiborON with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for GBPLiborON with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for GBPLiborON with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for GBPLiborON with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for GBPLiborON with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for GBPLiborON with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for GBPLiborON with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
