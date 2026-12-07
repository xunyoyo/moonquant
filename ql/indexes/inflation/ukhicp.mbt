// Ported from QuantLib v1.44 ql/indexes/inflation/ukhicp.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2022 Skandinaviska Enskilda Banken AB (publ)

///|
/// HICP inflation index.
pub struct UKHICP {
  priv index : @term_inflation.ZeroInflationIndex
}

///|
/// Constructs the UKHICP inflation index.
pub fn UKHICP::new(
  term_structure? : @observe.Handle[&@term_inflation.ZeroInflationTermStructure],
) -> UKHICP raise @base.QlError {
  {
    index: @term_inflation.ZeroInflationIndex::new(
      "HICP",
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
pub fn UKHICP::as_zero_inflation_index(
  self : UKHICP,
) -> @term_inflation.ZeroInflationIndex {
  self.index
}

///|
pub impl @observe.Observable for UKHICP with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for UKHICP with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for UKHICP with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for UKHICP with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for UKHICP with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @term_inflation.InflationIndex for UKHICP with fn base(self) {
  @term_inflation.InflationIndex::base(self.index)
}

///|
pub impl @term_inflation.InflationIndex for UKHICP with fn fixing(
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
pub impl @term_inflation.InflationIndex for UKHICP with fn past_fixing(
  self,
  date,
) raise @base.QlError {
  @term_inflation.InflationIndex::past_fixing(self.index, date)
}
