// Ported from QuantLib v1.44 ql/indexes/ibor/mosprime.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 QuantLib contributors

///|
/// Mosprime interest-rate index.
pub struct Mosprime {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Mosprime index.
pub fn Mosprime::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Mosprime raise @base.QlError {
  {
    index: @indexes.IborIndex::new(
      "MOSPRIME",
      tenor,
      if tenor == @time.Period::new(1, @time.Days) {
        0
      } else {
        1
      },
      @currencies.rub_currency(),
      @time.Calendar::new(
        implementation=Some(
          @calendars.Russia::new(market=@calendars.RussiaMarket::Settlement),
        ),
      ),
      @time.ModifiedFollowing,
      false,
      @daycounters.ActualActual::new(@daycounters.ActualActualConvention::ISDA).to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Mosprime::as_ibor_index(self : Mosprime) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Mosprime::business_day_convention(
  self : Mosprime,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Mosprime::end_of_month(self : Mosprime) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Mosprime::forwarding_term_structure(
  self : Mosprime,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Mosprime::clone(
  self : Mosprime,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Mosprime with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Mosprime with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Mosprime with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Mosprime with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Mosprime with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Mosprime with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Mosprime with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Mosprime with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
