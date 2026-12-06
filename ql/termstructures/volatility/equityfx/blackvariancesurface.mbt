// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/blackvariancesurface.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/blackvariancesurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2003, 2004 StatPro Italia srl

///|
#derive(Eq)
pub(all) enum BlackVarianceSurfaceExtrapolation {
  ConstantExtrapolation
  InterpolatorDefaultExtrapolation
}

///|
/// Black volatility surface represented by an interpolated variance surface.
pub struct BlackVarianceSurface {
  priv base_ : BlackVolTermStructureBase
  priv day_counter_ : @time.DayCounter
  priv max_date_ : @time.Date
  priv strikes_ : Array[Double]
  priv times_ : Array[Double]
  priv variances_ : @linear_algebra.Matrix
  priv mut surface_ : @interpolations.Interpolation2D
  priv lower_extrapolation_ : BlackVarianceSurfaceExtrapolation
  priv upper_extrapolation_ : BlackVarianceSurfaceExtrapolation
}

///|
pub fn BlackVarianceSurface::new(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  dates : Array[@time.Date],
  strikes : Array[Double],
  black_vol_matrix : @linear_algebra.Matrix,
  day_counter : @time.DayCounter,
  lower_extrapolation? : BlackVarianceSurfaceExtrapolation,
  upper_extrapolation? : BlackVarianceSurfaceExtrapolation,
) -> BlackVarianceSurface raise @base.QlError {
  let strikes = strikes.copy()
  @base.ql_require(
    dates.length() == black_vol_matrix.columns(),
    "mismatch between date vector and vol matrix colums",
  )
  @base.ql_require(
    strikes.length() == black_vol_matrix.rows(),
    "mismatch between money-strike vector and vol matrix rows",
  )
  @base.ql_require(
    dates.length() > 0 && strikes.length() > 0,
    "empty volatility surface data",
  )
  @base.ql_require(
    dates[0] >= reference_date,
    "cannot have dates[0] < referenceDate",
  )
  let times = Array::make(dates.length() + 1, 0.0)
  let variances = @linear_algebra.Matrix::new(
    strikes.length(),
    dates.length() + 1,
  )
  for j in 0..<dates.length() {
    let time = day_counter.year_fraction(reference_date, dates[j])
    @base.ql_require(time > times[j], "dates must be sorted unique!")
    times[j + 1] = time
    for i in 0..<strikes.length() {
      let volatility = black_vol_matrix.get_checked(i, j)
      variances.set((i, j + 1), time * volatility * volatility)
    }
  }
  let surface = @interpolations.BilinearInterpolation::new(
    times, strikes, variances,
  ) catch {
    _ => @base.ql_fail("failed to initialize bilinear variance surface")
  }
  {
    base_: BlackVolTermStructureBase::with_reference_date(
      reference_date,
      calendar~,
      day_counter~,
    ),
    day_counter_: day_counter,
    max_date_: dates[dates.length() - 1],
    strikes_: strikes,
    times_: times,
    variances_: variances,
    surface_: surface,
    lower_extrapolation_: lower_extrapolation.unwrap_or(
      InterpolatorDefaultExtrapolation,
    ),
    upper_extrapolation_: upper_extrapolation.unwrap_or(
      InterpolatorDefaultExtrapolation,
    ),
  }
}

///|
pub fn BlackVarianceSurface::set_interpolation(
  self : BlackVarianceSurface,
  interpolator : (Array[Double], Array[Double], @linear_algebra.Matrix) -> @interpolations.Interpolation2D raise,
) -> Unit raise @base.QlError {
  self.surface_ = interpolator(self.times_, self.strikes_, self.variances_) catch {
    _ => @base.ql_fail("failed to initialize variance surface interpolation")
  }
  @observe.Node::touch(@observe.Observable::node(self))
}

///|
pub impl BlackVolTermStructure for BlackVarianceSurface with fn black_vol_base(
  self,
) {
  self.base_
}

///|
pub impl BlackVarianceTermStructure for BlackVarianceSurface

///|
pub impl @observe.Observable for BlackVarianceSurface with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for BlackVarianceSurface with fn base(self) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for BlackVarianceSurface with fn max_date(
  self,
) {
  self.max_date_
}

///|
pub impl @volatility.VolatilityTermStructure for BlackVarianceSurface with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for BlackVarianceSurface with fn min_strike(
  self,
) {
  self.strikes_[0]
}

///|
pub impl @volatility.VolatilityTermStructure for BlackVarianceSurface with fn max_strike(
  self,
) {
  self.strikes_[self.strikes_.length() - 1]
}

///|
pub impl BlackVolTermStructure for BlackVarianceSurface with fn black_variance_impl(
  self,
  time,
  strike,
) raise @base.QlError {
  if time == 0.0 {
    0.0
  } else {
    let strike = if strike < self.strikes_[0] &&
      self.lower_extrapolation_ == ConstantExtrapolation {
      self.strikes_[0]
    } else if strike > self.strikes_[self.strikes_.length() - 1] &&
      self.upper_extrapolation_ == ConstantExtrapolation {
      self.strikes_[self.strikes_.length() - 1]
    } else {
      strike
    }
    let last_time = self.times_[self.times_.length() - 1]
    if time <= last_time {
      self.surface_.call(time, strike, allow_extrapolation=true) catch {
        _ => @base.ql_fail("variance surface interpolation failed")
      }
    } else {
      (self.surface_.call(last_time, strike, allow_extrapolation=true) catch {
        _ => @base.ql_fail("variance surface interpolation failed")
      }) *
      time /
      last_time
    }
  }
}

///|
pub fn BlackVarianceSurface::day_counter(
  self : BlackVarianceSurface,
) -> @time.DayCounter {
  self.day_counter_
}

///|
pub fn BlackVarianceSurface::max_date(
  self : BlackVarianceSurface,
) -> @time.Date {
  self.max_date_
}

///|
pub fn BlackVarianceSurface::min_strike(self : BlackVarianceSurface) -> Double {
  self.strikes_[0]
}

///|
pub fn BlackVarianceSurface::max_strike(self : BlackVarianceSurface) -> Double {
  self.strikes_[self.strikes_.length() - 1]
}

///|
/// K0001 uses a typed visitor callback for C++ acyclic visitor dispatch.
pub fn BlackVarianceSurface::accept(
  self : BlackVarianceSurface,
  visitor : @observe.Visitor[BlackVarianceSurface],
) -> Unit raise {
  (visitor.visit)(self)
}
