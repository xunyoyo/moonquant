// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/fixedlocalvolsurface.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/fixedlocalvolsurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
#derive(Eq)
pub(all) enum FixedLocalVolSurfaceExtrapolation {
  ConstantExtrapolation
  InterpolatorDefaultExtrapolation
}

///|
priv struct LocalVolSlice {
  samples : Array[Double]
  interpolation : @interpolations.Interpolation
}

///|
/// Local volatility surface defined by fixed time, strike, and volatility data.
pub struct FixedLocalVolSurface {
  priv base_ : @volatility.VolatilityTermStructureBase
  priv max_date_ : @time.Date
  priv times_ : Array[Double]
  priv strikes_ : Array[Array[Double]]
  priv local_vols_ : @linear_algebra.Matrix
  priv mut slices_ : Array[LocalVolSlice]
  priv lower_extrapolation_ : FixedLocalVolSurfaceExtrapolation
  priv upper_extrapolation_ : FixedLocalVolSurfaceExtrapolation
}

///|
pub fn FixedLocalVolSurface::new(
  reference_date : @time.Date,
  dates : Array[@time.Date],
  strikes : Array[Double],
  local_vol_matrix : @linear_algebra.Matrix,
  day_counter : @time.DayCounter,
  lower_extrapolation? : FixedLocalVolSurfaceExtrapolation,
  upper_extrapolation? : FixedLocalVolSurfaceExtrapolation,
) -> FixedLocalVolSurface raise @base.QlError {
  @base.ql_require(dates.length() > 0, "empty date vector")
  @base.ql_require(
    dates[0] >= reference_date,
    "cannot have dates[0] < referenceDate",
  )
  let times = Array::make(dates.length(), 0.0)
  for j in 0..<dates.length() {
    times[j] = day_counter.year_fraction(reference_date, dates[j])
  }
  let strike_grid = strikes.copy()
  let strike_grids = Array::make(dates.length(), strike_grid)
  FixedLocalVolSurface::with_max_date(
    reference_date,
    dates[dates.length() - 1],
    times,
    strike_grids,
    local_vol_matrix,
    day_counter,
    lower_extrapolation?,
    upper_extrapolation?,
  )
}

///|
pub fn FixedLocalVolSurface::with_times(
  reference_date : @time.Date,
  times : Array[Double],
  strikes : Array[Double],
  local_vol_matrix : @linear_algebra.Matrix,
  day_counter : @time.DayCounter,
  lower_extrapolation? : FixedLocalVolSurfaceExtrapolation,
  upper_extrapolation? : FixedLocalVolSurfaceExtrapolation,
) -> FixedLocalVolSurface raise @base.QlError {
  @base.ql_require(times.length() > 0, "empty time vector")
  let strike_grid = strikes.copy()
  let strike_grids = Array::make(times.length(), strike_grid)
  FixedLocalVolSurface::with_times_and_strike_grids(
    reference_date,
    times,
    strike_grids,
    local_vol_matrix,
    day_counter,
    lower_extrapolation?,
    upper_extrapolation?,
  )
}

///|
pub fn FixedLocalVolSurface::with_times_and_strike_grids(
  reference_date : @time.Date,
  times : Array[Double],
  strikes : Array[Array[Double]],
  local_vol_matrix : @linear_algebra.Matrix,
  day_counter : @time.DayCounter,
  lower_extrapolation? : FixedLocalVolSurfaceExtrapolation,
  upper_extrapolation? : FixedLocalVolSurfaceExtrapolation,
) -> FixedLocalVolSurface raise @base.QlError {
  @base.ql_require(times.length() > 0, "empty time vector")
  FixedLocalVolSurface::with_max_date(
    reference_date,
    @daycounters.year_fraction_to_date(
      day_counter,
      reference_date,
      times[times.length() - 1],
    ),
    times,
    strikes,
    local_vol_matrix,
    day_counter,
    lower_extrapolation?,
    upper_extrapolation?,
  )
}

///|
fn FixedLocalVolSurface::with_max_date(
  reference_date : @time.Date,
  max_date : @time.Date,
  times : Array[Double],
  strikes : Array[Array[Double]],
  local_vol_matrix : @linear_algebra.Matrix,
  day_counter : @time.DayCounter,
  lower_extrapolation? : FixedLocalVolSurfaceExtrapolation,
  upper_extrapolation? : FixedLocalVolSurfaceExtrapolation,
) -> FixedLocalVolSurface raise @base.QlError {
  @base.ql_require(
    times.length() > 0 && strikes.length() > 0 && strikes[0].length() > 0,
    "empty local volatility surface data",
  )
  @base.ql_require(
    times.length() == local_vol_matrix.columns(),
    "mismatch between date vector and vol matrix colums",
  )
  @base.ql_require(
    strikes.length() == times.length(),
    "need strikes for every time step",
  )
  @base.ql_require(times[0] >= 0.0, "cannot have times[0] < 0")
  for j in 1..<times.length() {
    @base.ql_require(times[j] > times[j - 1], "dates must be sorted unique!")
  }
  for j in 0..<times.length() {
    @base.ql_require(
      strikes[j].length() == local_vol_matrix.rows(),
      "mismatch between money-strike vector and vol matrix rows",
    )
    for i in 1..<strikes[j].length() {
      @base.ql_require(
        strikes[j][i] >= strikes[j][i - 1],
        "strikes must be sorted",
      )
    }
  }
  let calendar_impl = @time.NullCalendar::new()
  let calendar_impl : &@time.CalendarImpl = calendar_impl
  let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
  let base = @volatility.VolatilityTermStructureBase::with_reference_date(
    reference_date,
    calendar,
    @time.Following,
    day_counter~,
  )
  let result : FixedLocalVolSurface = {
    base_: base,
    max_date_: max_date,
    times_: times.copy(),
    // The per-time grids model QuantLib's shared_ptr strike vectors. Keep
    // each supplied grid aliased so caller edits remain visible.
    strikes_: strikes.copy(),
    local_vols_: local_vol_matrix,
    slices_: [],
    lower_extrapolation_: lower_extrapolation.unwrap_or(ConstantExtrapolation),
    upper_extrapolation_: upper_extrapolation.unwrap_or(ConstantExtrapolation),
  }
  result.set_interpolation(
    @interpolations.InterpolationFactory::with_update_flag(fn(
      x,
      y,
      update,
    ) raise @base.QlError {
      @interpolations.LinearInterpolation::new(x, y, update~)
    }),
  )
  result
}

///|
pub fn FixedLocalVolSurface::set_interpolation(
  self : FixedLocalVolSurface,
  factory : @interpolations.InterpolationFactory,
) -> Unit raise @base.QlError {
  let slices : Array[LocalVolSlice] = []
  for j in 0..<self.times_.length() {
    let strikes = self.strikes_[j]
    let samples = Array::make(strikes.length(), 0.0)
    for i in 0..<samples.length() {
      samples[i] = self.local_vols_.get_checked(i, j)
    }
    let interpolation = @interpolations.interpolate_without_update(
      factory, strikes, samples,
    )
    interpolation.update()
    slices.push({ samples, interpolation, })
  }
  self.slices_ = slices
  @observe.Node::touch(self.base_.term_structure().node)
}

///|
/// QuantLib's interpolation holds a matrix column iterator. The MoonBit
/// factory takes an array, so refresh that array while keeping cached coefficients.
fn FixedLocalVolSurface::slice_value(
  self : FixedLocalVolSurface,
  column : Int32,
  strike : Double,
) -> Double raise @base.QlError {
  let slice = self.slices_[column]
  for row in 0..<slice.samples.length() {
    slice.samples[row] = self.local_vols_.get_checked(row, column)
  }
  slice.interpolation.call(strike, allow_extrapolation=true)
}

///|
pub impl LocalVolTermStructure for FixedLocalVolSurface with fn local_vol_impl(
  self,
  time,
  strike,
) raise @base.QlError {
  let time = if time < self.times_[0] {
    self.times_[0]
  } else if time > self.times_[self.times_.length() - 1] {
    self.times_[self.times_.length() - 1]
  } else {
    time
  }
  let mut index = 0
  while index < self.times_.length() && self.times_[index] < time {
    index = index + 1
  }
  if index == self.times_.length() {
    index = self.times_.length() - 1
  }
  if @math.close_enough(time, self.times_[index]) {
    let strikes = self.strikes_[index]
    if strikes[0] < strikes[strikes.length() - 1] {
      self.slice_value(index, strike)
    } else {
      self.local_vols_.get_checked(self.local_vols_.rows() / 2, index)
    }
  } else {
    let earlier_strikes = self.strikes_[index - 1]
    let later_strikes = self.strikes_[index]
    let earlier_strike = if self.lower_extrapolation_ == ConstantExtrapolation &&
      strike < earlier_strikes[0] {
      earlier_strikes[0]
    } else if self.upper_extrapolation_ == ConstantExtrapolation &&
      strike > earlier_strikes[earlier_strikes.length() - 1] {
      earlier_strikes[earlier_strikes.length() - 1]
    } else {
      strike
    }
    let later_strike = if self.lower_extrapolation_ == ConstantExtrapolation &&
      strike < later_strikes[0] {
      later_strikes[0]
    } else if self.upper_extrapolation_ == ConstantExtrapolation &&
      strike > later_strikes[later_strikes.length() - 1] {
      later_strikes[later_strikes.length() - 1]
    } else {
      strike
    }
    let early = if earlier_strikes[0] <
      earlier_strikes[earlier_strikes.length() - 1] {
      self.slice_value(index - 1, earlier_strike)
    } else {
      self.local_vols_.get_checked(self.local_vols_.rows() / 2, index - 1)
    }
    let later = self.slice_value(index, later_strike)
    early +
    (later - early) /
    (self.times_[index] - self.times_[index - 1]) *
    (time - self.times_[index - 1])
  }
}

///|
pub impl @observe.Observable for FixedLocalVolSurface with fn node(self) {
  self.base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for FixedLocalVolSurface with fn base(self) {
  self.base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for FixedLocalVolSurface with fn max_date(
  self,
) {
  self.max_date_
}

///|
pub impl @curvebase.TermStructure for FixedLocalVolSurface with fn max_time(
  self,
) {
  self.times_[self.times_.length() - 1]
}

///|
pub impl @volatility.VolatilityTermStructure for FixedLocalVolSurface with fn volatility_base(
  self,
) {
  self.base_
}

///|
pub impl @volatility.VolatilityTermStructure for FixedLocalVolSurface with fn min_strike(
  self,
) {
  self.strikes_[self.strikes_.length() - 1][0]
}

///|
pub impl @volatility.VolatilityTermStructure for FixedLocalVolSurface with fn max_strike(
  self,
) {
  let strikes = self.strikes_[self.strikes_.length() - 1]
  strikes[strikes.length() - 1]
}

///|
pub fn FixedLocalVolSurface::max_date(
  self : FixedLocalVolSurface,
) -> @time.Date {
  self.max_date_
}

///|
pub fn FixedLocalVolSurface::max_time(self : FixedLocalVolSurface) -> Double {
  self.times_[self.times_.length() - 1]
}

///|
pub fn FixedLocalVolSurface::min_strike(self : FixedLocalVolSurface) -> Double {
  self.strikes_[self.strikes_.length() - 1][0]
}

///|
pub fn FixedLocalVolSurface::max_strike(self : FixedLocalVolSurface) -> Double {
  let strikes = self.strikes_[self.strikes_.length() - 1]
  strikes[strikes.length() - 1]
}
