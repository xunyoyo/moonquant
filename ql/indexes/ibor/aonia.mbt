// Ported from QuantLib v1.44 ql/indexes/ibor/aonia.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Fabrice Lecuyer

///|
/// Australia Overnight Index Average.
pub struct Aonia {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Aonia index.
pub fn Aonia::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Aonia raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "Aonia",
      0,
      @currencies.aud_currency(),
      @time.Calendar::new(implementation=Some(@calendars.Australia::new())),
      @daycounters.Actual365Fixed::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
/// Returns the underlying index.
pub fn Aonia::as_overnight_index(self : Aonia) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Aonia::business_day_convention(
  self : Aonia,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Aonia::end_of_month(self : Aonia) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Aonia::forwarding_term_structure(
  self : Aonia,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Aonia::clone(
  self : Aonia,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Aonia with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Aonia with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Aonia with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Aonia with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Aonia with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Aonia with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Aonia with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Aonia with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
