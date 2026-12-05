// Ported from QuantLib v1.44 ql/index.hpp.
// Ported from QuantLib v1.44 ql/index.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2007, 2008 Ferdinando Ametrano
// Copyright (C) 2007 Chiara Fornarola
// Copyright (C) 2006, 2007 StatPro Italia srl

///|
/// Common interface for indexes that provide historical fixings.
/// Implementations supply the index identity, fixing calendar, date
/// validation, and fixing calculation.
pub(open) trait Index: @observe.Observable {
  fn name(Self) -> String
  fn fixing_calendar(Self) -> @time.Calendar
  fn is_valid_fixing_date(Self, @time.Date) -> Bool raise @base.QlError
  fn fixing(Self, @time.Date, forecast_todays_fixing? : Bool) -> Double raise @base.QlError
  fn allows_native_fixings(Self) -> Bool = _
  fn update(Self) -> Unit = _
  fn has_historical_fixing(Self, @time.Date) -> Bool = _
  fn past_fixing(Self, @time.Date) -> Double raise @base.QlError = _
  fn time_series(Self) -> @fixings.TimeSeries[Double] = _
  fn add_fixing(Self, @time.Date, Double, force_overwrite? : Bool) -> Unit raise @base.QlError = _
  fn add_fixings(Self, @fixings.TimeSeries[Double], force_overwrite? : Bool) -> Unit raise @base.QlError = _
  fn add_fixings_from_arrays(
    Self,
    ArrayView[@time.Date],
    ArrayView[Double],
    force_overwrite? : Bool,
  ) -> Unit raise @base.QlError = _
  fn clear_fixings(Self) -> Unit raise @base.QlError = _
}

///|
impl Index with fn allows_native_fixings(_) {
  true
}

///|
/// Reports whether a fixing is stored for the requested date.
impl Index with fn has_historical_fixing(self, fixing_date) {
  IndexManager::instance().has_fixing(self.name(), fixing_date)
}

///|
/// Returns a stored fixing after checking that the date is valid.
impl Index with fn past_fixing(self, fixing_date) raise @base.QlError {
  @base.ql_require(
    self.is_valid_fixing_date(fixing_date),
    Show::to_string(fixing_date) + " is not a valid fixing date",
  )
  IndexManager::instance().get_history(self.name())[fixing_date]
}

///|
/// Returns the historical fixing time series for this index.
/// The returned series is a snapshot so callers cannot mutate stored fixings
/// without validation or observer notification (K0033).
impl Index with fn time_series(self) {
  let history = IndexManager::instance().get_history(self.name())
  @fixings.TimeSeries::from_dates(history.dates(), history.values())
}

///|
/// Notifies observers that the index has changed.
impl Index with fn update(self) {
  @observe.Observable::node(self).touch()
}

///|

///|
/// Adds one historical fixing for a valid fixing date.
impl Index with fn add_fixing(
  self,
  fixing_date,
  fixing,
  force_overwrite~ = false,
) raise @base.QlError {
  @base.ql_require(
    self.allows_native_fixings(),
    "native fixings not allowed for " +
    self.name() +
    "; refer to underlying indices instead",
  )
  @base.ql_require(
    self.is_valid_fixing_date(fixing_date),
    Show::to_string(fixing_date) + " is not a valid fixing date",
  )
  IndexManager::instance().add_fixing(
    self.name(),
    fixing_date,
    fixing,
    force_overwrite~,
  )
}

///|
/// Adds all fixings in a time series for valid fixing dates.
impl Index with fn add_fixings(self, fixings, force_overwrite~ = false) raise @base.QlError {
  let dates = fixings.dates()
  let values = fixings.values()
  self.add_fixings_from_arrays(dates[:], values[:], force_overwrite~)
}

///|
/// Adds fixings in input order, preserving duplicate dates for validation.
impl Index with fn add_fixings_from_arrays(
  self,
  dates,
  values,
  force_overwrite~ = false,
) raise @base.QlError {
  @base.ql_require(
    self.allows_native_fixings(),
    "native fixings not allowed for " +
    self.name() +
    "; refer to underlying indices instead",
  )
  @base.ql_require(
    dates.length() == values.length(),
    "dates and fixing values must have the same length",
  )
  IndexManager::instance().add_fixings(
    self.name(),
    dates,
    values,
    force_overwrite,
    date => self.is_valid_fixing_date(date),
  )
}

///|
/// Clears this index's historical fixings and notifies its observers.
impl Index with fn clear_fixings(self) raise @base.QlError {
  @base.ql_require(
    self.allows_native_fixings(),
    "native fixings not allowed for " +
    self.name() +
    "; refer to underlying indices instead",
  )
  IndexManager::instance().clear_history(self.name())
}
