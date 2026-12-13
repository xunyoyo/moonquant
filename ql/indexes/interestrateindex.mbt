// Ported from QuantLib v1.44 ql/indexes/interestrateindex.hpp.
// Ported from QuantLib v1.44 ql/indexes/interestrateindex.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2011 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl

///|
/// Shared state for interest rate index implementations.
/// The fields corresponding to C++ protected members are public so concrete
/// indexes in other packages can use them, as approved by K0016.
pub struct InterestRateIndexBase {
  node : @observe.Node
  family_name_ : String
  tenor_ : @time.Period
  fixing_days_ : Int32
  currency_ : @currency.Currency
  day_counter_ : @time.DayCounter
  name_ : String
  fixing_calendar_ : @time.Calendar
}

///|
/// Constructs the common state used by a concrete interest rate index.
pub fn InterestRateIndexBase::new(
  family_name : String,
  tenor : @time.Period,
  fixing_days : Int32,
  currency : @currency.Currency,
  fixing_calendar : @time.Calendar,
  day_counter : @time.DayCounter,
) -> InterestRateIndexBase raise @base.QlError {
  let tenor = tenor.copy()
  // QuantLib converts whole-year month tenors without normalizing day tenors.
  let tenor = if tenor.units() == @time.Months && tenor.length() % 12 == 0 {
    @time.Period::new(tenor.length() / 12, @time.Years)
  } else {
    tenor
  }
  let tenor_label = if tenor == @time.Period::new(1, @time.Days) {
    if fixing_days == 0 {
      "ON"
    } else if fixing_days == 1 {
      "TN"
    } else if fixing_days == 2 {
      "SN"
    } else {
      @time.short_period(tenor).format()
    }
  } else {
    @time.short_period(tenor).format()
  }
  let name = family_name + tenor_label + " " + day_counter.name()
  let node = @observe.Node::new()
  node.register_with(@observe.Settings::node())
  node.register_with(@curvebase.IndexManager::instance().notifier(name))
  {
    node,
    family_name_: family_name,
    tenor_: tenor,
    fixing_days_: fixing_days,
    currency_: currency,
    day_counter_: day_counter,
    name_: name,
    fixing_calendar_: fixing_calendar,
  }
}

///|
/// Abstract interest rate index. Implementations provide maturity and
/// forecasting rules and share the state created by `InterestRateIndexBase`.
pub(open) trait InterestRateIndex: @curvebase.Index {
  fn base(Self) -> InterestRateIndexBase
  fn as_ibor_index(Self) -> IborIndex? = _
  /// Publishes type information for index families defined in downstream packages.
  fn publish_self(Self) -> Unit = _
  fn maturity_date(Self, @time.Date) -> @time.Date raise @base.QlError
  fn forecast_fixing(Self, @time.Date) -> Double raise @base.QlError
  fn node(Self) -> @observe.Node = _
  fn name(Self) -> String = _
  fn fixing_calendar(Self) -> @time.Calendar = _
  fn is_valid_fixing_date(Self, @time.Date) -> Bool raise @base.QlError = _
  fn fixing(Self, @time.Date, forecast_todays_fixing? : Bool) -> Double raise @base.QlError = _
  fn family_name(Self) -> String = _
  fn tenor(Self) -> @time.Period = _
  fn fixing_days(Self) -> Int32 = _
  fn currency(Self) -> @currency.Currency = _
  fn day_counter(Self) -> @time.DayCounter = _
  fn fixing_date(Self, @time.Date) -> @time.Date raise @base.QlError = _
  fn value_date(Self, @time.Date) -> @time.Date raise @base.QlError = _
}

///|
impl InterestRateIndex with fn as_ibor_index(_) {
  None
}

///|
impl InterestRateIndex with fn publish_self(_) {
  ()
}

///|
impl InterestRateIndex with fn node(self) {
  self.base().node
}

///|
impl InterestRateIndex with fn name(self) {
  self.base().name_
}

///|
impl InterestRateIndex with fn fixing_calendar(self) {
  self.base().fixing_calendar_
}

///|
impl InterestRateIndex with fn is_valid_fixing_date(self, fixing_date) {
  @curvebase.Index::fixing_calendar(self).is_business_day(fixing_date)
}

///|
impl InterestRateIndex with fn fixing(
  self,
  fixing_date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  @base.ql_require(
    @curvebase.Index::is_valid_fixing_date(self, fixing_date),
    "Fixing date " + Show::to_string(fixing_date) + " is not valid",
  )
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  if fixing_date > today || (fixing_date == today && forecast_todays_fixing) {
    self.forecast_fixing(fixing_date)
  } else if fixing_date < today ||
    @observe.Settings::current().enforces_todays_historic_fixings() {
    let result = @curvebase.Index::past_fixing(self, fixing_date)
    @base.ql_require(
      result != @base.null(),
      "Missing " +
      @curvebase.Index::name(self) +
      " fixing for " +
      Show::to_string(fixing_date),
    )
    result
  } else {
    let result = @curvebase.Index::past_fixing(self, fixing_date) catch {
      _ => @base.null()
    }
    if result != @base.null() {
      result
    } else {
      self.forecast_fixing(fixing_date)
    }
  }
}

///|
impl InterestRateIndex with fn family_name(self) {
  self.base().family_name_
}

///|
impl InterestRateIndex with fn tenor(self) {
  self.base().tenor_.copy()
}

///|
impl InterestRateIndex with fn fixing_days(self) {
  self.base().fixing_days_
}

///|
impl InterestRateIndex with fn currency(self) {
  self.base().currency_
}

///|
impl InterestRateIndex with fn day_counter(self) {
  self.base().day_counter_
}

///|
impl InterestRateIndex with fn fixing_date(self, value_date) raise @base.QlError {
  @curvebase.Index::fixing_calendar(self).advance(
    value_date,
    -self.fixing_days(),
    @time.Days,
  )
}

///|
impl InterestRateIndex with fn value_date(self, fixing_date) raise @base.QlError {
  default_index_value_date(self, fixing_date)
}

///|
fn[I : InterestRateIndex] default_index_value_date(
  index : I,
  fixing_date : @time.Date,
) -> @time.Date raise @base.QlError {
  @base.ql_require(
    @curvebase.Index::is_valid_fixing_date(index, fixing_date),
    Show::to_string(fixing_date) + " is not a valid fixing date",
  )
  @curvebase.Index::fixing_calendar(index).advance(
    fixing_date,
    InterestRateIndex::fixing_days(index),
    @time.Days,
  )
}
