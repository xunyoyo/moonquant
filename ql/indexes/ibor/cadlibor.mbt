// Ported from QuantLib v1.44 ql/indexes/ibor/cadlibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// CADLibor interest-rate index.
pub struct CADLibor {
  priv index : Libor
}

///|
/// Constructs the CADLibor index.
pub fn CADLibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> CADLibor raise @base.QlError {
  let libor = Libor::new(
    "CADLibor",
    tenor,
    0,
    @currencies.cad_currency(),
    @time.Calendar::new(implementation=Some(@calendars.Canada::new())),
    @daycounters.Actual365Fixed::new().to_day_counter(),
    forwarding?,
  )
  { index: libor, }
}

///|
pub fn CADLibor::as_ibor_index(self : CADLibor) -> @indexes.IborIndex {
  self.index.as_ibor_index()
}

///|
pub fn CADLibor::business_day_convention(
  self : CADLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn CADLibor::end_of_month(self : CADLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn CADLibor::forwarding_term_structure(
  self : CADLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn CADLibor::clone(
  self : CADLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding).as_ibor_index()
}

///|
pub impl @observe.Observable for CADLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for CADLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for CADLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for CADLibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for CADLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for CADLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for CADLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for CADLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
pub struct CADLiborON {
  priv index : @indexes.IborIndex
}

///|
pub fn CADLiborON::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> CADLiborON raise @base.QlError {
  let daily = DailyTenorLibor::new(
    "CADLibor",
    0,
    @currencies.cad_currency(),
    @time.Calendar::new(implementation=Some(@calendars.Canada::new())),
    @daycounters.Actual365Fixed::new().to_day_counter(),
    forwarding?,
  )
  { index: daily.as_ibor_index(), }
}

///|
pub fn CADLiborON::as_ibor_index(self : CADLiborON) -> @indexes.IborIndex {
  self.index
}

///|
pub fn CADLiborON::clone(
  self : CADLiborON,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for CADLiborON with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for CADLiborON with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for CADLiborON with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for CADLiborON with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for CADLiborON with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for CADLiborON with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for CADLiborON with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for CADLiborON with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
