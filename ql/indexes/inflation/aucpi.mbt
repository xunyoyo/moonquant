// Ported from QuantLib v1.44 ql/indexes/inflation/aucpi.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon
// Copyright (C) 2021 Ralf Konrad Eckel

///|
/// CPI inflation index.
pub struct AUCPI {
  priv index : @term_inflation.ZeroInflationIndex
}

///|
/// Constructs the Australian inflation index.
pub fn AUCPI::new(
  frequency : @time.Frequency,
  revised : Bool,
  term_structure? : @observe.Handle[&@term_inflation.ZeroInflationTermStructure],
) -> AUCPI raise @base.QlError {
  {
    index: @term_inflation.ZeroInflationIndex::new(
      "CPI",
      @indexes.AustraliaRegion,
      revised,
      frequency,
      @time.Period::new(2, @time.Months),
      @currencies.aud_currency(),
      term_structure?,
    ),
  }
}

///|
pub fn AUCPI::as_zero_inflation_index(
  self : AUCPI,
) -> @term_inflation.ZeroInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for AUCPI with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for AUCPI with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for AUCPI with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for AUCPI with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for AUCPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @term_inflation.InflationIndex for AUCPI with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for AUCPI with fn fixing(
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
pub impl @term_inflation.InflationIndex for AUCPI with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}

///|
/// YY_CPI inflation index.
pub struct YYAUCPI {
  priv index : @term_inflation.YoYInflationIndex
}

///|
/// Constructs the Australian inflation index.
pub fn YYAUCPI::new(
  frequency : @time.Frequency,
  revised : Bool,
  term_structure? : @observe.Handle[&@term_inflation.YoYInflationTermStructure],
) -> YYAUCPI raise @base.QlError {
  {
    index: @term_inflation.YoYInflationIndex::new(
      "YY_CPI",
      @indexes.AustraliaRegion,
      revised,
      frequency,
      @time.Period::new(2, @time.Months),
      @currencies.aud_currency(),
      term_structure?,
    ),
  }
}

///|
pub fn YYAUCPI::as_yoy_inflation_index(
  self : YYAUCPI,
) -> @term_inflation.YoYInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for YYAUCPI with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for YYAUCPI with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for YYAUCPI with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for YYAUCPI with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for YYAUCPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @term_inflation.InflationIndex for YYAUCPI with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for YYAUCPI with fn fixing(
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
pub impl @term_inflation.InflationIndex for YYAUCPI with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}
