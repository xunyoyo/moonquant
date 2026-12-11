// Ported from QuantLib v1.44 ql/indexes/ibor/bibor.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/bibor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Matthias Groncki

///|
/// Bangkok Interbank Offered Rate index.
pub struct Bibor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs a Bibor index for the supplied tenor.
pub fn Bibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bibor raise @base.QlError {
  let convention = match tenor.units() {
    @time.Days | @time.Weeks => @time.Following
    @time.Months | @time.Years => @time.ModifiedFollowing
    _ => @base.ql_fail("invalid time units")
  }
  let end_of_month = match tenor.units() {
    @time.Days | @time.Weeks => false
    @time.Months | @time.Years => true
    _ => @base.ql_fail("invalid time units")
  }
  let index = @indexes.IborIndex::new(
    "Bibor",
    tenor,
    2,
    @currencies.thb_currency(),
    @time.Calendar::new(implementation=Some(@calendars.Thailand::new())),
    convention,
    end_of_month,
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
pub fn Bibor::as_ibor_index(self : Bibor) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bibor::business_day_convention(
  self : Bibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bibor::end_of_month(self : Bibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bibor::forwarding_term_structure(
  self : Bibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Bibor::clone(
  self : Bibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bibor with fn maturity_date(self, date) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Constructs a Bibor index with a one-week tenor.
pub struct BiborSW {
  priv index : @indexes.IborIndex
}

///|
pub fn BiborSW::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> BiborSW raise @base.QlError {
  {
    index: Bibor::new(@time.Period::new(1, @time.Weeks), forwarding?).as_ibor_index(),
  }
}

///|
/// Constructs a Bibor index with a one-month tenor.
pub struct Bibor1M {
  priv index : @indexes.IborIndex
}

///|
pub fn Bibor1M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bibor1M raise @base.QlError {
  {
    index: Bibor::new(@time.Period::new(1, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Constructs a Bibor index with a one-year tenor.
pub struct Bibor1Y {
  priv index : @indexes.IborIndex
}

///|
pub fn Bibor1Y::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bibor1Y raise @base.QlError {
  {
    index: Bibor::new(@time.Period::new(1, @time.Years), forwarding?).as_ibor_index(),
  }
}

///|
/// Constructs a Bibor index with a two-month tenor.
pub struct Bibor2M {
  priv index : @indexes.IborIndex
}

///|
pub fn Bibor2M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bibor2M raise @base.QlError {
  {
    index: Bibor::new(@time.Period::new(2, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Constructs a Bibor index with a three-month tenor.
pub struct Bibor3M {
  priv index : @indexes.IborIndex
}

///|
pub fn Bibor3M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bibor3M raise @base.QlError {
  {
    index: Bibor::new(@time.Period::new(3, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Constructs a Bibor index with a six-month tenor.
pub struct Bibor6M {
  priv index : @indexes.IborIndex
}

///|
pub fn Bibor6M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Bibor6M raise @base.QlError {
  {
    index: Bibor::new(@time.Period::new(6, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying Ibor index for each fixed-tenor Bibor type.
pub fn BiborSW::as_ibor_index(self : BiborSW) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bibor1M::as_ibor_index(self : Bibor1M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bibor1Y::as_ibor_index(self : Bibor1Y) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bibor2M::as_ibor_index(self : Bibor2M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bibor3M::as_ibor_index(self : Bibor3M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Bibor6M::as_ibor_index(self : Bibor6M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn BiborSW::business_day_convention(
  self : BiborSW,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn BiborSW::end_of_month(self : BiborSW) -> Bool {
  self.index.end_of_month()
}

///|
pub fn BiborSW::forwarding_term_structure(
  self : BiborSW,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn BiborSW::clone(
  self : BiborSW,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for BiborSW with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for BiborSW with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for BiborSW with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for BiborSW with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for BiborSW with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for BiborSW with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for BiborSW with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for BiborSW with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
pub fn Bibor1M::business_day_convention(
  self : Bibor1M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bibor1M::end_of_month(self : Bibor1M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bibor1M::forwarding_term_structure(
  self : Bibor1M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Bibor1M::clone(
  self : Bibor1M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bibor1M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bibor1M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bibor1M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bibor1M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bibor1M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bibor1M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bibor1M with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bibor1M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
pub fn Bibor1Y::business_day_convention(
  self : Bibor1Y,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bibor1Y::end_of_month(self : Bibor1Y) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bibor1Y::forwarding_term_structure(
  self : Bibor1Y,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Bibor1Y::clone(
  self : Bibor1Y,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bibor1Y with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bibor1Y with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bibor1Y with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bibor1Y with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bibor1Y with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bibor1Y with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bibor1Y with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bibor1Y with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
pub fn Bibor2M::business_day_convention(
  self : Bibor2M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bibor2M::end_of_month(self : Bibor2M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bibor2M::forwarding_term_structure(
  self : Bibor2M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Bibor2M::clone(
  self : Bibor2M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bibor2M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bibor2M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bibor2M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bibor2M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bibor2M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bibor2M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bibor2M with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bibor2M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
pub fn Bibor3M::business_day_convention(
  self : Bibor3M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bibor3M::end_of_month(self : Bibor3M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bibor3M::forwarding_term_structure(
  self : Bibor3M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Bibor3M::clone(
  self : Bibor3M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bibor3M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bibor3M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bibor3M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bibor3M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bibor3M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bibor3M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bibor3M with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bibor3M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
pub fn Bibor6M::business_day_convention(
  self : Bibor6M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Bibor6M::end_of_month(self : Bibor6M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Bibor6M::forwarding_term_structure(
  self : Bibor6M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub fn Bibor6M::clone(
  self : Bibor6M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Bibor6M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Bibor6M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Bibor6M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Bibor6M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Bibor6M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Bibor6M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Bibor6M with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Bibor6M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
