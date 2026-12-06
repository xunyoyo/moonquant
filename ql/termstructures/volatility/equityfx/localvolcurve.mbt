// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/localvolcurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano

///|
/// Local volatility curve derived from a Black variance curve.
pub struct LocalVolCurve {
  priv base_ : @volatility.VolatilityTermStructureBase
  priv black_variance_curve_ : @observe.Handle[&BlackVarianceTermStructure]
  priv calendar_ : @time.Calendar
  priv day_counter_ : @time.DayCounter
  priv max_date_ : @time.Date
}

///|
pub fn LocalVolCurve::new(
  curve : @observe.Handle[&BlackVarianceTermStructure],
) -> LocalVolCurve raise @base.QlError {
  let black_variance_curve = curve.get()
  let calendar = @curvebase.TermStructure::calendar(black_variance_curve)
  let day_counter = @curvebase.TermStructure::day_counter(black_variance_curve)
  let max_date = @curvebase.TermStructure::max_date(black_variance_curve)
  let base = @volatility.VolatilityTermStructureBase::new(
    @volatility.VolatilityTermStructure::business_day_convention(
      black_variance_curve,
    ),
    day_counter~,
  )
  base.term_structure().node.register_with(@observe.Observable::node(curve))
  {
    base_: base,
    black_variance_curve_: curve,
    calendar_: calendar,
    day_counter_: day_counter,
    max_date_: max_date,
  }
}

///|
pub impl @observe.Observable for LocalVolCurve with fn node(self) {
  self.base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for LocalVolCurve with fn base(self) {
  self.base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for LocalVolCurve with fn reference_date(self) raise @base.QlError {
  @curvebase.TermStructure::reference_date(self.black_variance_curve_.get())
}

///|
pub impl @curvebase.TermStructure for LocalVolCurve with fn calendar(self) {
  let result = Ok(self.black_variance_curve_.get()) catch {
    error => Err(error)
  }
  match result {
    Ok(curve) => @curvebase.TermStructure::calendar(curve)
    Err(_) => self.calendar_
  }
}

///|
pub impl @curvebase.TermStructure for LocalVolCurve with fn day_counter(self) {
  let result = Ok(self.black_variance_curve_.get()) catch {
    error => Err(error)
  }
  match result {
    Ok(curve) => @curvebase.TermStructure::day_counter(curve)
    Err(_) => self.day_counter_
  }
}

///|
pub impl @curvebase.TermStructure for LocalVolCurve with fn max_date(self) {
  let result = Ok(self.black_variance_curve_.get()) catch {
    error => Err(error)
  }
  match result {
    Ok(curve) => @curvebase.TermStructure::max_date(curve)
    Err(_) => self.max_date_
  }
}

///|
pub impl @volatility.VolatilityTermStructure for LocalVolCurve with fn volatility_base(
  self,
) {
  self.base_
}

///|
pub impl @volatility.VolatilityTermStructure for LocalVolCurve with fn min_strike(
  _,
) {
  @base.QL_MIN_REAL
}

///|
pub impl @volatility.VolatilityTermStructure for LocalVolCurve with fn max_strike(
  _,
) {
  @base.QL_MAX_REAL
}

///|
pub impl LocalVolTermStructure for LocalVolCurve with fn local_vol_impl(
  self,
  time,
  strike,
) raise @base.QlError {
  let dt = 1.0 / 365.0
  let curve = self.black_variance_curve_.get()
  let variance1 = BlackVolTermStructure::black_variance_time(
    curve,
    time,
    strike,
    extrapolate=true,
  )
  let variance2 = BlackVolTermStructure::black_variance_time(
    curve,
    time + dt,
    strike,
    extrapolate=true,
  )
  let derivative = (variance2 - variance1) / dt
  derivative.sqrt()
}

///|
/// K0001 maps the C++ acyclic visitor to a typed visitor callback.
pub fn LocalVolCurve::accept(
  self : LocalVolCurve,
  visitor : @observe.Visitor[LocalVolCurve],
) -> Unit raise {
  (visitor.visit)(self)
}
