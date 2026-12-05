// Ported from QuantLib v1.44 ql/termstructures/interpolatedcurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 StatPro Italia srl

///|
/// Shared state and protected operations for interpolated term structures.
pub struct InterpolatedCurveBase {
  priv mut times : Array[Double]
  priv mut data : Array[Double]
  priv mut interpolation : @interpolations.Interpolation
  priv mut interpolator : @interpolations.InterpolationFactory
  priv mut max_date : @time.Date
}

///|
/// Creates a curve base with explicit times and data.
pub fn InterpolatedCurveBase::new(
  times : Array[Double],
  data : Array[Double],
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedCurveBase {
  {
    times: times.copy(),
    data: data.copy(),
    interpolation: @interpolations.Interpolation::new(),
    interpolator,
    max_date: @base.null(),
  }
}

///|
/// Creates a curve base with times and an equally sized, zero-filled data array.
pub fn InterpolatedCurveBase::with_times(
  times : Array[Double],
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedCurveBase {
  let data = Array::make(times.length(), 0.0)
  InterpolatedCurveBase::new(times, data, interpolator)
}

///|
/// Creates a curve base with zero-filled times and data arrays.
pub fn InterpolatedCurveBase::with_size(
  size : Int32,
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedCurveBase {
  let times = Array::make(size, 0.0)
  let data = Array::make(size, 0.0)
  InterpolatedCurveBase::new(times, data, interpolator)
}

///|
/// Creates an empty curve base.
pub fn InterpolatedCurveBase::empty(
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedCurveBase {
  InterpolatedCurveBase::new([], [], interpolator)
}

///|
/// Rebuilds the interpolation from a copy of another curve base.
pub fn InterpolatedCurveBase::copy(
  self : InterpolatedCurveBase,
) -> InterpolatedCurveBase raise @base.QlError {
  let result = InterpolatedCurveBase::new(
    self.times.copy(),
    self.data.copy(),
    self.interpolator,
  )
  result.setup_interpolation()
  result
}

///|
/// Copies another curve into this one and rebuilds its interpolation.
/// The existing maximum date is retained, matching C++ copy assignment.
pub fn InterpolatedCurveBase::assign_from(
  self : InterpolatedCurveBase,
  other : InterpolatedCurveBase,
) -> Unit raise @base.QlError {
  self.replace_times(other.times)
  self.replace_data(other.data)
  self.interpolator = other.interpolator
  self.setup_interpolation()
}

///|
/// Replaces times while retaining the current array when its length matches.
fn InterpolatedCurveBase::replace_times(
  self : InterpolatedCurveBase,
  times : Array[Double],
) -> Unit {
  if self.times.length() == times.length() {
    for i in 0..<times.length() {
      self.times[i] = times[i]
    }
  } else {
    self.times = times.copy()
  }
}

///|
/// Replaces data while retaining the current array when its length matches.
fn InterpolatedCurveBase::replace_data(
  self : InterpolatedCurveBase,
  data : Array[Double],
) -> Unit {
  if self.data.length() == data.length() {
    for i in 0..<data.length() {
      self.data[i] = data[i]
    }
  } else {
    self.data = data.copy()
  }
}

///|
/// Returns the curve times. Protected in C++.
pub fn InterpolatedCurveBase::times(
  self : InterpolatedCurveBase,
) -> Array[Double] {
  self.times
}

///|
/// Replaces the curve times. Protected in C++.
pub fn InterpolatedCurveBase::set_times(
  self : InterpolatedCurveBase,
  times : Array[Double],
) -> Unit {
  self.replace_times(times)
}

///|
/// Returns the curve data. Protected in C++.
pub fn InterpolatedCurveBase::data(
  self : InterpolatedCurveBase,
) -> Array[Double] {
  self.data
}

///|
/// Replaces the curve data. Protected in C++.
pub fn InterpolatedCurveBase::set_data(
  self : InterpolatedCurveBase,
  data : Array[Double],
) -> Unit {
  self.replace_data(data)
}

///|
/// Returns the current interpolation. Protected in C++.
pub fn InterpolatedCurveBase::interpolation(
  self : InterpolatedCurveBase,
) -> @interpolations.Interpolation {
  self.interpolation
}

///|
/// Returns the interpolator factory. Protected in C++.
pub fn InterpolatedCurveBase::interpolator(
  self : InterpolatedCurveBase,
) -> @interpolations.InterpolationFactory {
  self.interpolator
}

///|
/// Replaces the interpolation object. Protected in C++.
pub fn InterpolatedCurveBase::set_interpolation(
  self : InterpolatedCurveBase,
  interpolation : @interpolations.Interpolation,
) -> Unit {
  self.interpolation = interpolation.copy()
}

///|
/// Replaces the interpolation factory. Protected in C++.
pub fn InterpolatedCurveBase::set_interpolator(
  self : InterpolatedCurveBase,
  interpolator : @interpolations.InterpolationFactory,
) -> Unit {
  self.interpolator = interpolator
}

///|
/// Returns the maximum date associated with the curve.
pub fn InterpolatedCurveBase::max_date(
  self : InterpolatedCurveBase,
) -> @time.Date {
  self.max_date
}

///|
/// Sets the maximum date associated with the curve.
pub fn InterpolatedCurveBase::set_max_date(
  self : InterpolatedCurveBase,
  date : @time.Date,
) -> Unit {
  self.max_date = date
}

///|
/// Converts dates to curve times and checks their ordering and distinctness.
pub fn InterpolatedCurveBase::setup_times(
  self : InterpolatedCurveBase,
  dates : Array[@time.Date],
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
) -> Unit raise @base.QlError {
  if self.times.length() != dates.length() {
    self.times = Array::make(dates.length(), 0.0)
  }
  self.times[0] = day_counter.year_fraction(reference_date, dates[0])
  for i in 1..<dates.length() {
    @base.ql_require(
      dates[i] > dates[i - 1],
      "dates not sorted: {dates[i]} passed after {dates[i - 1]}",
    )
    self.times[i] = day_counter.year_fraction(reference_date, dates[i])
    @base.ql_require(
      !@math.close(self.times[i], self.times[i - 1]),
      "two passed dates ({dates[i - 1]} and {dates[i]}) correspond to the same time under this curve's day count convention ({day_counter.name()})",
    )
  }
}

///|
/// Builds the interpolation using the current times and data. Protected in C++.
pub fn InterpolatedCurveBase::setup_interpolation(
  self : InterpolatedCurveBase,
) -> Unit raise @base.QlError {
  let interpolation = @interpolations.interpolate_without_update(
    self.interpolator,
    self.times,
    self.data,
  )
  self.interpolation = interpolation
}
