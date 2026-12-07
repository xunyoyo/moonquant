// Ported from QuantLib v1.44 ql/indexes/inflation/frhicp.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon
// Copyright (C) 2021 Ralf Konrad Eckel

///|
/// HICP inflation index.
pub struct FRHICP {
  priv index : @term_inflation.ZeroInflationIndex
}

///|
/// Constructs the FRHICP inflation index.
pub fn FRHICP::new(
  term_structure? : @observe.Handle[&@term_inflation.ZeroInflationTermStructure],
) -> FRHICP raise @base.QlError {
  {
    index: @term_inflation.ZeroInflationIndex::new(
      "HICP",
      @indexes.FranceRegion,
      false,
      @time.Monthly,
      @time.Period::new(1, @time.Months),
      @currencies.eur_currency(),
      term_structure?,
    ),
  }
}

///|
pub fn FRHICP::as_zero_inflation_index(
  self : FRHICP,
) -> @term_inflation.ZeroInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for FRHICP with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for FRHICP with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for FRHICP with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for FRHICP with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for FRHICP with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @term_inflation.InflationIndex for FRHICP with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for FRHICP with fn fixing(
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
pub impl @term_inflation.InflationIndex for FRHICP with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}

///|
/// YY_HICP inflation index.
pub struct YYFRHICP {
  priv index : @term_inflation.YoYInflationIndex
}

///|
/// Constructs the YYFRHICP inflation index.
pub fn YYFRHICP::new(
  term_structure? : @observe.Handle[&@term_inflation.YoYInflationTermStructure],
) -> YYFRHICP raise @base.QlError {
  {
    index: @term_inflation.YoYInflationIndex::new(
      "YY_HICP",
      @indexes.FranceRegion,
      false,
      @time.Monthly,
      @time.Period::new(1, @time.Months),
      @currencies.eur_currency(),
      term_structure?,
    ),
  }
}

///|
pub fn YYFRHICP::as_yoy_inflation_index(
  self : YYFRHICP,
) -> @term_inflation.YoYInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for YYFRHICP with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for YYFRHICP with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for YYFRHICP with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for YYFRHICP with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for YYFRHICP with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @term_inflation.InflationIndex for YYFRHICP with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for YYFRHICP with fn fixing(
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
pub impl @term_inflation.InflationIndex for YYFRHICP with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}
