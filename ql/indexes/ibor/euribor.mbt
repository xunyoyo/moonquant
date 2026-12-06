// Ported from QuantLib v1.44 ql/indexes/ibor/euribor.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/euribor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2006 Chiara Fornarola
// Copyright (C) 2009 Roland Lichters
// Copyright (C) 2009 Ferdinando Ametrano
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Chiara Fornarola

///|
fn ibor_tenor_convention(
  tenor : @time.Period,
) -> @time.BusinessDayConvention raise @base.QlError {
  match tenor.units() {
    Days | Weeks => @time.Following
    Months | Years => @time.ModifiedFollowing
    _ => @base.ql_fail("invalid time units")
  }
}

///|
/// Euro Interbank Offered Rate.
pub struct Euribor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Euribor index.
pub fn Euribor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Euribor raise @base.QlError {
  let convention = ibor_tenor_convention(tenor)
  let end_of_month = convention == @time.ModifiedFollowing
  let index = @indexes.IborIndex::new(
    "Euribor",
    tenor,
    2,
    @currencies.eur_currency(),
    @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
    convention,
    end_of_month,
    @daycounters.Actual360::new().to_day_counter(),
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
pub fn Euribor::as_ibor_index(self : Euribor) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Euribor::business_day_convention(
  self : Euribor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Euribor::end_of_month(self : Euribor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Euribor::forwarding_term_structure(
  self : Euribor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Euribor::clone(
  self : Euribor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Euribor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Euribor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Euribor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Euribor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Euribor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Euribor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Euribor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Euribor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Euribor using the Actual/365 Fixed day count.
pub struct Euribor365 {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Euribor365 index.
pub fn Euribor365::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Euribor365 raise @base.QlError {
  let convention = ibor_tenor_convention(tenor)
  let end_of_month = convention == @time.ModifiedFollowing
  let index = @indexes.IborIndex::new(
    "Euribor365",
    tenor,
    2,
    @currencies.eur_currency(),
    @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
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
/// Returns the underlying index.
pub fn Euribor365::as_ibor_index(self : Euribor365) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Euribor365::business_day_convention(
  self : Euribor365,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Euribor365::end_of_month(self : Euribor365) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Euribor365::forwarding_term_structure(
  self : Euribor365,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Euribor365::clone(
  self : Euribor365,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Euribor365 with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Euribor365 with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Euribor365 with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Euribor365 with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Euribor365 with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Euribor365 with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Euribor365 with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Euribor365 with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Euribor with a tenor of 1 weeks.
pub struct Euribor1W {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Euribor1W index.
pub fn Euribor1W::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Euribor1W raise @base.QlError {
  {
    index: Euribor::new(@time.Period::new(1, @time.Weeks), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Euribor1W::as_ibor_index(self : Euribor1W) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Euribor1W::business_day_convention(
  self : Euribor1W,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Euribor1W::end_of_month(self : Euribor1W) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Euribor1W::forwarding_term_structure(
  self : Euribor1W,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Euribor1W::clone(
  self : Euribor1W,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Euribor1W with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Euribor1W with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Euribor1W with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Euribor1W with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Euribor1W with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Euribor1W with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Euribor1W with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Euribor1W with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Euribor with a tenor of 1 months.
pub struct Euribor1M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Euribor1M index.
pub fn Euribor1M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Euribor1M raise @base.QlError {
  {
    index: Euribor::new(@time.Period::new(1, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Euribor1M::as_ibor_index(self : Euribor1M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Euribor1M::business_day_convention(
  self : Euribor1M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Euribor1M::end_of_month(self : Euribor1M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Euribor1M::forwarding_term_structure(
  self : Euribor1M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Euribor1M::clone(
  self : Euribor1M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Euribor1M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Euribor1M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Euribor1M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Euribor1M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Euribor1M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Euribor1M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Euribor1M with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Euribor1M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Euribor with a tenor of 3 months.
pub struct Euribor3M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Euribor3M index.
pub fn Euribor3M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Euribor3M raise @base.QlError {
  {
    index: Euribor::new(@time.Period::new(3, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Euribor3M::as_ibor_index(self : Euribor3M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Euribor3M::business_day_convention(
  self : Euribor3M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Euribor3M::end_of_month(self : Euribor3M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Euribor3M::forwarding_term_structure(
  self : Euribor3M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Euribor3M::clone(
  self : Euribor3M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Euribor3M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Euribor3M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Euribor3M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Euribor3M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Euribor3M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Euribor3M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Euribor3M with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Euribor3M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Euribor with a tenor of 6 months.
pub struct Euribor6M {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Euribor6M index.
pub fn Euribor6M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Euribor6M raise @base.QlError {
  {
    index: Euribor::new(@time.Period::new(6, @time.Months), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Euribor6M::as_ibor_index(self : Euribor6M) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Euribor6M::business_day_convention(
  self : Euribor6M,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Euribor6M::end_of_month(self : Euribor6M) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Euribor6M::forwarding_term_structure(
  self : Euribor6M,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Euribor6M::clone(
  self : Euribor6M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Euribor6M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Euribor6M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Euribor6M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Euribor6M with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Euribor6M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Euribor6M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Euribor6M with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Euribor6M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
/// Euribor with a tenor of 1 years.
pub struct Euribor1Y {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the Euribor1Y index.
pub fn Euribor1Y::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Euribor1Y raise @base.QlError {
  {
    index: Euribor::new(@time.Period::new(1, @time.Years), forwarding?).as_ibor_index(),
  }
}

///|
/// Returns the underlying index.
pub fn Euribor1Y::as_ibor_index(self : Euribor1Y) -> @indexes.IborIndex {
  self.index
}

///|
pub fn Euribor1Y::business_day_convention(
  self : Euribor1Y,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Euribor1Y::end_of_month(self : Euribor1Y) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Euribor1Y::forwarding_term_structure(
  self : Euribor1Y,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn Euribor1Y::clone(
  self : Euribor1Y,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for Euribor1Y with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Euribor1Y with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Euribor1Y with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Euribor1Y with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Euribor1Y with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Euribor1Y with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Euribor1Y with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for Euribor1Y with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
