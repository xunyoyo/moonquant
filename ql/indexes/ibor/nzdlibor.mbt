// Ported from QuantLib v1.44 ql/indexes/ibor/nzdlibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000 RiskMap srl

///|
/// NZDLibor interest-rate index.
pub struct NZDLibor {
  priv index : Libor
}

///|
/// Constructs the NZDLibor index.
pub fn NZDLibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> NZDLibor raise @base.QlError {
  let libor = Libor::new(
    "NZDLibor",
    tenor,
    2,
    @currencies.nzd_currency(),
    @time.Calendar::new(
      implementation=Some(
        @calendars.NewZealand::new(
          market=@calendars.NewZealandMarket::Wellington,
        ),
      ),
    ),
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
  { index: libor, }
}

///|
pub fn NZDLibor::as_ibor_index(self : NZDLibor) -> @indexes.IborIndex {
  self.index.as_ibor_index()
}

///|
pub fn NZDLibor::business_day_convention(
  self : NZDLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn NZDLibor::end_of_month(self : NZDLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn NZDLibor::forwarding_term_structure(
  self : NZDLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn NZDLibor::clone(
  self : NZDLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding).as_ibor_index()
}

///|
pub impl @observe.Observable for NZDLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for NZDLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for NZDLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for NZDLibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for NZDLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for NZDLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for NZDLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for NZDLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
