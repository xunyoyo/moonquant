// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/piecewiseblackvariancesurface.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/piecewiseblackvariancesurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Richard Amaya
// Copyright (C) 2026 Yassine Idyiahia

///|
/// A Black volatility surface built from one smile section per tenor.
pub struct PiecewiseBlackVarianceSurface {
  priv base_ : BlackVolTermStructureBase
  priv day_counter_ : @time.DayCounter
  priv max_date_ : @time.Date
  priv times_ : Array[Double]
  priv smile_sections_ : Array[&@volatility.SmileSection]
}

///|
pub fn PiecewiseBlackVarianceSurface::new(
  reference_date : @time.Date,
  dates : Array[@time.Date],
  smile_sections : Array[&@volatility.SmileSection],
  day_counter? : @time.DayCounter,
) -> PiecewiseBlackVarianceSurface raise @base.QlError {
  @base.ql_require(dates.length() > 0, "at least one date is required")
  @base.ql_require(
    dates.length() == smile_sections.length(),
    "mismatch between dates and smile sections",
  )
  let day_counter = day_counter.unwrap_or(@time.DayCounter::new())
  let base = BlackVolTermStructureBase::with_reference_date(
    reference_date,
    day_counter~,
  )
  let times = Array::make(dates.length(), 0.0)
  times[0] = day_counter.year_fraction(reference_date, dates[0])
  @base.ql_require(times[0] > 0.0, "first date must be after reference date")
  for i in 1..<dates.length() {
    times[i] = day_counter.year_fraction(reference_date, dates[i])
    @base.ql_require(times[i] > times[i - 1], "dates must be sorted and unique")
  }
  let node = base.volatility_base().term_structure().node
  for i in 0..<smile_sections.length() {
    node.register_with(@observe.Observable::node(smile_sections[i]))
  }
  {
    base_: base,
    day_counter_: day_counter,
    max_date_: dates[dates.length() - 1],
    times_: times,
    smile_sections_: smile_sections.copy(),
  }
}

///|
pub fn PiecewiseBlackVarianceSurface::with_single_section(
  reference_date : @time.Date,
  date : @time.Date,
  smile_section : &@volatility.SmileSection,
  day_counter? : @time.DayCounter,
) -> PiecewiseBlackVarianceSurface raise @base.QlError {
  PiecewiseBlackVarianceSurface::new(
    reference_date,
    [date],
    [smile_section],
    day_counter?,
  )
}

///|
pub fn PiecewiseBlackVarianceSurface::day_counter(
  self : PiecewiseBlackVarianceSurface,
) -> @time.DayCounter {
  self.day_counter_
}

///|
pub fn PiecewiseBlackVarianceSurface::max_date(
  self : PiecewiseBlackVarianceSurface,
) -> @time.Date {
  self.max_date_
}

///|
pub fn PiecewiseBlackVarianceSurface::min_strike(
  _ : PiecewiseBlackVarianceSurface,
) -> Double {
  @base.QL_MIN_REAL
}

///|
pub fn PiecewiseBlackVarianceSurface::max_strike(
  _ : PiecewiseBlackVarianceSurface,
) -> Double {
  @base.QL_MAX_REAL
}

///|
pub impl BlackVolTermStructure for PiecewiseBlackVarianceSurface with fn black_vol_base(
  self,
) {
  self.base_
}

///|
pub impl @observe.Observable for PiecewiseBlackVarianceSurface with fn node(
  self,
) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for PiecewiseBlackVarianceSurface with fn base(
  self,
) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for PiecewiseBlackVarianceSurface with fn max_date(
  self,
) {
  self.max_date_
}

///|
pub impl @volatility.VolatilityTermStructure for PiecewiseBlackVarianceSurface with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for PiecewiseBlackVarianceSurface with fn min_strike(
  self,
) {
  PiecewiseBlackVarianceSurface::min_strike(self)
}

///|
pub impl @volatility.VolatilityTermStructure for PiecewiseBlackVarianceSurface with fn max_strike(
  self,
) {
  PiecewiseBlackVarianceSurface::max_strike(self)
}

///|
pub impl BlackVarianceTermStructure for PiecewiseBlackVarianceSurface

///|
fn PiecewiseBlackVarianceSurface::section_variance(
  self : PiecewiseBlackVarianceSurface,
  index : Int32,
  strike : Double,
) -> Double raise @base.QlError {
  let section = self.smile_sections_[index]
  @base.ql_require(
    @curvebase.TermStructure::allows_extrapolation(self) ||
    (strike >= section.min_strike() && strike <= section.max_strike()),
    "strike (\{strike}) is outside the range of smile section \{index} [\{section.min_strike()}, \{section.max_strike()}]",
  )
  section.variance(strike)
}

///|
pub impl BlackVolTermStructure for PiecewiseBlackVarianceSurface with fn black_variance_impl(
  self,
  time,
  strike,
) raise @base.QlError {
  if time == 0.0 {
    0.0
  } else if time <= self.times_[0] {
    self.section_variance(0, strike) * time / self.times_[0]
  } else {
    let last = self.times_.length() - 1
    if time >= self.times_[last] {
      self.section_variance(last, strike) * time / self.times_[last]
    } else {
      let mut high = 0
      while self.times_[high] <= time {
        high += 1
      }
      let low = high - 1
      let variance_low = self.section_variance(low, strike)
      let variance_high = self.section_variance(high, strike)
      let alpha = (time - self.times_[low]) /
        (self.times_[high] - self.times_[low])
      variance_low + (variance_high - variance_low) * alpha
    }
  }
}

///|
pub impl BlackVolTermStructure for PiecewiseBlackVarianceSurface with fn smile_section_impl(
  self,
  time,
) raise @base.QlError {
  let mut index = 0
  while index < self.times_.length() && self.times_[index] < time {
    index += 1
  }
  if index < self.times_.length() &&
    @math.close_enough(time, self.times_[index]) {
    self.smile_sections_[index]
  } else {
    BlackVolSmileSectionAdapter::{
      state: @volatility.SmileSectionBase::with_exercise_time(
        time,
        day_counter=PiecewiseBlackVarianceSurface::day_counter(self),
      ),
      exercise_time: time,
      volatility: self,
    }
  }
}

///|
pub fn PiecewiseBlackVarianceSurface::make_from_grid(
  reference_date : @time.Date,
  dates : Array[@time.Date],
  strikes : Array[Double],
  black_vols : @linear_algebra.Matrix,
  day_counter? : @time.DayCounter,
) -> PiecewiseBlackVarianceSurface raise @base.QlError {
  @base.ql_require(
    black_vols.rows() == strikes.length(),
    "mismatch between strikes and matrix rows",
  )
  @base.ql_require(
    black_vols.columns() == dates.length(),
    "mismatch between dates and matrix columns",
  )
  let day_counter = day_counter.unwrap_or(@time.DayCounter::new())
  let linear = @interpolations.InterpolationFactory::with_update_flag(fn(
    x,
    y,
    update,
  ) {
    @interpolations.LinearInterpolation::new(x, y, update~)
  })
  let sections : Array[&@volatility.SmileSection] = []
  for j in 0..<dates.length() {
    let time = day_counter.year_fraction(reference_date, dates[j])
    @base.ql_require(time > 0.0, "date must be after reference date")
    let sqrt_time = time.sqrt()
    let std_devs = Array::make(strikes.length(), 0.0)
    for i in 0..<strikes.length() {
      std_devs[i] = black_vols.get_checked(i, j) * sqrt_time
    }
    let section = @volatility.InterpolatedSmileSection::with_expiry_date(
      dates[j],
      strikes.copy(),
      std_devs,
      @base.null(),
      day_counter~,
      reference_date~,
      interpolator=linear,
    )
    sections.push(section)
  }
  PiecewiseBlackVarianceSurface::new(
    reference_date,
    dates,
    sections,
    day_counter~,
  )
}

///|
/// K0001 maps the C++ acyclic visitor to a typed callback.
pub fn PiecewiseBlackVarianceSurface::accept(
  self : PiecewiseBlackVarianceSurface,
  visitor : @observe.Visitor[PiecewiseBlackVarianceSurface],
) -> Unit raise {
  (visitor.visit)(self)
}
