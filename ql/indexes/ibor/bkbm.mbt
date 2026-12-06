// Ported from QuantLib v1.44 ql/indexes/ibor/bkbm.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Fabrice Lecuyer

///|
/// New Zealand Bank Bill Benchmark Rate.
pub struct Bkbm {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bkbm index.
pub fn Bkbm::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bkbm raise @base.QlError {
  let index = @indexes.IborIndex::new(
    "Bkbm",
    tenor,
    0,
    @currencies.nzd_currency(),
    @time.Calendar::new(implementation=Some(@calendars.NewZealand::new())),
    @time.ModifiedFollowing,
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
pub fn Bkbm::as_ibor_index(self : Bkbm) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bkbm::business_day_convention(
  self : Bkbm,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bkbm::end_of_month(self : Bkbm) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bkbm::forwarding_term_structure(
  self : Bkbm,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bkbm::clone(
  self : Bkbm,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bkbm with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bkbm with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bkbm with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bkbm with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bkbm with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm with fn forecast_fixing(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Bkbm with a tenor of 1 months.
pub struct Bkbm1M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bkbm1M index.
pub fn Bkbm1M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bkbm1M raise @base.QlError {
  {
    index: Bkbm::new(@time.Period::new(1, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Bkbm1M::as_ibor_index(self : Bkbm1M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bkbm1M::business_day_convention(
  self : Bkbm1M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bkbm1M::end_of_month(self : Bkbm1M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bkbm1M::forwarding_term_structure(
  self : Bkbm1M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bkbm1M::clone(
  self : Bkbm1M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bkbm1M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bkbm1M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bkbm1M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bkbm1M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bkbm1M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm1M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm1M with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm1M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Bkbm with a tenor of 2 months.
pub struct Bkbm2M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bkbm2M index.
pub fn Bkbm2M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bkbm2M raise @base.QlError {
  {
    index: Bkbm::new(@time.Period::new(2, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Bkbm2M::as_ibor_index(self : Bkbm2M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bkbm2M::business_day_convention(
  self : Bkbm2M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bkbm2M::end_of_month(self : Bkbm2M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bkbm2M::forwarding_term_structure(
  self : Bkbm2M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bkbm2M::clone(
  self : Bkbm2M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bkbm2M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bkbm2M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bkbm2M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bkbm2M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bkbm2M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm2M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm2M with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm2M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Bkbm with a tenor of 3 months.
pub struct Bkbm3M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bkbm3M index.
pub fn Bkbm3M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bkbm3M raise @base.QlError {
  {
    index: Bkbm::new(@time.Period::new(3, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Bkbm3M::as_ibor_index(self : Bkbm3M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bkbm3M::business_day_convention(
  self : Bkbm3M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bkbm3M::end_of_month(self : Bkbm3M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bkbm3M::forwarding_term_structure(
  self : Bkbm3M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bkbm3M::clone(
  self : Bkbm3M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bkbm3M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bkbm3M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bkbm3M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bkbm3M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bkbm3M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm3M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm3M with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm3M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Bkbm with a tenor of 4 months.
pub struct Bkbm4M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bkbm4M index.
pub fn Bkbm4M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bkbm4M raise @base.QlError {
  {
    index: Bkbm::new(@time.Period::new(4, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Bkbm4M::as_ibor_index(self : Bkbm4M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bkbm4M::business_day_convention(
  self : Bkbm4M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bkbm4M::end_of_month(self : Bkbm4M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bkbm4M::forwarding_term_structure(
  self : Bkbm4M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bkbm4M::clone(
  self : Bkbm4M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bkbm4M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bkbm4M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bkbm4M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bkbm4M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bkbm4M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm4M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm4M with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm4M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Bkbm with a tenor of 5 months.
pub struct Bkbm5M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bkbm5M index.
pub fn Bkbm5M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bkbm5M raise @base.QlError {
  {
    index: Bkbm::new(@time.Period::new(5, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Bkbm5M::as_ibor_index(self : Bkbm5M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bkbm5M::business_day_convention(
  self : Bkbm5M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bkbm5M::end_of_month(self : Bkbm5M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bkbm5M::forwarding_term_structure(
  self : Bkbm5M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bkbm5M::clone(
  self : Bkbm5M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bkbm5M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bkbm5M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bkbm5M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bkbm5M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bkbm5M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm5M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm5M with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm5M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Bkbm with a tenor of 6 months.
pub struct Bkbm6M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Bkbm6M index.
pub fn Bkbm6M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bkbm6M raise @base.QlError {
  {
    index: Bkbm::new(@time.Period::new(6, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Bkbm6M::as_ibor_index(self : Bkbm6M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bkbm6M::business_day_convention(
  self : Bkbm6M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bkbm6M::end_of_month(self : Bkbm6M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bkbm6M::forwarding_term_structure(
  self : Bkbm6M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Bkbm6M::clone(
  self : Bkbm6M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bkbm6M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bkbm6M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bkbm6M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bkbm6M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bkbm6M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm6M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm6M with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bkbm6M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
