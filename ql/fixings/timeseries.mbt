// Ported from QuantLib v1.44 ql/timeseries.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Joseph Wang
// Copyright (C) 2010 Liquidnet Holdings, Inc.

///|
/// Container for historical data indexed by date.
/// The C++ Container template parameter maps to the default Date-ordered
/// container under D0060. The public reverse helper is an iterator-category
/// dispatch implementation detail and is not exposed under D0060.
pub struct TimeSeries[T] {
  values_ : @sorted_map.SortedMap[@time.Date, T]
}

///|
pub fn[T] TimeSeries::new() -> TimeSeries[T] {
  { values_: @sorted_map.SortedMap([]), }
}

///|
/// Initializes the series from corresponding date and value sequences.
pub fn[T] TimeSeries::from_dates(
  dates : ArrayView[@time.Date],
  values : ArrayView[T],
) -> TimeSeries[T] {
  let series = TimeSeries::new()
  let count = dates.length()
  for i in 0..<count {
    series.values_.set(dates[i], values[i])
  }
  series
}

///|
/// Initializes consecutive dates starting with `first_date`.
pub fn[T] TimeSeries::from_values(
  first_date : @time.Date,
  values : ArrayView[T],
) -> TimeSeries[T] raise @base.QlError {
  let series = TimeSeries::new()
  for i in 0..<values.length() {
    series.values_.set(first_date.add_days(i), values[i])
  }
  series
}

///|
/// Returns the first date containing a historical datum.
pub fn[T] TimeSeries::first_date(
  self : TimeSeries[T],
) -> @time.Date raise @base.QlError {
  @base.ql_require(!self.empty(), "empty timeseries")
  self.values_.keys().collect()[0]
}

///|
/// Returns the last date containing a historical datum.
pub fn[T] TimeSeries::last_date(
  self : TimeSeries[T],
) -> @time.Date raise @base.QlError {
  @base.ql_require(!self.empty(), "empty timeseries")
  let dates = self.values_.keys().collect()
  dates[dates.length() - 1]
}

///|
/// Returns the number of stored observations, including null values.
pub fn[T] TimeSeries::size(self : TimeSeries[T]) -> Int32 {
  self.values_.length()
}

///|
pub fn[T] TimeSeries::empty(self : TimeSeries[T]) -> Bool {
  self.values_.is_empty()
}

///|
/// Returns the datum for `date`, or the type's null value when absent.
#alias("_[_]")
pub fn[T : @base.QlNull] TimeSeries::get(
  self : TimeSeries[T],
  date : @time.Date,
) -> T {
  self.values_.get_or_default(date, @base.null())
}

///|
/// Sets the datum for `date`.
#alias("_[_]=_")
pub fn[T] TimeSeries::set(
  self : TimeSeries[T],
  date : @time.Date,
  value : T,
) -> Unit {
  self.values_.set(date, value)
}

///|
/// Returns the datum at `date`, inserting a null observation when absent.
pub fn[T : @base.QlNull] TimeSeries::at(
  self : TimeSeries[T],
  date : @time.Date,
) -> T {
  self.values_.get_or_init(date, fn() { @base.null() })
}

///|
/// Returns an iterator beginning at `date`, or an empty iterator when absent.
pub fn[T] TimeSeries::find(
  self : TimeSeries[T],
  date : @time.Date,
) -> Iter[(@time.Date, T)] {
  match self.values_.get(date) {
    Some(_) => {
      let dates = self.values_
        .range(low=date, high=@time.Date::max_date())
        .to_array()
        .map(entry => entry.0)
      let mut index = 0
      Iter(fn() {
        if index < dates.length() {
          let next_date = dates[index]
          index += 1
          match self.values_.get(next_date) {
            Some(value) => Some((next_date, value))
            None => None
          }
        } else {
          None
        }
      })
    }
    None => [].iter()
  }
}

///|
/// Iterates over date/value pairs in ascending date order.
/// C++ begin/end map to this iterator under D0060.
pub fn[T] TimeSeries::iter(self : TimeSeries[T]) -> Iter[(@time.Date, T)] {
  self.values_.iter()
}

///|
/// Iterates over date/value pairs in descending date order.
/// C++ rbegin/rend map to this iterator under D0060.
pub fn[T] TimeSeries::rev_iter(self : TimeSeries[T]) -> Iter[(@time.Date, T)] {
  self.values_.rev_iter()
}

///|
/// Returns all dates in ascending order.
pub fn[T] TimeSeries::dates(self : TimeSeries[T]) -> Array[@time.Date] {
  self.values_.keys().collect()
}

///|
/// Returns all stored values in ascending date order.
pub fn[T] TimeSeries::values(self : TimeSeries[T]) -> Array[T] {
  self.values_.values().collect()
}
