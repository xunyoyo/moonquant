// Ported from QuantLib v1.44 ql/indexes/ibor/custom.hpp.
// Ported from QuantLib v1.44 ql/indexes/ibor/custom.cpp.

///|
/// LIBOR-style index with separate fixing, value and maturity calendars.
pub struct CustomIborIndex {
  priv index : @indexes.IborIndex
  priv value_calendar : @time.Calendar
  priv maturity_calendar : @time.Calendar
}

///|
/// Constructs an index using the three supplied calendars.
pub fn CustomIborIndex::new(
  family_name : String,
  tenor : @time.Period,
  settlement_days : Int32,
  currency : @currency.Currency,
  fixing_calendar : @time.Calendar,
  value_calendar : @time.Calendar,
  maturity_calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  day_counter : @time.DayCounter,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> CustomIborIndex raise @base.QlError {
  let index = @indexes.IborIndex::new(
    family_name,
    tenor,
    settlement_days,
    currency,
    fixing_calendar,
    convention,
    end_of_month,
    day_counter,
    forwarding?,
  )
  { index, value_calendar, maturity_calendar, }
}

///|
/// Returns the value-date calendar.
pub fn CustomIborIndex::value_calendar(
  self : CustomIborIndex,
) -> @time.Calendar {
  self.value_calendar
}

///|
/// Returns the maturity calendar.
pub fn CustomIborIndex::maturity_calendar(
  self : CustomIborIndex,
) -> @time.Calendar {
  self.maturity_calendar
}

///|
/// Counts back on the value calendar, then adjusts to the preceding fixing day.
pub fn CustomIborIndex::fixing_date(
  self : CustomIborIndex,
  value_date : @time.Date,
) -> @time.Date raise @base.QlError {
  let fixing_date = self.value_calendar.advance(
    value_date,
    -@indexes.InterestRateIndex::fixing_days(self),
    @time.Days,
  )
  @curvebase.Index::fixing_calendar(self.index).adjust(
    fixing_date,
    convention=@time.Preceding,
  )
}

///|
/// Advances on the value calendar, then adjusts on the maturity calendar.
pub fn CustomIborIndex::value_date(
  self : CustomIborIndex,
  fixing_date : @time.Date,
) -> @time.Date raise @base.QlError {
  @base.ql_require(
    @curvebase.Index::is_valid_fixing_date(self, fixing_date),
    "Fixing date " + Show::to_string(fixing_date) + " is not valid",
  )
  let spot_date = self.value_calendar.advance(
    fixing_date,
    @indexes.InterestRateIndex::fixing_days(self),
    @time.Days,
  )
  self.maturity_calendar.adjust(spot_date)
}

///|
/// Advances to maturity on the maturity calendar.
pub fn CustomIborIndex::maturity_date(
  self : CustomIborIndex,
  value_date : @time.Date,
) -> @time.Date raise @base.QlError {
  self.maturity_calendar.advance_period(
    value_date,
    @indexes.InterestRateIndex::tenor(self),
    convention=self.index.business_day_convention(),
    end_of_month=self.index.end_of_month(),
  )
}

///|
/// Clones the custom index with a different forwarding curve.
pub fn CustomIborIndex::clone(
  self : CustomIborIndex,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> CustomIborIndex raise @base.QlError {
  let ibor = self.index.ibor_base()
  let base = ibor.interest_rate_index
  CustomIborIndex::new(
    base.family_name_,
    base.tenor_,
    base.fixing_days_,
    base.currency_,
    base.fixing_calendar_,
    self.value_calendar,
    self.maturity_calendar,
    ibor.convention_,
    ibor.end_of_month_,
    base.day_counter_,
    forwarding~,
  )
}

///|
pub fn CustomIborIndex::business_day_convention(
  self : CustomIborIndex,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn CustomIborIndex::end_of_month(self : CustomIborIndex) -> Bool {
  self.index.end_of_month()
}

///|
pub fn CustomIborIndex::forwarding_term_structure(
  self : CustomIborIndex,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
pub impl @observe.Observable for CustomIborIndex with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for CustomIborIndex with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for CustomIborIndex with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for CustomIborIndex with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for CustomIborIndex with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @indexes.InterestRateIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for CustomIborIndex with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for CustomIborIndex with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  self.maturity_date(date)
}

///|
pub impl @indexes.InterestRateIndex for CustomIborIndex with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  self.index.ibor_base().forecast_fixing(self, date)
}

///|
pub impl @indexes.InterestRateIndex for CustomIborIndex with fn value_date(
  self,
  date,
) raise @base.QlError {
  self.value_date(date)
}

///|
pub impl @indexes.InterestRateIndex for CustomIborIndex with fn fixing_date(
  self,
  date,
) raise @base.QlError {
  self.fixing_date(date)
}
