// Ported from QuantLib v1.44 ql/indexes/ibor/wibor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Matthias Lungwitz

///|
/// Warsaw Interbank Offered Rate.
pub struct Wibor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Wibor index for the supplied tenor.
pub fn Wibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Wibor raise @base.QlError {
  let fixing_days = if tenor == @time.Period::new(1, @time.Days) {
    0
  } else {
    2
  }
  {
    index: @indexes.IborIndex::new(
      "WIBOR",
      tenor,
      fixing_days,
      @currencies.pln_currency(),
      @time.Calendar::new(
        implementation=Some(
          @calendars.Poland::new(market=@calendars.Settlement),
        ),
      ),
      @time.ModifiedFollowing,
      false,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
pub fn Wibor::as_ibor_index(self : Wibor) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Wibor::business_day_convention(
  self : Wibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Wibor::end_of_month(self : Wibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Wibor::forwarding_term_structure(
  self : Wibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Wibor::clone(
  self : Wibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Wibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Wibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Wibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Wibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Wibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Wibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Wibor with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Wibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
