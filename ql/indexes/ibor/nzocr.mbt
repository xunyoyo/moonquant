// Ported from QuantLib v1.44 ql/indexes/ibor/nzocr.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 QuantLib contributors

///|
/// Nzocr interest-rate index.
pub struct Nzocr {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Nzocr index.
pub fn Nzocr::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Nzocr raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "Nzocr",
      0,
      @currencies.nzd_currency(),
      @time.Calendar::new(
        implementation=Some(
          @calendars.NewZealand::new(
            market=@calendars.NewZealandMarket::Wellington,
          ),
        ),
      ),
      @daycounters.Actual365Fixed::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Nzocr::as_overnight_index(self : Nzocr) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Nzocr::business_day_convention(
  self : Nzocr,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Nzocr::end_of_month(self : Nzocr) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Nzocr::forwarding_term_structure(
  self : Nzocr,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
pub fn Nzocr::clone(
  self : Nzocr,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Nzocr with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Nzocr with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Nzocr with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Nzocr with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Nzocr with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Nzocr with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Nzocr with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Nzocr with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
