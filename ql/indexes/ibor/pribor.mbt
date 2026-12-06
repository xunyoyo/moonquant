// Ported from QuantLib v1.44 ql/indexes/ibor/pribor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 QuantLib contributors

///|
/// Pribor interest-rate index.
pub struct Pribor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Pribor index.
pub fn Pribor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Pribor raise @base.QlError {
  {
    index: @indexes.IborIndex::new(
      "PRIBOR",
      tenor,
      if tenor == @time.Period::new(1, @time.Days) {
        0
      } else {
        2
      },
      @currencies.czk_currency(),
      @time.Calendar::new(
        implementation=Some(
          @calendars.CzechRepublic::new(
            market=@calendars.CzechRepublicMarket::PSE,
          ),
        ),
      ),
      @time.ModifiedFollowing,
      false,
      @daycounters.Actual360::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Pribor::as_ibor_index(self : Pribor) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Pribor::business_day_convention(
  self : Pribor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Pribor::end_of_month(self : Pribor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Pribor::forwarding_term_structure(
  self : Pribor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Pribor::clone(
  self : Pribor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Pribor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Pribor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Pribor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Pribor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Pribor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Pribor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Pribor with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Pribor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
