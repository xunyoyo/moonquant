// Ported from QuantLib v1.44 ql/termstructures/inflation/piecewiseyoyinflationcurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Chris Kenyon
// Copyright (C) 2007, 2008 StatPro Italia srl
// Copyright (C) 2011 Ferdinando Ametrano

///|
/// Piecewise year-on-year inflation curve bootstrapped from inflation helpers.
pub struct PiecewiseYoYInflationCurve {
  priv curve : InterpolatedYoYInflationCurveBase
  priv mut helpers : Array[&@termstructures.BootstrapHelper]
  priv accuracy_ : Double
  priv interpolator : &@piecewise.BootstrapInterpolator
  priv bootstrap : @piecewise.IterativeBootstrap
  priv lazy_base : @observe.LazyObjectBase
}

///|
/// Creates a fixed-reference-date YoY inflation curve.
pub fn PiecewiseYoYInflationCurve::new(
  reference_date : @time.Date,
  base_date : @time.Date,
  base_yoy_rate : Double,
  frequency : @time.Frequency,
  day_counter : @time.DayCounter,
  instruments : Array[&@termstructures.BootstrapHelper],
  seasonality? : &@inflation.Seasonality,
  accuracy? : Double,
  interpolator? : &@piecewise.BootstrapInterpolator,
  bootstrap? : @piecewise.IterativeBootstrap,
) -> PiecewiseYoYInflationCurve raise @base.QlError {
  let default_interpolator : &@piecewise.BootstrapInterpolator = @piecewise.StandardBootstrapInterpolator::Linear
  let interpolator = interpolator.unwrap_or(default_interpolator)
  let curve = InterpolatedYoYInflationCurveBase::new(
    reference_date,
    base_date,
    base_yoy_rate,
    frequency,
    day_counter,
    seasonality?,
    interpolator=interpolator.factory(),
  )
  let bootstrap = match bootstrap {
    Some(value) => value.copy_configuration()
    None => @piecewise.IterativeBootstrap::new()
  }
  let self : PiecewiseYoYInflationCurve = {
    curve,
    helpers: instruments.copy(),
    accuracy_: accuracy.unwrap_or(1.0e-12),
    interpolator,
    bootstrap,
    lazy_base: @observe.LazyObjectBase::new(),
  }
  self.lazy_base
  .node()
  .register_with(curve.inflation_base().term_structure().node)
  bootstrap.setup(self)
  self
}

///|
fn PiecewiseYoYInflationCurve::ensure_calculated(
  self : PiecewiseYoYInflationCurve,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
}

///|
pub fn PiecewiseYoYInflationCurve::max_date(
  self : PiecewiseYoYInflationCurve,
) -> @time.Date raise @base.QlError {
  self.ensure_calculated()
  let max_date = self.curve.curve_base().max_date()
  if @base.is_null(max_date) {
    let dates = self.curve.dates()
    match dates.last() {
      Some(date) => date
      None => @base.ql_fail("curve has no dates")
    }
  } else {
    max_date
  }
}

///|
pub fn PiecewiseYoYInflationCurve::times(
  self : PiecewiseYoYInflationCurve,
) -> Array[Double] raise @base.QlError {
  self.ensure_calculated()
  @piecewise.BootstrapCurve::times(self)
}

///|
pub fn PiecewiseYoYInflationCurve::dates(
  self : PiecewiseYoYInflationCurve,
) -> Array[@time.Date] raise @base.QlError {
  self.ensure_calculated()
  @piecewise.BootstrapCurve::dates(self)
}

///|
pub fn PiecewiseYoYInflationCurve::data(
  self : PiecewiseYoYInflationCurve,
) -> Array[Double] raise @base.QlError {
  self.ensure_calculated()
  @piecewise.BootstrapCurve::data(self)
}

///|
pub fn PiecewiseYoYInflationCurve::rates(
  self : PiecewiseYoYInflationCurve,
) -> Array[Double] {
  @piecewise.BootstrapCurve::data(self)
}

///|
pub fn PiecewiseYoYInflationCurve::nodes(
  self : PiecewiseYoYInflationCurve,
) -> Array[(@time.Date, Double)] raise @base.QlError {
  self.ensure_calculated()
  let dates = self.curve.dates()
  let data = self.curve.curve_base().data()
  Array::makei(dates.length(), index => (dates[index], data[index]))
}

///|
pub fn PiecewiseYoYInflationCurve::update(
  self : PiecewiseYoYInflationCurve,
) -> Unit {
  @curvebase.TermStructure::base(self).update()
  self.lazy_base.update()
}

///|
pub impl @observe.Observable for PiecewiseYoYInflationCurve with fn node(self) {
  self.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseYoYInflationCurve with fn base(
  self,
) {
  self.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseYoYInflationCurve with fn perform_calculations(
  self,
) raise {
  self.bootstrap.calculate()
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseYoYInflationCurve with fn update(
  self,
) {
  PiecewiseYoYInflationCurve::update(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseYoYInflationCurve with fn base(
  self,
) {
  self.curve.inflation_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for PiecewiseYoYInflationCurve with fn max_date(
  self,
) {
  // K0059. C++ piecewiseyoyinflationcurve.hpp:109 propagates lazy bootstrap errors.
  PiecewiseYoYInflationCurve::max_date(self) catch {
    error => abort(error.message())
  }
}

///|
pub impl @curvebase.TermStructure for PiecewiseYoYInflationCurve with fn max_time(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::time_from_reference(
    self,
    PiecewiseYoYInflationCurve::max_date(self),
  )
}

///|
pub impl @curvebase.TermStructure for PiecewiseYoYInflationCurve with fn publish_self(
  self,
) {
  @inflation.publish_inflation_term_structure(self)
  @inflation.publish_yoy_inflation_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseYoYInflationCurve with fn update(
  self,
) {
  PiecewiseYoYInflationCurve::update(self)
}

///|
pub impl @inflation.InflationTermStructure for PiecewiseYoYInflationCurve with fn inflation_base(
  self,
) {
  self.curve.inflation_base()
}

///|
pub impl @inflation.YoYInflationTermStructure for PiecewiseYoYInflationCurve with fn yoy_rate_impl(
  self,
  time,
) raise @base.QlError {
  self.ensure_calculated()
  self.curve.yoy_rate_impl(time)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn instruments(
  self,
) {
  self.helpers.copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn set_instruments(
  self,
  instruments,
) {
  self.helpers = instruments.copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn dates(
  self,
) {
  self.curve.dates()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn set_dates(
  self,
  dates,
) {
  self.curve.set_dates(dates)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn times(
  self,
) {
  self.curve.curve_base().times().copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn set_times(
  self,
  times,
) {
  self.curve.curve_base().set_times(times.copy())
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn accuracy(
  self,
) {
  self.accuracy_
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn set_max_date(
  self,
  date,
) {
  self.curve.curve_base().set_max_date(date)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn data(
  self,
) {
  self.curve.curve_base().data().copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn set_data(
  self,
  data,
) {
  self.curve.curve_base().set_data(data.copy())
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn interpolation(
  self,
) {
  self.curve.curve_base().interpolation()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn set_interpolation(
  self,
  interpolation,
) {
  self.curve.curve_base().set_interpolation(interpolation)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn interpolator(
  self,
) {
  self.curve.curve_base().interpolator()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn interpolator_type(
  self,
) {
  self.interpolator
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn traits(
  _,
) {
  let traits : &@piecewise.BootstrapTraits = YoYInflationTraits::new()
  traits
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn moving(
  self,
) {
  @curvebase.TermStructure::base(self).moving
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn register_helper(
  self,
  helper,
) raise @base.QlError {
  self.lazy_base
  .node()
  .register_with_observables(@observe.Observable::node(helper))
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn set_calculated(
  self,
  calculated,
) {
  self.lazy_base.set_calculated(calculated)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn transform_direct(
  self,
  value,
  index,
) {
  @piecewise.BootstrapCurve::traits(self).transform_direct(value, index, self)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn transform_inverse(
  self,
  value,
  index,
) {
  @piecewise.BootstrapCurve::traits(self).transform_inverse(value, index, self)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYInflationCurve with fn global_guess(
  self,
  valid_data,
) {
  @piecewise.BootstrapCurve::traits(self).global_guess(self, valid_data)
}
