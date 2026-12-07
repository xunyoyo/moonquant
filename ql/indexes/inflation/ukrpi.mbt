// Ported from QuantLib v1.44 ql/indexes/inflation/ukrpi.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2009 Chris Kenyon
// Copyright (C) 2021 Ralf Konrad Eckel

///|
/// RPI inflation index.
pub struct UKRPI {
  priv index : @term_inflation.ZeroInflationIndex
}

///|
/// Constructs the UKRPI inflation index.
pub fn UKRPI::new(
  term_structure? : @observe.Handle[&@term_inflation.ZeroInflationTermStructure],
) -> UKRPI raise @base.QlError {
  {
    index: @term_inflation.ZeroInflationIndex::new(
      "RPI",
      @indexes.UKRegion,
      false,
      @time.Monthly,
      @time.Period::new(1, @time.Months),
      @currencies.gbp_currency(),
      term_structure?,
    ),
  }
}

///|
pub fn UKRPI::as_zero_inflation_index(
  self : UKRPI,
) -> @term_inflation.ZeroInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for UKRPI with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for UKRPI with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for UKRPI with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for UKRPI with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for UKRPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @term_inflation.InflationIndex for UKRPI with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for UKRPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @term_inflation.InflationIndex::fixing(
    self.index,
    date,
    forecast_todays_fixing~,
  )
}

///|
pub impl @term_inflation.InflationIndex for UKRPI with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}

///|
/// YY_RPI inflation index.
pub struct YYUKRPI {
  priv index : @term_inflation.YoYInflationIndex
}

///|
/// Constructs the YYUKRPI inflation index.
pub fn YYUKRPI::new(
  term_structure? : @observe.Handle[&@term_inflation.YoYInflationTermStructure],
) -> YYUKRPI raise @base.QlError {
  {
    index: @term_inflation.YoYInflationIndex::new(
      "YY_RPI",
      @indexes.UKRegion,
      false,
      @time.Monthly,
      @time.Period::new(1, @time.Months),
      @currencies.gbp_currency(),
      term_structure?,
    ),
  }
}

///|
pub fn YYUKRPI::as_yoy_inflation_index(
  self : YYUKRPI,
) -> @term_inflation.YoYInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for YYUKRPI with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for YYUKRPI with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for YYUKRPI with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for YYUKRPI with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for YYUKRPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @term_inflation.InflationIndex for YYUKRPI with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for YYUKRPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @term_inflation.InflationIndex::fixing(
    self.index,
    date,
    forecast_todays_fixing~,
  )
}

///|
pub impl @term_inflation.InflationIndex for YYUKRPI with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}
