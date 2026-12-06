// Ported from QuantLib v1.44 ql/indexes/ibor/shir.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 QuantLib contributors

///|
/// Shir interest-rate index.
pub struct Shir {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Shir index.
pub fn Shir::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Shir raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "Shir",
      0,
      @currencies.ils_currency(),
      @time.Calendar::new(
        implementation=Some(
          @calendars.Israel::new(market=@calendars.IsraelMarket::SHIR),
        ),
      ),
      @daycounters.Actual365Fixed::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Shir::as_overnight_index(self : Shir) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Shir::business_day_convention(
  self : Shir,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Shir::end_of_month(self : Shir) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Shir::forwarding_term_structure(
  self : Shir,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
pub fn Shir::clone(
  self : Shir,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Shir with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Shir with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Shir with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Shir with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Shir with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Shir with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Shir with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Shir with fn forecast_fixing(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
