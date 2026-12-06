// Ported from QuantLib v1.44 ql/indexes/ibor/cdi.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/cdi.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 Sotirios Papathanasopoulos

///|
/// Brazilian CDI overnight index.
pub struct Cdi {
  priv index : @indexes.OvernightIndex
}

///|
/// Constructs a CDI index.
pub fn Cdi::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Cdi raise @base.QlError {
  {
    index: @indexes.OvernightIndex::new(
      "CDI",
      0,
      @currencies.brl_currency(),
      @time.Calendar::new(
        implementation=Some(@calendars.Brazil::new(market=Settlement)),
      ),
      @daycounters.Business252::new().to_day_counter(),
      forwarding?,
    ),
  }
}

///|
/// Forecasts CDI using the annualized compound rate implied by the discount factors.
pub fn Cdi::forecast_fixing(
  self : Cdi,
  fixing_date : @time.Date,
) -> Double raise @base.QlError {
  let start_date = @indexes.InterestRateIndex::value_date(self, fixing_date)
  let end_date = @indexes.InterestRateIndex::maturity_date(self, start_date)
  let day_counter = @indexes.InterestRateIndex::day_counter(self)
  let year_fraction = day_counter.year_fraction(start_date, end_date)
  @base.ql_require(
    year_fraction > 0.0,
    "year fraction (" + year_fraction.to_string() + ") must be positive",
  )
  let forwarding = self.forwarding_term_structure()
  @base.ql_require(
    !forwarding.empty(),
    "null term structure set to this instance of " +
    @curvebase.Index::name(self),
  )
  let curve = forwarding.get()
  let discount_start = @yield.YieldTermStructure::discount(curve, start_date)
  let discount_end = @yield.YieldTermStructure::discount(curve, end_date)
  @math.pow(discount_start / discount_end, 1.0 / year_fraction) - 1.0
}

///|
pub fn Cdi::business_day_convention(self : Cdi) -> @time.BusinessDayConvention {
  self.index.as_ibor_index().business_day_convention()
}

///|
pub fn Cdi::end_of_month(self : Cdi) -> Bool {
  self.index.as_ibor_index().end_of_month()
}

///|
pub fn Cdi::forwarding_term_structure(
  self : Cdi,
) -> @indexes.ForwardingTermStructure {
  self.index.as_ibor_index().forwarding_term_structure()
}

///|
/// Uses the inherited overnight clone with a different forwarding curve.
pub fn Cdi::clone(
  self : Cdi,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.OvernightIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Cdi with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Cdi with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Cdi with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Cdi with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Cdi with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @indexes.InterestRateIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Cdi with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Cdi with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Cdi with fn forecast_fixing(self, date) raise @base.QlError {
  self.forecast_fixing(date)
}
