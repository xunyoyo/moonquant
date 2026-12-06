// Ported from QuantLib v1.44 ql/indexes/ibor/sonia.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/sonia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Ferdinando Ametrano

///|
/// Sterling Overnight Index Average.
pub struct Sonia {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Sonia index.
pub fn Sonia::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Sonia raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "Sonia",
      0,
      @currencies.gbp_currency(),
      @time.Calendar::new(
        implementation=Some(@calendars.UnitedKingdom::new(market=Exchange)),
      ),
      @daycounters.Actual365Fixed::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
/// Returns the underlying index.
pub fn Sonia::as_overnight_index(self : Sonia) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Sonia::business_day_convention(
  self : Sonia,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Sonia::end_of_month(self : Sonia) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Sonia::forwarding_term_structure(
  self : Sonia,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Sonia::clone(
  self : Sonia,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Sonia with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Sonia with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Sonia with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Sonia with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Sonia with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Sonia with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Sonia with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Sonia with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
