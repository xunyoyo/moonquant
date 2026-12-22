// Ported from QuantLib v1.44 ql/termstructures/credit/piecewisedefaultcurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2016 Jose Aparicio
// Copyright (C) 2008 Chris Kenyon
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2008 StatPro Italia srl

///|
/// Selects the interpolated base curve and bootstrap traits (D0237, K0061).
pub(all) enum DefaultCurveTraits {
  SurvivalProbability
  HazardRate
  DefaultDensity
}

///|
priv enum DefaultCurveBase {
  Survival(InterpolatedSurvivalProbabilityCurve)
  Hazard(InterpolatedHazardRateCurve)
  Density(InterpolatedDefaultDensityCurve)
}

///|
fn DefaultCurveBase::probability(
  self : DefaultCurveBase,
) -> &DefaultProbabilityTermStructure {
  match self {
    Survival(curve) => {
      let probability : &DefaultProbabilityTermStructure = curve
      probability
    }
    Hazard(curve) => {
      let probability : &DefaultProbabilityTermStructure = curve
      probability
    }
    Density(curve) => {
      let probability : &DefaultProbabilityTermStructure = curve
      probability
    }
  }
}

///|
fn DefaultCurveBase::interpolated(
  self : DefaultCurveBase,
) -> @termstructures.InterpolatedCurveBase {
  match self {
    Survival(curve) => curve.base_.curve_base()
    Hazard(curve) => curve.base_.curve_base()
    Density(curve) => curve.base_.curve_base()
  }
}

///|
fn DefaultCurveBase::dates(self : DefaultCurveBase) -> Array[@time.Date] {
  match self {
    Survival(curve) => curve.dates()
    Hazard(curve) => curve.dates()
    Density(curve) => curve.dates()
  }
}

///|
/// Piecewise default-probability term structure calibrated to credit helpers.
/// D0237 maps the template to three curve families and IterativeBootstrap.
/// LocalBootstrap and GlobalBootstrap are outside this mapping.
/// The affine-model overload (C++ lines 147–172) requires a separate curve family.
pub struct PiecewiseDefaultCurve {
  priv curve : DefaultCurveBase
  priv mut helpers : Array[DefaultProbabilityBootstrapHelper]
  priv interpolator : &@piecewise.BootstrapInterpolator
  priv bootstrap : @piecewise.IterativeBootstrap
  priv lazy_base : @observe.LazyObjectBase
}

///|
/// Constructs a curve with a fixed reference date.
/// Each curve owns a bootstrapper initialized from the supplied configuration.
pub fn PiecewiseDefaultCurve::new(
  reference_date : @time.Date,
  instruments : Array[DefaultProbabilityBootstrapHelper],
  day_counter : @time.DayCounter,
  traits~ : DefaultCurveTraits,
  interpolator~ : &@piecewise.BootstrapInterpolator,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  bootstrap? : @piecewise.IterativeBootstrap,
) -> PiecewiseDefaultCurve raise @base.QlError {
  let factory = interpolator.factory()
  let curve = match traits {
    SurvivalProbability => {
      let base_ = InterpolatedSurvivalProbabilityCurveBase::with_reference_date(
        reference_date,
        day_counter,
        jumps?,
        jump_dates?,
        interpolator=factory,
      )
      Survival({ base_, })
    }
    HazardRate => {
      let base_ = InterpolatedHazardRateCurveBase::with_reference_date(
        reference_date,
        day_counter,
        jumps?,
        jump_dates?,
        interpolator=factory,
      )
      Hazard({ base_, })
    }
    DefaultDensity => {
      let base_ = InterpolatedDefaultDensityCurveBase::with_reference_date(
        reference_date,
        day_counter,
        jumps?,
        jump_dates?,
        interpolator=factory,
      )
      Density({ base_, })
    }
  }
  PiecewiseDefaultCurve::attach(curve, instruments, interpolator, bootstrap)
}

///|
/// Constructs a curve whose reference date moves with the evaluation date.
/// Each curve owns a bootstrapper initialized from the supplied configuration.
pub fn PiecewiseDefaultCurve::new_with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  instruments : Array[DefaultProbabilityBootstrapHelper],
  day_counter : @time.DayCounter,
  traits~ : DefaultCurveTraits,
  interpolator~ : &@piecewise.BootstrapInterpolator,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  bootstrap? : @piecewise.IterativeBootstrap,
) -> PiecewiseDefaultCurve raise @base.QlError {
  let factory = interpolator.factory()
  let curve = match traits {
    SurvivalProbability => {
      let base_ = InterpolatedSurvivalProbabilityCurveBase::with_settlement_days(
        settlement_days,
        calendar,
        day_counter,
        jumps?,
        jump_dates?,
        interpolator=factory,
      )
      Survival({ base_, })
    }
    HazardRate => {
      let base_ = InterpolatedHazardRateCurveBase::with_settlement_days(
        settlement_days,
        calendar,
        day_counter,
        jumps?,
        jump_dates?,
        interpolator=factory,
      )
      Hazard({ base_, })
    }
    DefaultDensity => {
      let base_ = InterpolatedDefaultDensityCurveBase::with_settlement_days(
        settlement_days,
        calendar,
        day_counter,
        jumps?,
        jump_dates?,
        interpolator=factory,
      )
      Density({ base_, })
    }
  }
  PiecewiseDefaultCurve::attach(curve, instruments, interpolator, bootstrap)
}

///|
fn PiecewiseDefaultCurve::attach(
  curve : DefaultCurveBase,
  instruments : Array[DefaultProbabilityBootstrapHelper],
  interpolator : &@piecewise.BootstrapInterpolator,
  bootstrap : @piecewise.IterativeBootstrap?,
) -> PiecewiseDefaultCurve raise @base.QlError {
  let bootstrap = match bootstrap {
    Some(bootstrap) => bootstrap.copy_configuration()
    None => @piecewise.IterativeBootstrap::new()
  }
  let lazy_base = @observe.LazyObjectBase::new()
  // The base node already tracks Settings (when moving) and jump handles.
  lazy_base.node().register_with(@observe.Observable::node(curve.probability()))
  let self = {
    curve,
    helpers: instruments.copy(),
    interpolator,
    bootstrap,
    lazy_base,
  }
  bootstrap.setup(self)
  self
}

///|
fn PiecewiseDefaultCurve::ensure_calculated(
  self : PiecewiseDefaultCurve,
) -> Unit raise @base.QlError {
  // K0057. The helper may reenter through the same curve during a solve.
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
}

///|
/// Returns the calibrated curve's maximum date (K0059).
pub fn PiecewiseDefaultCurve::max_date(
  self : PiecewiseDefaultCurve,
) -> @time.Date raise @base.QlError {
  self.ensure_calculated()
  // IterativeBootstrap records the maximum of the live pillars and relevant dates.
  self.curve.interpolated().max_date()
}

///|
/// Returns a copy of the calibrated times (K0033).
pub fn PiecewiseDefaultCurve::times(
  self : PiecewiseDefaultCurve,
) -> Array[Double] raise @base.QlError {
  self.ensure_calculated()
  @piecewise.BootstrapCurve::times(self)
}

///|
/// Returns a copy of the calibrated dates (K0033).
pub fn PiecewiseDefaultCurve::dates(
  self : PiecewiseDefaultCurve,
) -> Array[@time.Date] raise @base.QlError {
  self.ensure_calculated()
  @piecewise.BootstrapCurve::dates(self)
}

///|
/// Returns a copy of the calibrated data (K0033).
pub fn PiecewiseDefaultCurve::data(
  self : PiecewiseDefaultCurve,
) -> Array[Double] raise @base.QlError {
  self.ensure_calculated()
  @piecewise.BootstrapCurve::data(self)
}

///|
/// Returns the calibrated dates paired with their node values.
pub fn PiecewiseDefaultCurve::nodes(
  self : PiecewiseDefaultCurve,
) -> Array[(@time.Date, Double)] raise @base.QlError {
  self.ensure_calculated()
  match self.curve {
    Survival(curve) => curve.nodes()
    Hazard(curve) => curve.nodes()
    Density(curve) => curve.nodes()
  }
}

///|
/// Invalidates the lazy curve and its moving reference date.
pub fn PiecewiseDefaultCurve::update(self : PiecewiseDefaultCurve) -> Unit {
  self.lazy_base.update()
  @curvebase.TermStructure::base(self).invalidate_reference_date()
}

///|
pub impl @observe.Observable for PiecewiseDefaultCurve with fn node(self) {
  self.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseDefaultCurve with fn base(
  self,
) {
  self.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseDefaultCurve with fn perform_calculations(
  self,
) raise {
  self.bootstrap.calculate()
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseDefaultCurve with fn update(
  self,
) {
  PiecewiseDefaultCurve::update(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseDefaultCurve with fn base(self) {
  @curvebase.TermStructure::base(self.curve.probability())
}

///|
pub impl @curvebase.TermStructure for PiecewiseDefaultCurve with fn max_date(
  self,
) {
  // C++ line 215 can propagate a bootstrap error. K0059 keeps the inherited
  // infallible slot and exposes the fallible operation on the concrete curve.
  PiecewiseDefaultCurve::max_date(self) catch {
    error => abort(error.message())
  }
}

///|
pub impl @curvebase.TermStructure for PiecewiseDefaultCurve with fn max_time(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::time_from_reference(
    self,
    PiecewiseDefaultCurve::max_date(self),
  )
}

///|
pub impl @curvebase.TermStructure for PiecewiseDefaultCurve with fn publish_self(
  self,
) {
  publish_default_probability_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseDefaultCurve with fn update(self) {
  PiecewiseDefaultCurve::update(self)
}

///|
pub impl DefaultProbabilityTermStructure for PiecewiseDefaultCurve with fn default_base(
  self,
) {
  DefaultProbabilityTermStructure::default_base(self.curve.probability())
}

///|
pub impl DefaultProbabilityTermStructure for PiecewiseDefaultCurve with fn curve_description(
  self,
) {
  match self.curve {
    Survival(curve) =>
      Some(
        DefaultCurveDescription::SurvivalProbabilityCurve(
          curve.base_.curve_base().interpolator().kind(),
          self.curve.dates(),
        ),
      )
    Hazard(curve) =>
      Some(
        DefaultCurveDescription::HazardRateCurve(
          curve.base_.curve_base().interpolator().kind(),
          self.curve.dates(),
        ),
      )
    Density(_) => None
  }
}

///|
pub impl DefaultProbabilityTermStructure for PiecewiseDefaultCurve with fn update(
  self,
) raise @base.QlError {
  PiecewiseDefaultCurve::update(self)
}

///|
pub impl DefaultProbabilityTermStructure for PiecewiseDefaultCurve with fn survival_probability_impl(
  self,
  time,
) raise @base.QlError {
  self.ensure_calculated()
  DefaultProbabilityTermStructure::survival_probability_impl(
    self.curve.probability(),
    time,
  )
}

///|
pub impl DefaultProbabilityTermStructure for PiecewiseDefaultCurve with fn default_density_impl(
  self,
  time,
) raise @base.QlError {
  self.ensure_calculated()
  DefaultProbabilityTermStructure::default_density_impl(
    self.curve.probability(),
    time,
  )
}

///|
pub impl DefaultProbabilityTermStructure for PiecewiseDefaultCurve with fn hazard_rate_impl(
  self,
  time,
) raise @base.QlError {
  self.ensure_calculated()
  DefaultProbabilityTermStructure::hazard_rate_impl(
    self.curve.probability(),
    time,
  )
}

// The bootstrap slots expose C++ protected state while the solver fills it.

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn instruments(
  self,
) {
  self.helpers.copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn set_instruments(
  self,
  instruments,
) {
  self.helpers = instruments.copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn dates(self) {
  self.curve.dates()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn set_dates(
  self,
  dates,
) {
  match self.curve {
    Survival(curve) => curve.base_.set_dates(dates)
    Hazard(curve) => curve.base_.set_dates(dates)
    Density(curve) => curve.base_.set_dates(dates)
  }
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn times(self) {
  self.curve.interpolated().times().copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn set_times(
  self,
  times,
) {
  self.curve.interpolated().set_times(times.copy())
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn accuracy(_) {
  1.0e-12
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn set_max_date(
  self,
  date,
) {
  self.curve.interpolated().set_max_date(date)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn data(self) {
  self.curve.interpolated().data().copy()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn set_data(
  self,
  data,
) {
  self.curve.interpolated().set_data(data.copy())
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn interpolation(
  self,
) {
  self.curve.interpolated().interpolation()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn set_interpolation(
  self,
  interpolation,
) {
  self.curve.interpolated().set_interpolation(interpolation)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn interpolator(
  self,
) {
  self.curve.interpolated().interpolator()
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn interpolator_type(
  self,
) {
  self.interpolator
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn traits(
  self,
) {
  match self.curve {
    Survival(_) => {
      let traits : &@piecewise.BootstrapTraits = SurvivalProbability::SurvivalProbability(
        (),
      )
      traits
    }
    Hazard(_) => {
      let traits : &@piecewise.BootstrapTraits = HazardRate::HazardRate(())
      traits
    }
    Density(_) => {
      let traits : &@piecewise.BootstrapTraits = DefaultDensity::DefaultDensity(
        (),
      )
      traits
    }
  }
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn moving(
  self,
) {
  @curvebase.TermStructure::base(self).moving
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn register_helper(
  self,
  helper,
) raise @base.QlError {
  self.lazy_base
  .node()
  .register_with_observables(@observe.Observable::node(helper))
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn set_calculated(
  self,
  calculated,
) {
  self.lazy_base.set_calculated(calculated)
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn transform_direct(
  _,
  x,
  _,
) {
  x
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn transform_inverse(
  _,
  x,
  _,
) {
  x
}

///|
pub impl @piecewise.BootstrapCurve for PiecewiseDefaultCurve with fn global_guess(
  _,
  _,
) {
  None
}
