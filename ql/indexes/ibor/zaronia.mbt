// Ported from QuantLib v1.44 ql/indexes/ibor/zaronia.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/zaronia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2024 Francois Botha

///|
/// South African Rand Overnight Index Average.
pub struct Zaronia {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs the Zaronia index.
pub fn Zaronia::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Zaronia raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "ZARONIA",
      0,
      @currencies.zar_currency(),
      @time.Calendar::new(implementation=Some(@calendars.SouthAfrica::new())),
      @daycounters.Actual365Fixed::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Zaronia::as_overnight_index(self : Zaronia) -> @indexes.OvernightIndex {
  self.index
}

///|
pub fn Zaronia::business_day_convention(
  self : Zaronia,
) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Zaronia::end_of_month(self : Zaronia) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Zaronia::forwarding_term_structure(
  self : Zaronia,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
pub fn Zaronia::clone(
  self : Zaronia,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Zaronia with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Zaronia with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Zaronia with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Zaronia with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Zaronia with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Zaronia with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Zaronia with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Zaronia with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
