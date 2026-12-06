// Ported from QuantLib v1.44 ql/indexes/ibor/kofr.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 QuantLib contributors

///|
/// Kofr interest-rate index.
pub struct Kofr {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Kofr index.
pub fn Kofr::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Kofr raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "KOFR",
      0,
      @currencies.krw_currency(),
      @time.Calendar::new(
        implementation=Some(
          @calendars.SouthKorea::new(
            market=@calendars.SouthKoreaMarket::Settlement,
          ),
        ),
      ),
      @daycounters.Actual365Fixed::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Kofr::as_overnight_index(self : Kofr) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Kofr::business_day_convention(
  self : Kofr,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Kofr::end_of_month(self : Kofr) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Kofr::forwarding_term_structure(
  self : Kofr,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
pub fn Kofr::clone(
  self : Kofr,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Kofr with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Kofr with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Kofr with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Kofr with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Kofr with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Kofr with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Kofr with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Kofr with fn forecast_fixing(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
