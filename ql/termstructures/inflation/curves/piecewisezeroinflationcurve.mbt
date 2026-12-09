// Ported from QuantLib v1.44 ql/termstructures/inflation/piecewisezeroinflationcurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Chris Kenyon
// Copyright (C) 2007, 2008 StatPro Italia srl
// Copyright (C) 2011 Ferdinando Ametrano

///|
pub struct PiecewiseZeroInflationCurve {
  priv curve : InterpolatedZeroInflationCurveBase
  priv mut helpers : Array[&@termstructures.BootstrapHelper]
  priv accuracy_ : Double
  priv interpolator : &@piecewise.BootstrapInterpolator
  priv base_date_func : (() -> @time.Date raise)?
  priv bootstrap : @piecewise.IterativeBootstrap
  priv lazy_base : @observe.LazyObjectBase
}

///|
/// Creates a fixed-reference-date zero inflation curve with an explicit base date.
pub fn PiecewiseZeroInflationCurve::new(
  reference_date : @time.Date,
  base_date : @time.Date,
  frequency : @time.Frequency,
  day_counter : @time.DayCounter,
  instruments : Array[&@termstructures.BootstrapHelper],
  seasonality? : &@inflation.Seasonality,
  accuracy? : Double,
  interpolator? : &@piecewise.BootstrapInterpolator,
  bootstrap? : @piecewise.IterativeBootstrap,
) -> PiecewiseZeroInflationCurve raise @base.QlError {
  PiecewiseZeroInflationCurve::attach(
    reference_date,
    base_date,
    None,
    frequency,
    day_counter,
    instruments,
    seasonality?,
    accuracy?,
    interpolator?,
    bootstrap?,
  )
}

///|
/// Creates a zero inflation curve whose base date is recomputed for each bootstrap.
pub fn PiecewiseZeroInflationCurve::with_base_date_function(
  reference_date : @time.Date,
  base_date_func : () -> @time.Date raise,
  frequency : @time.Frequency,
  day_counter : @time.DayCounter,
  instruments : Array[&@termstructures.BootstrapHelper],
  seasonality? : &@inflation.Seasonality,
  accuracy? : Double,
  interpolator? : &@piecewise.BootstrapInterpolator,
  bootstrap? : @piecewise.IterativeBootstrap,
) -> PiecewiseZeroInflationCurve raise @base.QlError {
  PiecewiseZeroInflationCurve::attach(
    reference_date,
    @base.null(),
    Some(base_date_func),
    frequency,
    day_counter,
    instruments,
    seasonality?,
    accuracy?,
    interpolator?,
    bootstrap?,
  )
}

///|
fn PiecewiseZeroInflationCurve::attach(
  reference_date : @time.Date,
  base_date : @time.Date,
  base_date_func : (() -> @time.Date raise)?,
  frequency : @time.Frequency,
  day_counter : @time.DayCounter,
  instruments : Array[&@termstructures.BootstrapHelper],
  seasonality? : &@inflation.Seasonality,
  accuracy? : Double,
  interpolator? : &@piecewise.BootstrapInterpolator,
  bootstrap? : @piecewise.IterativeBootstrap,
) -> PiecewiseZeroInflationCurve raise @base.QlError {
  let default_interpolator : &@piecewise.BootstrapInterpolator = @piecewise.StandardBootstrapInterpolator::Linear
  let interpolator = interpolator.unwrap_or(default_interpolator)
  let curve = InterpolatedZeroInflationCurveBase::new(
    reference_date,
    base_date,
    frequency,
    day_counter,
    seasonality?,
    interpolator=interpolator.factory(),
  )
  let bootstrap = match bootstrap {
    Some(value) => value.copy_configuration()
    None => @piecewise.IterativeBootstrap::new()
  }
  let self : PiecewiseZeroInflationCurve = {
    curve,
    helpers: instruments.copy(),
    accuracy_: accuracy.unwrap_or(1.0e-14),
    interpolator,
    base_date_func,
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
fn PiecewiseZeroInflationCurve::ensure_calculated(
  self : PiecewiseZeroInflationCurve,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
}

///|
pub fn PiecewiseZeroInflationCurve::base_date(
  self : PiecewiseZeroInflationCurve,
) -> @time.Date raise @base.QlError {
  if self.base_date_func is Some(_) {
    self.ensure_calculated()
  }
  @inflation.InflationTermStructure::base_date(InterpolatedZeroInflationCurve::{
    base_: self.curve,
  })
}

///|
pub fn PiecewiseZeroInflationCurve::max_date(
  self : PiecewiseZeroInflationCurve,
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
pub fn PiecewiseZeroInflationCurve::times(
  self : PiecewiseZeroInflationCurve,
) -> Array[Double] raise @base.QlError {
  self.ensure_calculated()
  @piecewise.BootstrapCurve::times(self)
}

///|
pub fn PiecewiseZeroInflationCurve::dates(
  self : PiecewiseZeroInflationCurve,
) -> Array[@time.Date] raise @base.QlError {
  self.ensure_calculated()
  @piecewise.BootstrapCurve::dates(self)
}

///|
pub fn PiecewiseZeroInflationCurve::data(
  self : PiecewiseZeroInflationCurve,
) -> Array[Double] raise @base.QlError {
  self.ensure_calculated()
  @piecewise.BootstrapCurve::data(self)
}

///|
pub fn PiecewiseZeroInflationCurve::rates(
  self : PiecewiseZeroInflationCurve,
) -> Array[Double] {
  @piecewise.BootstrapCurve::data(self)
}

///|
pub fn PiecewiseZeroInflationCurve::nodes(
  self : PiecewiseZeroInflationCurve,
) -> Array[(@time.Date, Double)] raise @base.QlError {
  self.ensure_calculated()
  let dates = self.curve.dates()
  let data = self.curve.curve_base().data()
  Array::makei(dates.length(), index => (dates[index], data[index]))
}

///|
pub fn PiecewiseZeroInflationCurve::update(
  self : PiecewiseZeroInflationCurve,
) -> Unit {
  @curvebase.TermStructure::base(self).update()
  self.lazy_base.update()
}

///|
pub impl @observe.Observable for PiecewiseZeroInflationCurve with fn node(self) {
  self.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseZeroInflationCurve with fn base(
  self,
) {
  self.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseZeroInflationCurve with fn perform_calculations(
  self,
) raise {
  match self.base_date_func {
    Some(base_date_func) =>
      self.curve.inflation_base().set_base_date(base_date_func())
    None => ()
  }
  self.bootstrap.calculate()
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseZeroInflationCurve with fn update(
  self,
) {
  PiecewiseZeroInflationCurve::update(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseZeroInflationCurve with fn base(
  self,
) {
  self.curve.inflation_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for PiecewiseZeroInflationCurve with fn max_date(
  self,
) {
  // K0059. C++ piecewisezeroinflationcurve.hpp:136 propagates lazy bootstrap errors.
  PiecewiseZeroInflationCurve::max_date(self) catch {
    error => abort(error.message())
  }
}

///|
pub impl @curvebase.TermStructure for PiecewiseZeroInflationCurve with fn max_time(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::time_from_reference(
    self,
    PiecewiseZeroInflationCurve::max_date(self),
  )
}

///|
pub impl @curvebase.TermStructure for PiecewiseZeroInflationCurve with fn publish_self(
  self,
) {
  @inflation.publish_inflation_term_structure(self)
  @inflation.publish_zero_inflation_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseZeroInflationCurve with fn update(
  self,
) {
  PiecewiseZeroInflationCurve::update(self)
}

///|
pub impl @inflation.InflationTermStructure for PiecewiseZeroInflationCurve with fn inflation_base(
  self,
) {
  self.curve.inflation_base()
}

///|
pub impl @inflation.InflationTermStructure for PiecewiseZeroInflationCurve with fn base_date(
  self,
) raise @base.QlError {
  PiecewiseZeroInflationCurve::base_date(self)
}

///|
pub impl @inflation.ZeroInflationTermStructure for PiecewiseZeroInflationCurve with fn zero_rate_impl(
  self,
  time,
) raise @base.QlError {
  self.ensure_calculated()
  self.curve.zero_rate_impl(time)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn instruments(
  self,
) {
  self.helpers.copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn set_instruments(
  self,
  instruments,
) {
  self.helpers = instruments.copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn dates(
  self,
) {
  self.curve.dates()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn set_dates(
  self,
  dates,
) {
  self.curve.set_dates(dates)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn times(
  self,
) {
  self.curve.curve_base().times().copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn set_times(
  self,
  times,
) {
  self.curve.curve_base().set_times(times.copy())
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn accuracy(
  self,
) {
  self.accuracy_
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn set_max_date(
  self,
  date,
) {
  self.curve.curve_base().set_max_date(date)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn data(
  self,
) {
  self.curve.curve_base().data().copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn set_data(
  self,
  data,
) {
  self.curve.curve_base().set_data(data.copy())
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn interpolation(
  self,
) {
  self.curve.curve_base().interpolation()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn set_interpolation(
  self,
  interpolation,
) {
  self.curve.curve_base().set_interpolation(interpolation)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn interpolator(
  self,
) {
  self.curve.curve_base().interpolator()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn interpolator_type(
  self,
) {
  self.interpolator
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn traits(
  _,
) {
  let traits : &@piecewise.BootstrapTraits = ZeroInflationTraits::new()
  traits
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn moving(
  self,
) {
  @curvebase.TermStructure::base(self).moving
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn register_helper(
  self,
  helper,
) raise @base.QlError {
  self.lazy_base
  .node()
  .register_with_observables(@observe.Observable::node(helper))
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn set_calculated(
  self,
  calculated,
) {
  self.lazy_base.set_calculated(calculated)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn transform_direct(
  self,
  value,
  index,
) {
  @piecewise.BootstrapCurve::traits(self).transform_direct(value, index, self)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn transform_inverse(
  self,
  value,
  index,
) {
  @piecewise.BootstrapCurve::traits(self).transform_inverse(value, index, self)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseZeroInflationCurve with fn global_guess(
  self,
  valid_data,
) {
  @piecewise.BootstrapCurve::traits(self).global_guess(self, valid_data)
}
