// Ported from QuantLib v1.44 ql/indexes/ibor/bbsw.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Fabrice Lecuyer

///|
/// Australian Bank Bill Swap Rate.
pub struct Bbsw {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bbsw index.
pub fn Bbsw::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bbsw raise @base.QlError {
  let index = @indexes.IborIndex::new(
    "Bbsw",
    tenor,
    0,
    @currencies.aud_currency(),
    @time.Calendar::new(implementation=Some(@calendars.Australia::new())),
    @time.HalfMonthModifiedFollowing,
    true,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    forwarding?,
  )
  @base.ql_require(
    index.ibor_base().interest_rate_index.tenor_.units() != @time.Days,
    "for daily tenors (" +
    @time.short_period(index.ibor_base().interest_rate_index.tenor_).format() +
    ") dedicated DailyTenor constructor must be used",
  )
  { index, }
}

///|
/// Returns the underlying index.
pub fn Bbsw::as_ibor_index(self : Bbsw) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bbsw::business_day_convention(
  self : Bbsw,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bbsw::end_of_month(self : Bbsw) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bbsw::forwarding_term_structure(
  self : Bbsw,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bbsw::clone(
  self : Bbsw,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bbsw with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bbsw with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bbsw with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bbsw with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bbsw with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw with fn forecast_fixing(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Bbsw with a tenor of 1 months.
pub struct Bbsw1M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bbsw1M index.
pub fn Bbsw1M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bbsw1M raise @base.QlError {
  {
    index: Bbsw::new(@time.Period::new(1, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Bbsw1M::as_ibor_index(self : Bbsw1M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bbsw1M::business_day_convention(
  self : Bbsw1M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bbsw1M::end_of_month(self : Bbsw1M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bbsw1M::forwarding_term_structure(
  self : Bbsw1M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bbsw1M::clone(
  self : Bbsw1M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bbsw1M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bbsw1M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bbsw1M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bbsw1M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bbsw1M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw1M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw1M with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw1M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Bbsw with a tenor of 2 months.
pub struct Bbsw2M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bbsw2M index.
pub fn Bbsw2M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bbsw2M raise @base.QlError {
  {
    index: Bbsw::new(@time.Period::new(2, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Bbsw2M::as_ibor_index(self : Bbsw2M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bbsw2M::business_day_convention(
  self : Bbsw2M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bbsw2M::end_of_month(self : Bbsw2M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bbsw2M::forwarding_term_structure(
  self : Bbsw2M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bbsw2M::clone(
  self : Bbsw2M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bbsw2M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bbsw2M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bbsw2M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bbsw2M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bbsw2M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw2M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw2M with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw2M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Bbsw with a tenor of 3 months.
pub struct Bbsw3M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bbsw3M index.
pub fn Bbsw3M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bbsw3M raise @base.QlError {
  {
    index: Bbsw::new(@time.Period::new(3, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Bbsw3M::as_ibor_index(self : Bbsw3M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bbsw3M::business_day_convention(
  self : Bbsw3M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bbsw3M::end_of_month(self : Bbsw3M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bbsw3M::forwarding_term_structure(
  self : Bbsw3M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bbsw3M::clone(
  self : Bbsw3M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bbsw3M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bbsw3M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bbsw3M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bbsw3M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bbsw3M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw3M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw3M with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw3M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Bbsw with a tenor of 4 months.
pub struct Bbsw4M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bbsw4M index.
pub fn Bbsw4M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bbsw4M raise @base.QlError {
  {
    index: Bbsw::new(@time.Period::new(4, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Bbsw4M::as_ibor_index(self : Bbsw4M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bbsw4M::business_day_convention(
  self : Bbsw4M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bbsw4M::end_of_month(self : Bbsw4M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bbsw4M::forwarding_term_structure(
  self : Bbsw4M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bbsw4M::clone(
  self : Bbsw4M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bbsw4M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bbsw4M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bbsw4M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bbsw4M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bbsw4M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw4M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw4M with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw4M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Bbsw with a tenor of 5 months.
pub struct Bbsw5M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bbsw5M index.
pub fn Bbsw5M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bbsw5M raise @base.QlError {
  {
    index: Bbsw::new(@time.Period::new(5, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Bbsw5M::as_ibor_index(self : Bbsw5M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bbsw5M::business_day_convention(
  self : Bbsw5M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bbsw5M::end_of_month(self : Bbsw5M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bbsw5M::forwarding_term_structure(
  self : Bbsw5M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bbsw5M::clone(
  self : Bbsw5M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bbsw5M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bbsw5M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bbsw5M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bbsw5M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bbsw5M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw5M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw5M with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw5M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Bbsw with a tenor of 6 months.
pub struct Bbsw6M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bbsw6M index.
pub fn Bbsw6M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bbsw6M raise @base.QlError {
  {
    index: Bbsw::new(@time.Period::new(6, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Bbsw6M::as_ibor_index(self : Bbsw6M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bbsw6M::business_day_convention(
  self : Bbsw6M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bbsw6M::end_of_month(self : Bbsw6M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bbsw6M::forwarding_term_structure(
  self : Bbsw6M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bbsw6M::clone(
  self : Bbsw6M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bbsw6M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bbsw6M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bbsw6M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bbsw6M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bbsw6M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw6M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw6M with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bbsw6M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
