// Ported from QuantLib v1.44 ql/experimental/inflation/genericindexes.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon
// Copyright (C) 2021 Ralf Konrad Eckel

///|
/// Generic geographical or economic region.
pub struct GenericRegion(Unit)

///|
pub fn GenericRegion::new() -> GenericRegion {
  GenericRegion(())
}

///|
pub fn GenericRegion::as_region(_self : GenericRegion) -> @indexes.Region {
  @indexes.CustomRegion("Generic", "GENERIC")
}

///|
/// Generic zero-coupon CPI index.
pub struct GenericCPI {
  priv index : @inflation_term.ZeroInflationIndex
}

///|
/// Constructs a generic CPI index.
pub fn GenericCPI::new(
  frequency : @time.Frequency,
  revised : Bool,
  lag : @time.Period,
  currency : @currency.Currency,
  term_structure? : @observe.Handle[&@inflation_term.ZeroInflationTermStructure],
) -> GenericCPI raise @base.QlError {
  {
    index: @inflation_term.ZeroInflationIndex::new(
      "CPI",
      GenericRegion::new().as_region(),
      revised,
      frequency,
      lag,
      currency,
      term_structure?,
    ),
  }
}

///|
pub fn GenericCPI::as_zero_inflation_index(
  self : GenericCPI,
) -> @inflation_term.ZeroInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for GenericCPI with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for GenericCPI with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for GenericCPI with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for GenericCPI with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for GenericCPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @curvebase.Index for GenericCPI with fn past_fixing(self, date) raise @base.QlError {
  @curvebase.Index::past_fixing(self.index, date)
}

///|
pub impl @curvebase.Index for GenericCPI with fn add_fixing(
  self,
  date,
  value,
  force_overwrite~ = false,
) raise @base.QlError {
  @curvebase.Index::add_fixing(self.index, date, value, force_overwrite~)
}

///|
pub impl @inflation_term.InflationIndex for GenericCPI with fn base(self) {
  @inflation_term.InflationIndex::base(self.index)
}

///|
pub impl @inflation_term.InflationIndex for GenericCPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @inflation_term.InflationIndex::fixing(
    self.index,
    date,
    forecast_todays_fixing~,
  )
}

///|
pub impl @inflation_term.InflationIndex for GenericCPI with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @inflation_term.InflationIndex::past_fixing(self.index, date)
}

///|
/// Quoted year-on-year generic CPI index.
pub struct YYGenericCPI {
  priv index : @inflation_term.YoYInflationIndex
}

///|
/// Constructs a generic year-on-year CPI index.
pub fn YYGenericCPI::new(
  frequency : @time.Frequency,
  revised : Bool,
  lag : @time.Period,
  currency : @currency.Currency,
  term_structure? : @observe.Handle[&@inflation_term.YoYInflationTermStructure],
) -> YYGenericCPI raise @base.QlError {
  {
    index: @inflation_term.YoYInflationIndex::new(
      "YY_CPI",
      GenericRegion::new().as_region(),
      revised,
      frequency,
      lag,
      currency,
      term_structure?,
    ),
  }
}

///|
pub fn YYGenericCPI::as_yoy_inflation_index(
  self : YYGenericCPI,
) -> @inflation_term.YoYInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for YYGenericCPI with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for YYGenericCPI with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for YYGenericCPI with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for YYGenericCPI with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for YYGenericCPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @curvebase.Index for YYGenericCPI with fn past_fixing(self, date) raise @base.QlError {
  @curvebase.Index::past_fixing(self.index, date)
}

///|
pub impl @curvebase.Index for YYGenericCPI with fn add_fixing(
  self,
  date,
  value,
  force_overwrite~ = false,
) raise @base.QlError {
  @curvebase.Index::add_fixing(self.index, date, value, force_overwrite~)
}

///|
pub impl @inflation_term.InflationIndex for YYGenericCPI with fn base(self) {
  @inflation_term.InflationIndex::base(self.index)
}

///|
pub impl @inflation_term.InflationIndex for YYGenericCPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @inflation_term.InflationIndex::fixing(
    self.index,
    date,
    forecast_todays_fixing~,
  )
}

///|
pub impl @inflation_term.InflationIndex for YYGenericCPI with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @inflation_term.InflationIndex::past_fixing(self.index, date)
}
