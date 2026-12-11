// Ported from QuantLib v1.44 ql/experimental/inflation/piecewiseyoyoptionletvolatility.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon
// Copyright (C) 2011 Ferdinando Ametrano

///|
fn require_yoy_optionlet_surface(
  curve : &@curvebase.TermStructure,
) -> &@inflation_volatility.YoYOptionletVolatilitySurface raise @base.QlError {
  match @inflation_volatility.as_yoy_optionlet_volatility_surface(curve) {
    Some(surface) => surface
    None =>
      @base.ql_fail("bootstrap curve is not a YoY optionlet volatility surface")
  }
}

///|
pub fn YoYInflationVolatilityTraits::initial_value(
  _ : YoYInflationVolatilityTraits,
  surface : &@inflation_volatility.YoYOptionletVolatilitySurface,
) -> Double raise @base.QlError {
  surface.base_level()
}

///|
pub fn YoYInflationVolatilityTraits::initial_date(
  _ : YoYInflationVolatilityTraits,
  surface : &@inflation_volatility.YoYOptionletVolatilitySurface,
) -> @time.Date raise @base.QlError {
  surface.base_date()
}

///|
/// Traits for bootstrapping YoY inflation volatility curves.
pub struct YoYInflationVolatilityTraits(Unit)

///|
pub fn YoYInflationVolatilityTraits::new() -> YoYInflationVolatilityTraits {
  YoYInflationVolatilityTraits(())
}

///|
/// Bootstrap operations used by the piecewise YoY optionlet curve.
pub(open) trait YoYOptionletBootstrap {
  /// Create an unbound instance with this configuration for each curve.
  fn copy_configuration(Self) -> &YoYOptionletBootstrap raise @base.QlError
  fn setup(Self, &@piecewise.BootstrapCurve) -> Unit raise @base.QlError
  fn calculate(Self) -> Unit raise
}

///|
pub impl YoYOptionletBootstrap for @piecewise.IterativeBootstrap with fn copy_configuration(
  self,
) raise @base.QlError {
  self.copy_configuration()
}

///|
pub impl YoYOptionletBootstrap for @piecewise.IterativeBootstrap with fn setup(
  self,
  curve,
) raise @base.QlError {
  self.setup(curve)
}

///|
pub impl YoYOptionletBootstrap for @piecewise.IterativeBootstrap with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
/// Bootstrap surfaces must override TermStructure::publish_self so the
/// traits can recover their YoY surface interface from BootstrapCurve.
pub impl @piecewise.BootstrapTraits for YoYInflationVolatilityTraits with fn initial_date(
  self,
  curve,
) raise {
  self.initial_date(require_yoy_optionlet_surface(curve))
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationVolatilityTraits with fn initial_value(
  self,
  curve,
) {
  // The generic bootstrap slot is non-raising (K0059). The surface-level
  // method preserves the baseLevel() precondition as a checked error.
  self.initial_value(require_yoy_optionlet_surface(curve)) catch {
    error => abort(error.message())
  }
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationVolatilityTraits with fn guess(
  _,
  i,
  curve,
  valid_data,
  _,
) {
  if valid_data {
    curve.data()[i]
  } else if i == 1 {
    0.005
  } else {
    0.002
  }
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationVolatilityTraits with fn min_value_after(
  _,
  i,
  curve,
  _,
  _,
) {
  if curve.data()[i - 1] - 0.02 > 0.0 {
    curve.data()[i - 1] - 0.02
  } else {
    0.0
  }
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationVolatilityTraits with fn max_value_after(
  _,
  i,
  curve,
  _,
  _,
) {
  curve.data()[i - 1] + 0.02
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationVolatilityTraits with fn update_guess(
  _,
  data,
  level,
  i,
) {
  data[i] = level
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationVolatilityTraits with fn max_iterations(
  _,
) {
  25
}

///|
pub struct PiecewiseYoYOptionletVolatilityCurve {
  priv curve : InterpolatedYoYOptionletVolatilityCurveBase
  priv mut helpers : Array[&@termstructures.BootstrapHelper]
  priv accuracy_ : Double
  priv interpolator : &@piecewise.BootstrapInterpolator
  priv bootstrap : &YoYOptionletBootstrap
  priv traits_ : &@piecewise.BootstrapTraits
  priv lazy_base : @observe.LazyObjectBase
}

///|
pub fn PiecewiseYoYOptionletVolatilityCurve::new(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  lag : @time.Period,
  frequency : @time.Frequency,
  index_is_interpolated : Bool,
  min_strike : Double,
  max_strike : Double,
  base_volatility : Double,
  instruments : Array[&@termstructures.BootstrapHelper],
  accuracy? : Double,
  interpolator? : &@piecewise.BootstrapInterpolator,
  bootstrap? : &YoYOptionletBootstrap,
  traits? : &@piecewise.BootstrapTraits,
) -> PiecewiseYoYOptionletVolatilityCurve raise @base.QlError {
  let default_interpolator : &@piecewise.BootstrapInterpolator = @piecewise.StandardBootstrapInterpolator::Linear
  let interpolator = interpolator.unwrap_or(default_interpolator)
  let curve = InterpolatedYoYOptionletVolatilityCurveBase::with_base_volatility(
    settlement_days,
    calendar,
    business_day_convention,
    day_counter,
    lag,
    frequency,
    index_is_interpolated,
    min_strike,
    max_strike,
    base_volatility,
    interpolator=interpolator.factory(),
  )
  let bootstrap : &YoYOptionletBootstrap = match bootstrap {
    Some(configuration) => configuration.copy_configuration()
    None => @piecewise.IterativeBootstrap::new()
  }
  let default_traits : &@piecewise.BootstrapTraits = YoYInflationVolatilityTraits::new()
  let traits_ = traits.unwrap_or(default_traits)
  let self : PiecewiseYoYOptionletVolatilityCurve = {
    curve,
    helpers: instruments.copy(),
    accuracy_: accuracy.unwrap_or(1.0e-12),
    interpolator,
    bootstrap,
    traits_,
    lazy_base: @observe.LazyObjectBase::new(),
  }
  self.lazy_base
  .node()
  .register_with(curve.yoy_base_.volatility_base().term_structure().node)
  bootstrap.setup(self)
  self
}

///|
fn PiecewiseYoYOptionletVolatilityCurve::ensure_calculated(
  self : PiecewiseYoYOptionletVolatilityCurve,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
}

///|
pub fn PiecewiseYoYOptionletVolatilityCurve::baseDate(
  self : PiecewiseYoYOptionletVolatilityCurve,
) -> @time.Date raise @base.QlError {
  self.ensure_calculated()
  @inflation_volatility.YoYOptionletVolatilitySurface::base_date(self.curve)
}

///|
pub fn PiecewiseYoYOptionletVolatilityCurve::maxDate(
  self : PiecewiseYoYOptionletVolatilityCurve,
) -> @time.Date raise @base.QlError {
  self.ensure_calculated()
  self.curve.max_date_checked()
}

///|
pub fn PiecewiseYoYOptionletVolatilityCurve::times(
  self : PiecewiseYoYOptionletVolatilityCurve,
) -> Array[Double] raise @base.QlError {
  self.ensure_calculated()
  self.curve.times()
}

///|
pub fn PiecewiseYoYOptionletVolatilityCurve::dates(
  self : PiecewiseYoYOptionletVolatilityCurve,
) -> Array[@time.Date] raise @base.QlError {
  self.ensure_calculated()
  self.curve.dates()
}

///|
pub fn PiecewiseYoYOptionletVolatilityCurve::data(
  self : PiecewiseYoYOptionletVolatilityCurve,
) -> Array[Double] raise @base.QlError {
  self.ensure_calculated()
  self.curve.data()
}

///|
pub fn PiecewiseYoYOptionletVolatilityCurve::nodes(
  self : PiecewiseYoYOptionletVolatilityCurve,
) -> Array[(@time.Date, Double)] raise @base.QlError {
  self.ensure_calculated()
  self.curve.nodes()
}

///|
pub fn PiecewiseYoYOptionletVolatilityCurve::update(
  self : PiecewiseYoYOptionletVolatilityCurve,
) -> Unit {
  @curvebase.TermStructure::base(self).update()
  self.lazy_base.update()
}

///|
pub impl @observe.Observable for PiecewiseYoYOptionletVolatilityCurve with fn node(
  self,
) {
  self.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseYoYOptionletVolatilityCurve with fn base(
  self,
) {
  self.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseYoYOptionletVolatilityCurve with fn perform_calculations(
  self,
) raise {
  self.bootstrap.calculate()
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseYoYOptionletVolatilityCurve with fn update(
  self,
) {
  PiecewiseYoYOptionletVolatilityCurve::update(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseYoYOptionletVolatilityCurve with fn base(
  self,
) {
  self.curve.yoy_base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for PiecewiseYoYOptionletVolatilityCurve with fn max_date(
  self,
) {
  // K0059: the inherited max_date slot cannot propagate a bootstrap error.
  PiecewiseYoYOptionletVolatilityCurve::maxDate(self) catch {
    error => abort(error.message())
  }
}

///|
pub impl @curvebase.TermStructure for PiecewiseYoYOptionletVolatilityCurve with fn max_time(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::time_from_reference(self, self.maxDate())
}

///|
pub impl @curvebase.TermStructure for PiecewiseYoYOptionletVolatilityCurve with fn publish_self(
  self,
) {
  @inflation_volatility.publish_yoy_optionlet_volatility_surface(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedYoYOptionletVolatilityCurveBase with fn publish_self(
  self,
) {
  @inflation_volatility.publish_yoy_optionlet_volatility_surface(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseYoYOptionletVolatilityCurve with fn update(
  self,
) {
  PiecewiseYoYOptionletVolatilityCurve::update(self)
}

///|
pub impl @volatility.VolatilityTermStructure for PiecewiseYoYOptionletVolatilityCurve with fn volatility_base(
  self,
) {
  self.curve.yoy_base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for PiecewiseYoYOptionletVolatilityCurve with fn min_strike(
  self,
) {
  @volatility.VolatilityTermStructure::min_strike(self.curve)
}

///|
pub impl @volatility.VolatilityTermStructure for PiecewiseYoYOptionletVolatilityCurve with fn max_strike(
  self,
) {
  @volatility.VolatilityTermStructure::max_strike(self.curve)
}

///|
pub impl @inflation_volatility.YoYOptionletVolatilitySurface for PiecewiseYoYOptionletVolatilityCurve with fn yoy_base(
  self,
) {
  self.curve.yoy_base_
}

///|
pub impl @inflation_volatility.YoYOptionletVolatilitySurface for PiecewiseYoYOptionletVolatilityCurve with fn base_date(
  self,
) raise @base.QlError {
  PiecewiseYoYOptionletVolatilityCurve::baseDate(self)
}

///|
pub impl @inflation_volatility.YoYOptionletVolatilitySurface for PiecewiseYoYOptionletVolatilityCurve with fn volatility_impl(
  self,
  time,
  strike,
) raise @base.QlError {
  self.ensure_calculated()
  @inflation_volatility.YoYOptionletVolatilitySurface::volatility_impl(
    self.curve,
    time,
    strike,
  )
}

///|
pub impl InterpolatedYoYOptionletVolatilityCurve for PiecewiseYoYOptionletVolatilityCurve with fn curve_base(
  self,
) {
  self.curve
}

///|
pub impl InterpolatedYoYOptionletVolatilityCurve for PiecewiseYoYOptionletVolatilityCurve with fn times(
  self,
) raise @base.QlError {
  PiecewiseYoYOptionletVolatilityCurve::times(self)
}

///|
pub impl InterpolatedYoYOptionletVolatilityCurve for PiecewiseYoYOptionletVolatilityCurve with fn dates(
  self,
) raise @base.QlError {
  PiecewiseYoYOptionletVolatilityCurve::dates(self)
}

///|
pub impl InterpolatedYoYOptionletVolatilityCurve for PiecewiseYoYOptionletVolatilityCurve with fn data(
  self,
) raise @base.QlError {
  PiecewiseYoYOptionletVolatilityCurve::data(self)
}

///|
pub impl InterpolatedYoYOptionletVolatilityCurve for PiecewiseYoYOptionletVolatilityCurve with fn nodes(
  self,
) raise @base.QlError {
  PiecewiseYoYOptionletVolatilityCurve::nodes(self)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn instruments(
  self,
) {
  self.helpers.copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn set_instruments(
  self,
  instruments,
) {
  self.helpers = instruments.copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn dates(
  self,
) {
  self.curve.dates()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn set_dates(
  self,
  dates,
) {
  self.curve.set_dates(dates)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn times(
  self,
) {
  self.curve.times()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn set_times(
  self,
  times,
) {
  self.curve.set_times(times)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn accuracy(
  self,
) {
  self.accuracy_
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn set_max_date(
  self,
  date,
) {
  self.curve.curve_.set_max_date(date)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn data(
  self,
) {
  self.curve.data()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn set_data(
  self,
  data,
) {
  self.curve.set_data(data)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn interpolation(
  self,
) {
  self.curve.interpolation()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn set_interpolation(
  self,
  interpolation,
) {
  self.curve.set_interpolation(interpolation)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn interpolator(
  self,
) {
  self.curve.curve_.interpolator()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn interpolator_type(
  self,
) {
  self.interpolator
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn traits(
  self,
) {
  self.traits_
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn moving(
  self,
) {
  @curvebase.TermStructure::base(self).moving
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn register_helper(
  self,
  helper,
) raise @base.QlError {
  self.lazy_base
  .node()
  .register_with_observables(@observe.Observable::node(helper))
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn set_calculated(
  self,
  calculated,
) {
  self.lazy_base.set_calculated(calculated)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn transform_direct(
  self,
  value,
  index,
) {
  @piecewise.BootstrapCurve::traits(self).transform_direct(value, index, self)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn transform_inverse(
  self,
  value,
  index,
) {
  @piecewise.BootstrapCurve::traits(self).transform_inverse(value, index, self)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseYoYOptionletVolatilityCurve with fn global_guess(
  self,
  valid_data,
) {
  @piecewise.BootstrapCurve::traits(self).global_guess(self, valid_data)
}
