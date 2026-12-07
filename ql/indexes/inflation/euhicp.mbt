// Ported from QuantLib v1.44 ql/indexes/inflation/euhicp.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2009 Chris Kenyon
// Copyright (C) 2010 StatPro Italia srl
// Copyright (C) 2021 Ralf Konrad Eckel

///|
/// EU HICP index.
pub struct EUHICP {
  priv index : @term_inflation.ZeroInflationIndex
}

///|
/// Constructs the EU HICP index.
pub fn EUHICP::new(
  term_structure? : @observe.Handle[&@term_inflation.ZeroInflationTermStructure],
) -> EUHICP raise @base.QlError {
  {
    index: @term_inflation.ZeroInflationIndex::new(
      "HICP",
      @indexes.EURegion,
      false,
      @time.Monthly,
      @time.Period::new(1, @time.Months),
      @currencies.eur_currency(),
      term_structure?,
    ),
  }
}

///|
/// EU HICPXT index.
pub struct EUHICPXT {
  priv index : @term_inflation.ZeroInflationIndex
}

///|
/// Constructs the EU HICPXT index.
pub fn EUHICPXT::new(
  term_structure? : @observe.Handle[&@term_inflation.ZeroInflationTermStructure],
) -> EUHICPXT raise @base.QlError {
  {
    index: @term_inflation.ZeroInflationIndex::new(
      "HICPXT",
      @indexes.EURegion,
      false,
      @time.Monthly,
      @time.Period::new(1, @time.Months),
      @currencies.eur_currency(),
      term_structure?,
    ),
  }
}

///|
/// Quoted year-on-year EU HICP, not a ratio of EU HICP.
pub struct YYEUHICP {
  priv index : @term_inflation.YoYInflationIndex
}

///|
/// Constructs the quoted year-on-year EU HICP index.
pub fn YYEUHICP::new(
  term_structure? : @observe.Handle[&@term_inflation.YoYInflationTermStructure],
) -> YYEUHICP raise @base.QlError {
  {
    index: @term_inflation.YoYInflationIndex::new(
      "YY_HICP",
      @indexes.EURegion,
      false,
      @time.Monthly,
      @time.Period::new(1, @time.Months),
      @currencies.eur_currency(),
      term_structure?,
    ),
  }
}

///|
/// Quoted year-on-year EU HICPXT.
pub struct YYEUHICPXT {
  priv index : @term_inflation.YoYInflationIndex
}

///|
/// Constructs the quoted year-on-year EU HICPXT index.
pub fn YYEUHICPXT::new(
  term_structure? : @observe.Handle[&@term_inflation.YoYInflationTermStructure],
) -> YYEUHICPXT raise @base.QlError {
  {
    index: @term_inflation.YoYInflationIndex::new(
      "YY_HICPXT",
      @indexes.EURegion,
      false,
      @time.Monthly,
      @time.Period::new(1, @time.Months),
      @currencies.eur_currency(),
      term_structure?,
    ),
  }
}

///|
/// Returns the index implementation for direct use with inflation APIs.
pub fn EUHICP::as_zero_inflation_index(
  self : EUHICP,
) -> @term_inflation.ZeroInflationIndex {
  self.index
}

///|
pub fn EUHICPXT::as_zero_inflation_index(
  self : EUHICPXT,
) -> @term_inflation.ZeroInflationIndex {
  self.index
}

///|
pub fn YYEUHICP::as_yoy_inflation_index(
  self : YYEUHICP,
) -> @term_inflation.YoYInflationIndex {
  self.index
}

///|
pub fn YYEUHICPXT::as_yoy_inflation_index(
  self : YYEUHICPXT,
) -> @term_inflation.YoYInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for EUHICP with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @observe.Observable for EUHICPXT with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @observe.Observable for YYEUHICP with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @observe.Observable for YYEUHICPXT with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for EUHICP with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for EUHICPXT with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for YYEUHICP with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for YYEUHICPXT with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for EUHICP with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for EUHICPXT with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for YYEUHICP with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for YYEUHICPXT with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for EUHICP with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for EUHICPXT with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for YYEUHICP with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for YYEUHICPXT with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for EUHICP with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @curvebase.Index for EUHICPXT with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @curvebase.Index for YYEUHICP with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @curvebase.Index for YYEUHICPXT with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @term_inflation.InflationIndex for EUHICP with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for EUHICPXT with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for YYEUHICP with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for YYEUHICPXT with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for EUHICP with fn fixing(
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
pub impl @term_inflation.InflationIndex for EUHICPXT with fn fixing(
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
pub impl @term_inflation.InflationIndex for YYEUHICP with fn fixing(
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
pub impl @term_inflation.InflationIndex for YYEUHICPXT with fn fixing(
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
pub impl @term_inflation.InflationIndex for EUHICP with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}

///|
pub impl @term_inflation.InflationIndex for EUHICPXT with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}

///|
pub impl @term_inflation.InflationIndex for YYEUHICP with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}

///|
pub impl @term_inflation.InflationIndex for YYEUHICPXT with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}
