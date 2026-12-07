// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/blackvariancecurve.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/blackvariancecurve.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2003 StatPro Italia srl
// Copyright (C) 2026 Paolo D'Elia

///|
/// Black volatility curve represented by an interpolated variance curve.
pub struct BlackVarianceCurve {
  priv base_ : BlackVolTermStructureBase
  priv day_counter_ : @time.DayCounter
  priv max_date_ : @time.Date
  priv times_ : Array[Double]
  priv variances_ : Array[Double]
  priv mut variance_curve_ : @interpolations.Interpolation
  priv time_extrapolation_type_ : Type
}

///|
pub fn BlackVarianceCurve::new(
  reference_date : @time.Date,
  dates : Array[@time.Date],
  black_vol_curve : Array[Double],
  day_counter : @time.DayCounter,
  force_monotone_variance? : Bool,
  time_extrapolation_type? : Type,
) -> BlackVarianceCurve raise @base.QlError {
  @base.ql_require(
    dates.length() == black_vol_curve.length(),
    "mismatch between date vector and black vol vector",
  )
  @base.ql_require(dates.length() > 0, "empty date vector")
  @base.ql_require(
    dates[0] > reference_date,
    "cannot have dates[0] <= referenceDate",
  )
  let times = Array::make(dates.length() + 1, 0.0)
  let variances = Array::make(dates.length() + 1, 0.0)
  let base = BlackVolTermStructureBase::with_reference_date(
    reference_date,
    day_counter~,
  )
  for i in 0..<dates.length() {
    let time = day_counter.year_fraction(reference_date, dates[i])
    @base.ql_require(time > times[i], "dates must be sorted unique!")
    times[i + 1] = time
    variances[i + 1] = time * black_vol_curve[i] * black_vol_curve[i]
    @base.ql_require(
      variances[i + 1] >= variances[i] ||
      !force_monotone_variance.unwrap_or(true),
      "variance must be non-decreasing",
    )
  }
  let interpolation = @interpolations.LinearInterpolation::new(times, variances)
  {
    base_: base,
    day_counter_: day_counter,
    max_date_: dates[dates.length() - 1],
    times_: times,
    variances_: variances,
    variance_curve_: interpolation,
    time_extrapolation_type_: time_extrapolation_type.unwrap_or(FlatVolatility),
  }
}

///|
pub fn BlackVarianceCurve::day_counter(
  self : BlackVarianceCurve,
) -> @time.DayCounter {
  self.day_counter_
}

///|
pub fn BlackVarianceCurve::max_date(self : BlackVarianceCurve) -> @time.Date {
  self.max_date_
}

///|
pub fn BlackVarianceCurve::set_interpolation(
  self : BlackVarianceCurve,
  factory : @interpolations.InterpolationFactory,
) -> Unit raise @base.QlError {
  self.variance_curve_ = @interpolations.interpolate_without_update(
    factory,
    self.times_,
    self.variances_,
  )
  self.variance_curve_.update()
  @observe.Node::touch(@observe.Observable::node(self))
}

///|
pub impl BlackVolTermStructure for BlackVarianceCurve with fn black_vol_base(
  self,
) {
  self.base_
}

///|
pub impl BlackVolTermStructure for BlackVarianceCurve with fn as_black_variance_curve(
  self,
) {
  Some(self)
}

///|
pub impl @observe.Observable for BlackVarianceCurve with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for BlackVarianceCurve with fn base(self) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for BlackVarianceCurve with fn max_date(self) {
  self.max_date_
}

///|
pub impl @volatility.VolatilityTermStructure for BlackVarianceCurve with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for BlackVarianceCurve with fn min_strike(
  _,
) {
  @base.QL_MIN_REAL
}

///|
pub impl @volatility.VolatilityTermStructure for BlackVarianceCurve with fn max_strike(
  _,
) {
  @base.QL_MAX_REAL
}

///|
pub impl BlackVarianceTermStructure for BlackVarianceCurve

///|
pub impl BlackVolTermStructure for BlackVarianceCurve with fn black_variance_impl(
  self,
  time,
  _,
) raise @base.QlError {
  let last_time = self.times_[self.times_.length() - 1]
  if time <= last_time {
    let variance = self.variance_curve_.call(time, allow_extrapolation=true)
    if variance < 0.0 {
      0.0
    } else {
      variance
    }
  } else {
    match self.time_extrapolation_type_ {
      FlatVolatility => {
        let variance = self.variance_curve_.call(
          last_time,
          allow_extrapolation=true,
        )
        (if variance < 0.0 { 0.0 } else { variance }) / last_time * time
      }
      UseInterpolator => {
        let variance = self.variance_curve_.call(time, allow_extrapolation=true)
        if variance < 0.0 {
          0.0
        } else {
          variance
        }
      }
      LinearVariance => {
        @base.ql_require(
          self.times_.length() >= 2,
          "at least two times required for volatility extrapolation",
        )
        let t1 = self.times_[self.times_.length() - 2]
        let v1 = self.variance_curve_.call(t1, allow_extrapolation=true)
        let v2 = self.variance_curve_.call(last_time, allow_extrapolation=true)
        @base.ql_require(v2 >= v1, "variances must be non-decreasing")
        v1 + (time - t1) * (v2 - v1) / (last_time - t1)
      }
    }
  }
}

///|
/// K0001 uses a typed visitor callback for C++ acyclic visitor dispatch.
pub fn BlackVarianceCurve::accept(
  self : BlackVarianceCurve,
  visitor : @observe.Visitor[BlackVarianceCurve],
) -> Unit raise {
  (visitor.visit)(self)
}
