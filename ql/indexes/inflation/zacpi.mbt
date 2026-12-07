// Ported from QuantLib v1.44 ql/indexes/inflation/zacpi.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2009 Chris Kenyon
// Copyright (C) 2021 Ralf Konrad Eckel

///|
/// CPI inflation index.
pub struct ZACPI {
  priv index : @term_inflation.ZeroInflationIndex
}

///|
/// Constructs the ZACPI inflation index.
pub fn ZACPI::new(
  term_structure? : @observe.Handle[&@term_inflation.ZeroInflationTermStructure],
) -> ZACPI raise @base.QlError {
  {
    index: @term_inflation.ZeroInflationIndex::new(
      "CPI",
      @indexes.ZARegion,
      false,
      @time.Monthly,
      @time.Period::new(1, @time.Months),
      @currencies.zar_currency(),
      term_structure?,
    ),
  }
}

///|
pub fn ZACPI::as_zero_inflation_index(
  self : ZACPI,
) -> @term_inflation.ZeroInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for ZACPI with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for ZACPI with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for ZACPI with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for ZACPI with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for ZACPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @term_inflation.InflationIndex for ZACPI with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for ZACPI with fn fixing(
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
pub impl @term_inflation.InflationIndex for ZACPI with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}

///|
/// YY_CPI inflation index.
pub struct YYZACPI {
  priv index : @term_inflation.YoYInflationIndex
}

///|
/// Constructs the YYZACPI inflation index.
pub fn YYZACPI::new(
  term_structure? : @observe.Handle[&@term_inflation.YoYInflationTermStructure],
) -> YYZACPI raise @base.QlError {
  {
    index: @term_inflation.YoYInflationIndex::new(
      "YY_CPI",
      @indexes.ZARegion,
      false,
      @time.Monthly,
      @time.Period::new(1, @time.Months),
      @currencies.zar_currency(),
      term_structure?,
    ),
  }
}

///|
pub fn YYZACPI::as_yoy_inflation_index(
  self : YYZACPI,
) -> @term_inflation.YoYInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for YYZACPI with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for YYZACPI with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for YYZACPI with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for YYZACPI with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for YYZACPI with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @term_inflation.InflationIndex for YYZACPI with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for YYZACPI with fn fixing(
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
pub impl @term_inflation.InflationIndex for YYZACPI with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}
