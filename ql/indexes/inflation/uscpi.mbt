// Ported from QuantLib v1.44 ql/indexes/inflation/uscpi.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon
// Copyright (C) 2021 Ralf Konrad Eckel

///|
/// CPI inflation index.
pub struct USCPI {
  priv index : @term_inflation.ZeroInflationIndex
}

///|
/// Constructs the USCPI inflation index.
pub fn USCPI::new(
  term_structure? : @observe.Handle[&@term_inflation.ZeroInflationTermStructure],
) -> USCPI raise @base.QlError {
  {
    index: @term_inflation.ZeroInflationIndex::new(
      "CPI",
      @indexes.USRegion,
      false,
      @time.Monthly,
      @time.Period::new(1, @time.Months),
      @currencies.usd_currency(),
      term_structure?,
    ),
  }
}

///|
pub fn USCPI::as_zero_inflation_index(
  self : USCPI,
) -> @term_inflation.ZeroInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for USCPI with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for USCPI with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for USCPI with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for USCPI with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for USCPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @term_inflation.InflationIndex for USCPI with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for USCPI with fn fixing(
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
pub impl @term_inflation.InflationIndex for USCPI with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}

///|
/// YY_CPI inflation index.
pub struct YYUSCPI {
  priv index : @term_inflation.YoYInflationIndex
}

///|
/// Constructs the YYUSCPI inflation index.
pub fn YYUSCPI::new(
  term_structure? : @observe.Handle[&@term_inflation.YoYInflationTermStructure],
) -> YYUSCPI raise @base.QlError {
  {
    index: @term_inflation.YoYInflationIndex::new(
      "YY_CPI",
      @indexes.USRegion,
      false,
      @time.Monthly,
      @time.Period::new(1, @time.Months),
      @currencies.usd_currency(),
      term_structure?,
    ),
  }
}

///|
pub fn YYUSCPI::as_yoy_inflation_index(
  self : YYUSCPI,
) -> @term_inflation.YoYInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for YYUSCPI with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for YYUSCPI with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for YYUSCPI with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for YYUSCPI with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for YYUSCPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @term_inflation.InflationIndex for YYUSCPI with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for YYUSCPI with fn fixing(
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
pub impl @term_inflation.InflationIndex for YYUSCPI with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}
