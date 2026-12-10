// Ported from QuantLib v1.44 ql/indexes/ibor/libor.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/libor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Chiara Fornarola
// Copyright (C) 2005, 2006, 2008 StatPro Italia srl

///|
/// ICE LIBOR for term fixings in currencies other than EUR.
pub struct Libor {
  priv index : @indexes.IborIndex
  priv financial_center_calendar : @time.Calendar
  priv joint_calendar : @time.Calendar
}

///|
/// Constructs a term LIBOR index.
pub fn Libor::new(
  family_name : String,
  tenor : @time.Period,
  settlement_days : Int32,
  currency : @currency.Currency,
  financial_center_calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> Libor raise @base.QlError {
  let london = @time.Calendar::new(
    implementation=Some(@calendars.UnitedKingdom::new(market=Exchange)),
  )
  let convention = ibor_tenor_convention(tenor)
  let end_of_month = convention == @time.ModifiedFollowing
  let index = @indexes.IborIndex::new(
    family_name,
    tenor,
    settlement_days,
    currency,
    london,
    convention,
    end_of_month,
    day_counter,
    forwarding?,
  )
  let joint_calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.JointCalendar::from_two(
        london,
        financial_center_calendar,
        rule=JoinHolidays,
      ),
    ),
  )
  @base.ql_require(
    index.ibor_base().interest_rate_index.tenor_.units() != @time.Days,
    "for daily tenors (" +
    @time.short_period(index.ibor_base().interest_rate_index.tenor_).format() +
    ") dedicated DailyTenor constructor must be used",
  )
  @base.ql_require(
    currency != @currencies.eur_currency(),
    "for EUR Libor dedicated EurLibor constructor must be used",
  )
  { index, financial_center_calendar, joint_calendar, }
}

///|
/// Returns the calendar of London and the currency’s financial center.
pub fn Libor::joint_calendar(self : Libor) -> @time.Calendar {
  self.joint_calendar
}

///|
/// Returns an IborIndex view retaining the joint calendar's date rules.
pub fn Libor::as_ibor_index(self : Libor) -> @indexes.IborIndex {
  self.index.with_overrides(
    @indexes.IborIndexOverrides::new(
      value_date=date => self.value_date(date),
      maturity_date=date => self.maturity_date(date),
      clone=forwarding => self.clone(forwarding).as_ibor_index(),
    ),
  )
}

///|
/// Advances on the London calendar, then adjusts on the joint calendar.
pub fn Libor::value_date(
  self : Libor,
  fixing_date : @time.Date,
) -> @time.Date raise @base.QlError {
  @base.ql_require(
    @curvebase.Index::is_valid_fixing_date(self, fixing_date),
    "Fixing date " + Show::to_string(fixing_date) + " is not valid",
  )
  let london = @curvebase.Index::fixing_calendar(self.index)
  let spot_date = london.advance(
    fixing_date,
    @indexes.InterestRateIndex::fixing_days(self),
    @time.Days,
  )
  self.joint_calendar.adjust(spot_date)
}

///|
/// Advances to maturity on the joint calendar.
pub fn Libor::maturity_date(
  self : Libor,
  value_date : @time.Date,
) -> @time.Date raise @base.QlError {
  self.joint_calendar.advance_period(
    value_date,
    @indexes.InterestRateIndex::tenor(self),
    convention=self.index.business_day_convention(),
    end_of_month=self.index.end_of_month(),
  )
}

///|
/// Clones LIBOR with a different forwarding curve.
pub fn Libor::clone(
  self : Libor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> Libor raise @base.QlError {
  let base = self.index.ibor_base().interest_rate_index
  Libor::new(
    base.family_name_,
    base.tenor_,
    base.fixing_days_,
    base.currency_,
    self.financial_center_calendar,
    base.day_counter_,
    forwarding~,
  )
}

///|
pub fn Libor::business_day_convention(
  self : Libor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn Libor::end_of_month(self : Libor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn Libor::forwarding_term_structure(
  self : Libor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub impl @observe.Observable for Libor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for Libor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for Libor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for Libor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for Libor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @indexes.InterestRateIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for Libor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for Libor with fn maturity_date(self, date) raise @base.QlError {
  self.maturity_date(date)
}

///|
pub impl @indexes.InterestRateIndex for Libor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  self.index.ibor_base().forecast_fixing(self, date)
}

///|
pub impl @indexes.InterestRateIndex for Libor with fn value_date(self, date) raise @base.QlError {
  self.value_date(date)
}

///|
/// ICE LIBOR for daily tenors in currencies other than EUR.
pub struct DailyTenorLibor {
  priv index : @indexes.IborIndex
}

///|
/// Constructs the DailyTenorLibor index.
pub fn DailyTenorLibor::new(
  family_name : String,
  settlement_days : Int32,
  currency : @currency.Currency,
  financial_center_calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> DailyTenorLibor raise @base.QlError {
  let london = @time.Calendar::new(
    implementation=Some(@calendars.UnitedKingdom::new(market=Exchange)),
  )
  let index = @indexes.IborIndex::new(
    family_name,
    @time.Period::new(1, @time.Days),
    settlement_days,
    currency,
    @time.Calendar::new(
      implementation=Some(
        @calendars.JointCalendar::from_two(
          london,
          financial_center_calendar,
          rule=JoinHolidays,
        ),
      ),
    ),
    @time.Following,
    false,
    day_counter,
    forwarding?,
  )
  @base.ql_require(
    currency != @currencies.eur_currency(),
    "for EUR Libor dedicated EurLibor constructor must be used",
  )
  { index, }
}

///|
/// Returns the underlying index.
pub fn DailyTenorLibor::as_ibor_index(
  self : DailyTenorLibor,
) -> @indexes.IborIndex {
  self.index
}

///|
pub fn DailyTenorLibor::business_day_convention(
  self : DailyTenorLibor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn DailyTenorLibor::end_of_month(self : DailyTenorLibor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn DailyTenorLibor::forwarding_term_structure(
  self : DailyTenorLibor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// Clones the index with a different forwarding curve.
pub fn DailyTenorLibor::clone(
  self : DailyTenorLibor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for DailyTenorLibor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorLibor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorLibor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for DailyTenorLibor with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for DailyTenorLibor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorLibor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorLibor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
pub impl @indexes.InterestRateIndex for DailyTenorLibor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}
