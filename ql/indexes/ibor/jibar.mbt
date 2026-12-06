// Ported from QuantLib v1.44 ql/indexes/ibor/jibar.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 QuantLib contributors

///|
/// Jibar interest-rate index.
pub struct Jibar {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Jibar index.
pub fn Jibar::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Jibar raise @base.QlError {
  {
    index: @indexes.IborIndex::new(
      "Jibar",
      tenor,
      0,
      @currencies.zar_currency(),
      @time.Calendar::new(implementation=Some(@calendars.SouthAfrica::new())),
      @time.ModifiedFollowing,
      false,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Jibar::as_ibor_index(self : Jibar) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Jibar::business_day_convention(
  self : Jibar,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Jibar::end_of_month(self : Jibar) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Jibar::forwarding_term_structure(
  self : Jibar,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Jibar::clone(
  self : Jibar,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Jibar with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Jibar with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Jibar with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Jibar with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Jibar with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Jibar with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Jibar with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Jibar with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
