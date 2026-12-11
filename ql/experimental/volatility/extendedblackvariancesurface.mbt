// Ported from QuantLib v1.44 ql/experimental/volatility/extendedblackvariancesurface.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/extendedblackvariancesurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Frank Hövermann

///|
#derive(Eq)
pub(all) enum Extrapolation {
  ConstantExtrapolation
  InterpolatorDefaultExtrapolation
}

///|
pub struct ExtendedBlackVarianceSurface {
  priv base_ : @equityfx.BlackVolTermStructureBase
  priv max_date_ : @time.Date
  priv times_ : Array[Double]
  priv volatilities_ : Array[@observe.Handle[&@quotes.Quote]]
  priv variances_ : @linear_algebra.Matrix
  priv mut interpolation_ : @interpolations.Interpolation2D
  priv mut revision_ : UInt64
  priv strikes_ : Array[Double]
  priv lower_extrapolation_ : Extrapolation
  priv upper_extrapolation_ : Extrapolation
}

///|
pub fn ExtendedBlackVarianceSurface::new(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  dates : Array[@time.Date],
  strikes : Array[Double],
  volatilities : Array[@observe.Handle[&@quotes.Quote]],
  day_counter : @time.DayCounter,
  lower_extrapolation~ : Extrapolation = InterpolatorDefaultExtrapolation,
  upper_extrapolation~ : Extrapolation = InterpolatorDefaultExtrapolation,
) -> ExtendedBlackVarianceSurface raise @base.QlError {
  @base.ql_require(
    dates.length() * strikes.length() == volatilities.length(),
    "size mismatch between dates and strikes and volatilities",
  )
  let times = extended_variance_times(reference_date, dates, day_counter)
  let strikes = strikes.copy()
  let variances = extendedblackvariancesurface_variances(
    times, volatilities, strikes,
  )
  let base = @equityfx.BlackVolTermStructureBase::with_reference_date(
    reference_date,
    calendar~,
    day_counter~,
  )
  let interpolation = @interpolations.BilinearInterpolation::new(
    times, strikes, variances,
  )
  let node = base.volatility_base().term_structure().node
  for quote in volatilities {
    node.register_with(@observe.Observable::node(quote))
  }
  {
    base_: base,
    max_date_: dates[dates.length() - 1],
    times_: times,
    volatilities_: volatilities,
    variances_: variances,
    interpolation_: interpolation,
    revision_: node.verify(),
    strikes_: strikes,
    lower_extrapolation_: lower_extrapolation,
    upper_extrapolation_: upper_extrapolation,
  }
}

///|
fn extendedblackvariancesurface_variances(
  times : Array[Double],
  quotes : Array[@observe.Handle[&@quotes.Quote]],
  strikes : Array[Double],
) -> @linear_algebra.Matrix raise @base.QlError {
  let dates = times.length() - 1
  let variances = @linear_algebra.Matrix::new(strikes.length(), times.length())
  for j in 1..<times.length() {
    for i in 0..<strikes.length() {
      let sigma = quotes[i * dates + j - 1].get().value()
      let variance = times[j] * sigma * sigma
      @base.ql_require(
        variance >= variances[(i, j - 1)],
        "variance must be non-decreasing",
      )
      variances[(i, j)] = variance
    }
  }
  variances
}

///|
fn ExtendedBlackVarianceSurface::refresh(
  self : ExtendedBlackVarianceSurface,
  revision : UInt64,
) -> Unit raise @base.QlError {
  let variances = extendedblackvariancesurface_variances(
    self.times_,
    self.volatilities_,
    self.strikes_,
  )
  for i in 0..<variances.rows() {
    for j in 0..<variances.columns() {
      self.variances_[(i, j)] = variances[(i, j)]
    }
  }
  @base.ql_wrap(() => self.interpolation_.update())
  self.revision_ = revision
}

///|
pub fn ExtendedBlackVarianceSurface::update(
  self : ExtendedBlackVarianceSurface,
) -> Unit raise @base.QlError {
  let node = @observe.Observable::node(self)
  self.refresh(node.verify())
  node.touch()
  self.revision_ = node.verify()
}

///|
pub fn ExtendedBlackVarianceSurface::set_interpolation(
  self : ExtendedBlackVarianceSurface,
  factory : (Array[Double], Array[Double], @linear_algebra.Matrix) -> @interpolations.Interpolation2D raise,
) -> Unit raise @base.QlError {
  let node = @observe.Observable::node(self)
  let revision = node.verify()
  if revision != self.revision_ {
    self.refresh(revision)
  }
  let interpolation = @base.ql_wrap(() => {
    factory(self.times_, self.strikes_, self.variances_)
  })
  @base.ql_wrap(() => interpolation.update())
  self.interpolation_ = interpolation
  node.touch()
  self.revision_ = node.verify()
}

///|
pub fn ExtendedBlackVarianceSurface::day_counter(
  self : ExtendedBlackVarianceSurface,
) -> @time.DayCounter {
  self.base_.volatility_base().term_structure().day_counter()
}

///|
pub fn ExtendedBlackVarianceSurface::max_date(
  self : ExtendedBlackVarianceSurface,
) -> @time.Date {
  self.max_date_
}

///|
pub fn ExtendedBlackVarianceSurface::min_strike(
  self : ExtendedBlackVarianceSurface,
) -> Double {
  self.strikes_[0]
}

///|
pub fn ExtendedBlackVarianceSurface::max_strike(
  self : ExtendedBlackVarianceSurface,
) -> Double {
  self.strikes_[self.strikes_.length() - 1]
}

///|
/// K0001 maps the acyclic visitor to a typed callback.
pub fn ExtendedBlackVarianceSurface::accept(
  self : ExtendedBlackVarianceSurface,
  visitor : @observe.Visitor[ExtendedBlackVarianceSurface],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @equityfx.BlackVolTermStructure for ExtendedBlackVarianceSurface with fn black_vol_base(
  self,
) {
  self.base_
}

///|
pub impl @equityfx.BlackVarianceTermStructure for ExtendedBlackVarianceSurface

///|
pub impl @observe.Observable for ExtendedBlackVarianceSurface with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for ExtendedBlackVarianceSurface with fn base(
  self,
) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for ExtendedBlackVarianceSurface with fn max_date(
  self,
) {
  ExtendedBlackVarianceSurface::max_date(self)
}

///|
pub impl @vol_base.VolatilityTermStructure for ExtendedBlackVarianceSurface with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @vol_base.VolatilityTermStructure for ExtendedBlackVarianceSurface with fn min_strike(
  self,
) {
  ExtendedBlackVarianceSurface::min_strike(self)
}

///|
pub impl @vol_base.VolatilityTermStructure for ExtendedBlackVarianceSurface with fn max_strike(
  self,
) {
  ExtendedBlackVarianceSurface::max_strike(self)
}

///|
pub impl @equityfx.BlackVolTermStructure for ExtendedBlackVarianceSurface with fn black_variance_impl(
  self,
  time,
  strike,
) {
  if time == 0.0 {
    return 0.0
  }
  let strike = if strike < self.min_strike() &&
    self.lower_extrapolation_ == ConstantExtrapolation {
    self.min_strike()
  } else if strike > self.max_strike() &&
    self.upper_extrapolation_ == ConstantExtrapolation {
    self.max_strike()
  } else {
    strike
  }
  let revision = @observe.Observable::node(self).verify()
  if revision != self.revision_ {
    self.refresh(revision)
  }
  let last_time = self.times_[self.times_.length() - 1]
  let query_time = if time <= last_time { time } else { last_time }
  let variance = @base.ql_wrap(() => {
    self.interpolation_.call(query_time, strike, allow_extrapolation=true)
  })
  if time <= last_time {
    variance
  } else {
    variance * time / last_time
  }
}
