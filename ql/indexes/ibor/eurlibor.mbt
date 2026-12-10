// Ported from QuantLib v1.44 ql/indexes/ibor/eurlibor.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/eurlibor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Chiara Fornarola

///|
fn eurlibor_convention(
  tenor : @time.Period,
) -> @time.BusinessDayConvention raise @base.QlError {
  match tenor.units() {
    Days | Weeks => @time.Following
    Months | Years => @time.ModifiedFollowing
    _ => @base.ql_fail("invalid time units")
  }
}

///|
/// Euro LIBOR fixed in London by ICE.
pub struct EURLibor {
  priv index : @indexes.IborIndex
  priv target : @time.Calendar
}

///|
pub fn EURLibor::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> EURLibor raise @base.QlError {
  let target = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let london = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedKingdom::new(market=@calendars.Market::Exchange),
    ),
  )
  let fixing_calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.JointCalendar::from_two(
        london,
        target,
        rule=@calendars.JoinHolidays,
      ),
    ),
  )
  let convention = eurlibor_convention(tenor)
  let index = @indexes.IborIndex::new(
    "EURLibor",
    tenor,
    2,
    @currencies.eur_currency(),
    fixing_calendar,
    convention,
    convention == @time.ModifiedFollowing,
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
  @base.ql_require(
    tenor.units() != @time.Days,
    "for daily tenors dedicated DailyTenor constructor must be used",
  )
  { index, target, }
}

///|
/// Returns an IborIndex view retaining TARGET value and maturity date rules.
pub fn EURLibor::as_ibor_index(self : EURLibor) -> @indexes.IborIndex {
  self.index.with_overrides(
    @indexes.IborIndexOverrides::new(
      value_date=date => self.value_date(date),
      maturity_date=date => self.maturity_date(date),
      clone=forwarding => self.clone(forwarding).as_ibor_index(),
    ),
  )
}

///|
pub fn EURLibor::fixing_date(
  self : EURLibor,
  value_date : @time.Date,
) -> @time.Date raise @base.QlError {
  let date = self.target.advance(
    value_date,
    -@indexes.InterestRateIndex::fixing_days(self),
    @time.Days,
  )
  @curvebase.Index::fixing_calendar(self.index).adjust(
    date,
    convention=@time.Preceding,
  )
}

///|
pub fn EURLibor::value_date(
  self : EURLibor,
  fixing_date : @time.Date,
) -> @time.Date raise @base.QlError {
  @base.ql_require(
    @curvebase.Index::is_valid_fixing_date(self.index, fixing_date),
    "Fixing date " + Show::to_string(fixing_date) + " is not valid",
  )
  self.target.advance(
    fixing_date,
    @indexes.InterestRateIndex::fixing_days(self),
    @time.Days,
  )
}

///|
pub fn EURLibor::maturity_date(
  self : EURLibor,
  value_date : @time.Date,
) -> @time.Date raise @base.QlError {
  self.target.advance_period(
    value_date,
    @indexes.InterestRateIndex::tenor(self.index),
    convention=self.index.business_day_convention(),
    end_of_month=self.index.end_of_month(),
  )
}

///|
pub fn EURLibor::forecast_fixing(
  self : EURLibor,
  fixing_date : @time.Date,
) -> Double raise @base.QlError {
  self.index.ibor_base().forecast_fixing(self, fixing_date)
}

///|
pub fn EURLibor::clone(
  self : EURLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> EURLibor raise @base.QlError {
  EURLibor::new(@indexes.InterestRateIndex::tenor(self.index), forwarding~)
}

///|
pub fn EURLibor::business_day_convention(
  self : EURLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn EURLibor::end_of_month(self : EURLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn EURLibor::forwarding_term_structure(
  self : EURLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub impl @observe.Observable for EURLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for EURLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for EURLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for EURLibor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for EURLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @indexes.InterestRateIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  self.forecast_fixing(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor with fn value_date(self, date) raise @base.QlError {
  self.value_date(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor with fn fixing_date(self, date) raise @base.QlError {
  self.fixing_date(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  EURLibor::maturity_date(self, date)
}

///|
pub struct DailyTenorEURLibor {
  priv index : @indexes.IborIndex
}

///|
pub fn DailyTenorEURLibor::new(
  settlement_days : Int32,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> DailyTenorEURLibor raise @base.QlError {
  let index = @indexes.IborIndex::new(
    "EURLibor",
    @time.Period::new(1, @time.Days),
    settlement_days,
    @currencies.eur_currency(),
    @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
    @time.Following,
    false,
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
  { index, }
}

///|
pub struct EURLiborON {
  priv index : @indexes.IborIndex
}

///|
pub fn EURLiborON::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> EURLiborON raise @base.QlError {
  { index: DailyTenorEURLibor::new(0, forwarding?).as_ibor_index(), }
}

///|
pub struct EURLibor1M {
  priv index : EURLibor
}

///|
pub fn EURLibor1M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> EURLibor1M raise @base.QlError {
  { index: EURLibor::new(@time.Period::new(1, @time.Months), forwarding?), }
}

///|
pub fn EURLibor1M::as_ibor_index(self : EURLibor1M) -> @indexes.IborIndex {
  self.index.as_ibor_index()
}

///|
pub fn EURLibor1M::clone(
  self : EURLibor1M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> EURLibor raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for EURLibor1M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for EURLibor1M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for EURLibor1M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for EURLibor1M with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for EURLibor1M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @indexes.InterestRateIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor1M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor1M with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  self.index.maturity_date(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor1M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  self.index.forecast_fixing(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor1M with fn value_date(
  self,
  date,
) raise @base.QlError {
  self.index.value_date(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor1M with fn fixing_date(
  self,
  date,
) raise @base.QlError {
  self.index.fixing_date(date)
}

///|
pub struct EURLibor1Y {
  priv index : EURLibor
}

///|
pub fn EURLibor1Y::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> EURLibor1Y raise @base.QlError {
  { index: EURLibor::new(@time.Period::new(1, @time.Years), forwarding?), }
}

///|
pub fn EURLibor1Y::as_ibor_index(self : EURLibor1Y) -> @indexes.IborIndex {
  self.index.as_ibor_index()
}

///|
pub fn EURLibor1Y::clone(
  self : EURLibor1Y,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> EURLibor raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for EURLibor1Y with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for EURLibor1Y with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for EURLibor1Y with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for EURLibor1Y with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for EURLibor1Y with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @indexes.InterestRateIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor1Y with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor1Y with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  self.index.maturity_date(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor1Y with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  self.index.forecast_fixing(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor1Y with fn value_date(
  self,
  date,
) raise @base.QlError {
  self.index.value_date(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor1Y with fn fixing_date(
  self,
  date,
) raise @base.QlError {
  self.index.fixing_date(date)
}

///|
pub struct EURLibor3M {
  priv index : EURLibor
}

///|
pub fn EURLibor3M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> EURLibor3M raise @base.QlError {
  { index: EURLibor::new(@time.Period::new(3, @time.Months), forwarding?), }
}

///|
pub fn EURLibor3M::as_ibor_index(self : EURLibor3M) -> @indexes.IborIndex {
  self.index.as_ibor_index()
}

///|
pub fn EURLibor3M::clone(
  self : EURLibor3M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> EURLibor raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for EURLibor3M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for EURLibor3M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for EURLibor3M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for EURLibor3M with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for EURLibor3M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @indexes.InterestRateIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor3M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor3M with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  self.index.maturity_date(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor3M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  self.index.forecast_fixing(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor3M with fn value_date(
  self,
  date,
) raise @base.QlError {
  self.index.value_date(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor3M with fn fixing_date(
  self,
  date,
) raise @base.QlError {
  self.index.fixing_date(date)
}

///|
pub struct EURLibor6M {
  priv index : EURLibor
}

///|
pub fn EURLibor6M::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> EURLibor6M raise @base.QlError {
  { index: EURLibor::new(@time.Period::new(6, @time.Months), forwarding?), }
}

///|
pub fn EURLibor6M::as_ibor_index(self : EURLibor6M) -> @indexes.IborIndex {
  self.index.as_ibor_index()
}

///|
pub fn EURLibor6M::clone(
  self : EURLibor6M,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> EURLibor raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for EURLibor6M with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for EURLibor6M with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for EURLibor6M with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for EURLibor6M with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for EURLibor6M with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @indexes.InterestRateIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor6M with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor6M with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  self.index.maturity_date(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor6M with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  self.index.forecast_fixing(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor6M with fn value_date(
  self,
  date,
) raise @base.QlError {
  self.index.value_date(date)
}

///|
pub impl @indexes.InterestRateIndex for EURLibor6M with fn fixing_date(
  self,
  date,
) raise @base.QlError {
  self.index.fixing_date(date)
}

///|
pub fn DailyTenorEURLibor::as_ibor_index(
  self : DailyTenorEURLibor,
) -> @indexes.IborIndex {
  self.index
}

///|
pub fn DailyTenorEURLibor::clone(
  self : DailyTenorEURLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub fn DailyTenorEURLibor::business_day_convention(
  self : DailyTenorEURLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn DailyTenorEURLibor::end_of_month(self : DailyTenorEURLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn DailyTenorEURLibor::forwarding_term_structure(
  self : DailyTenorEURLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub impl @observe.Observable for DailyTenorEURLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorEURLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorEURLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorEURLibor with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for DailyTenorEURLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorEURLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorEURLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorEURLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
pub fn EURLiborON::as_ibor_index(self : EURLiborON) -> @indexes.IborIndex {
  self.index
}

///|
pub fn EURLiborON::clone(
  self : EURLiborON,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub fn EURLiborON::business_day_convention(
  self : EURLiborON,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn EURLiborON::end_of_month(self : EURLiborON) -> Bool {
  self.index.end_of_month()
}

///|
pub fn EURLiborON::forwarding_term_structure(
  self : EURLiborON,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub impl @observe.Observable for EURLiborON with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for EURLiborON with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for EURLiborON with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for EURLiborON with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for EURLiborON with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for EURLiborON with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for EURLiborON with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for EURLiborON with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
