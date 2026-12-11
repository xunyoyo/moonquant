// Ported from QuantLib v1.44 ql/experimental/volatility/extendedblackvariancecurve.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/extendedblackvariancecurve.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Frank Hövermann

///|
pub struct ExtendedBlackVarianceCurve {
  priv base_ : @equityfx.BlackVolTermStructureBase
  priv max_date_ : @time.Date
  priv times_ : Array[Double]
  priv volatilities_ : Array[@observe.Handle[&@quotes.Quote]]
  priv variances_ : Array[Double]
  priv mut interpolation_ : @interpolations.Interpolation
  priv mut revision_ : UInt64
  priv force_monotone_variance_ : Bool
}

///|
pub fn ExtendedBlackVarianceCurve::new(
  reference_date : @time.Date,
  dates : Array[@time.Date],
  volatilities : Array[@observe.Handle[&@quotes.Quote]],
  day_counter : @time.DayCounter,
  force_monotone_variance~ : Bool = true,
) -> ExtendedBlackVarianceCurve raise @base.QlError {
  @base.ql_require(
    dates.length() == volatilities.length(),
    "size mismatch between dates and volatilities",
  )
  let times = extended_variance_times(reference_date, dates, day_counter)
  let variances = extendedblackvariancecurve_variances(
    times, volatilities, force_monotone_variance,
  )
  let base = @equityfx.BlackVolTermStructureBase::with_reference_date(
    reference_date,
    day_counter~,
  )
  let interpolation = @interpolations.LinearInterpolation::new(times, variances)
  let node = base.volatility_base().term_structure().node
  for quote in volatilities {
    node.register_with(@observe.Observable::node(quote))
  }
  {
    base_: base,
    max_date_: dates[dates.length() - 1],
    times_: times,
    volatilities_: volatilities.copy(),
    variances_: variances,
    interpolation_: interpolation,
    revision_: node.verify(),
    force_monotone_variance_: force_monotone_variance,
  }
}

///|
fn extendedblackvariancecurve_variances(
  times : Array[Double],
  quotes : Array[@observe.Handle[&@quotes.Quote]],
  force_monotone_variance : Bool,
) -> Array[Double] raise @base.QlError {
  let variances = Array::make(times.length(), 0.0)
  for j in 1..<times.length() {
    let sigma = quotes[j - 1].get().value()
    variances[j] = times[j] * sigma * sigma
    @base.ql_require(
      variances[j] >= variances[j - 1] || !force_monotone_variance,
      "variance must be non-decreasing",
    )
  }
  variances
}

///|
fn ExtendedBlackVarianceCurve::refresh(
  self : ExtendedBlackVarianceCurve,
  revision : UInt64,
) -> Unit raise @base.QlError {
  let variances = extendedblackvariancecurve_variances(
    self.times_,
    self.volatilities_,
    self.force_monotone_variance_,
  )
  for i, variance in variances {
    self.variances_[i] = variance
  }
  self.interpolation_.update()
  self.revision_ = revision
}

///|
pub fn ExtendedBlackVarianceCurve::update(
  self : ExtendedBlackVarianceCurve,
) -> Unit raise @base.QlError {
  let node = @observe.Observable::node(self)
  self.refresh(node.verify())
  node.touch()
  self.revision_ = node.verify()
}

///|
pub fn ExtendedBlackVarianceCurve::set_interpolation(
  self : ExtendedBlackVarianceCurve,
  factory : @interpolations.InterpolationFactory,
) -> Unit raise @base.QlError {
  let node = @observe.Observable::node(self)
  let revision = node.verify()
  if revision != self.revision_ {
    self.refresh(revision)
  }
  let interpolation = @interpolations.interpolate_without_update(
    factory,
    self.times_,
    self.variances_,
  )
  interpolation.update()
  self.interpolation_ = interpolation
  node.touch()
  self.revision_ = node.verify()
}

///|
pub fn ExtendedBlackVarianceCurve::day_counter(
  self : ExtendedBlackVarianceCurve,
) -> @time.DayCounter {
  self.base_.volatility_base().term_structure().day_counter()
}

///|
pub fn ExtendedBlackVarianceCurve::max_date(
  self : ExtendedBlackVarianceCurve,
) -> @time.Date {
  self.max_date_
}

///|
pub fn ExtendedBlackVarianceCurve::min_strike(
  _self : ExtendedBlackVarianceCurve,
) -> Double {
  @base.QL_MIN_REAL
}

///|
pub fn ExtendedBlackVarianceCurve::max_strike(
  _self : ExtendedBlackVarianceCurve,
) -> Double {
  @base.QL_MAX_REAL
}

///|
/// K0001 maps the acyclic visitor to a typed callback.
pub fn ExtendedBlackVarianceCurve::accept(
  self : ExtendedBlackVarianceCurve,
  visitor : @observe.Visitor[ExtendedBlackVarianceCurve],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @equityfx.BlackVolTermStructure for ExtendedBlackVarianceCurve with fn black_vol_base(
  self,
) {
  self.base_
}

///|
pub impl @equityfx.BlackVarianceTermStructure for ExtendedBlackVarianceCurve

///|
pub impl @observe.Observable for ExtendedBlackVarianceCurve with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for ExtendedBlackVarianceCurve with fn base(
  self,
) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for ExtendedBlackVarianceCurve with fn max_date(
  self,
) {
  ExtendedBlackVarianceCurve::max_date(self)
}

///|
pub impl @vol_base.VolatilityTermStructure for ExtendedBlackVarianceCurve with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @vol_base.VolatilityTermStructure for ExtendedBlackVarianceCurve with fn min_strike(
  self,
) {
  ExtendedBlackVarianceCurve::min_strike(self)
}

///|
pub impl @vol_base.VolatilityTermStructure for ExtendedBlackVarianceCurve with fn max_strike(
  self,
) {
  ExtendedBlackVarianceCurve::max_strike(self)
}

///|
pub impl @equityfx.BlackVolTermStructure for ExtendedBlackVarianceCurve with fn black_variance_impl(
  self,
  time,
  _,
) {
  let revision = @observe.Observable::node(self).verify()
  if revision != self.revision_ {
    self.refresh(revision)
  }
  let last_time = self.times_[self.times_.length() - 1]
  let query_time = if time <= last_time { time } else { last_time }
  let variance = self.interpolation_.call(query_time, allow_extrapolation=true)
  if time <= last_time {
    variance
  } else {
    variance * time / last_time
  }
}

///|
fn extended_variance_times(
  reference_date : @time.Date,
  dates : Array[@time.Date],
  day_counter : @time.DayCounter,
) -> Array[Double] raise @base.QlError {
  @base.ql_require(dates.length() > 0, "empty date vector")
  @base.ql_require(
    dates[0] > reference_date,
    "cannot have dates_[0] <= referenceDate",
  )
  let times = Array::make(dates.length() + 1, 0.0)
  for i, date in dates {
    let time = day_counter.year_fraction(reference_date, date)
    @base.ql_require(time > times[i], "dates must be sorted unique")
    times[i + 1] = time
  }
  times
}
