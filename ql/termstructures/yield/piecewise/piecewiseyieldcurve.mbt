// Ported from QuantLib v1.44 ql/termstructures/yield/piecewiseyieldcurve.hpp.
// Ported from QuantLib v1.44 ql/termstructures/yield/piecewisespreadyieldcurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006, 2007, 2008 StatPro Italia srl
// Copyright (C) 2007, 2008, 2009 Ferdinando Ametrano
// Copyright (C) 2007 Chris Kenyon

///|
/// Selects the yield-curve traits used by a piecewise curve (K0061).
pub(all) enum PiecewiseYieldCurveTraits {
  Discount
  ZeroYield
  ForwardRate
  SimpleZeroYield
}

///|
priv enum PiecewiseYieldCurveBase {
  DiscountCurve(@yield.InterpolatedDiscountCurveBase)
  ZeroCurve(@yield.InterpolatedZeroCurveBase)
  ForwardCurve(@yield.InterpolatedForwardCurveBase)
  SimpleZeroCurve(@yield.InterpolatedSimpleZeroCurveBase)
  SpreadCurve(@yield.InterpolatedSpreadDiscountCurveBase)
}

///|
priv enum PiecewiseYieldCurveBootstrap {
  Iterative(IterativeBootstrap)
  Global(GlobalBootstrap)
  Local(
    @termstructures.LocalBootstrap,
    &@termstructures.LocalBootstrapInterpolator,
  )
}

///|
fn PiecewiseYieldCurveBootstrap::setup(
  self : PiecewiseYieldCurveBootstrap,
  curve : PiecewiseYieldCurve,
) -> Unit raise @base.QlError {
  match self {
    Iterative(bootstrap) => bootstrap.setup(curve)
    Global(bootstrap) => bootstrap.setup(curve)
    Local(bootstrap, _) => bootstrap.setup(curve)
  }
}

///|
fn PiecewiseYieldCurveBootstrap::calculate(
  self : PiecewiseYieldCurveBootstrap,
) -> Unit raise {
  match self {
    Iterative(bootstrap) => bootstrap.calculate()
    Global(bootstrap) => bootstrap.calculate()
    Local(bootstrap, _) => bootstrap.calculate()
  }
}

///|
fn PiecewiseYieldCurveBootstrap::contributor(
  self : PiecewiseYieldCurveBootstrap,
) -> &MultiCurveBootstrapContributor? {
  match self {
    Iterative(_) => None
    Global(bootstrap) => {
      let contributor : &MultiCurveBootstrapContributor = bootstrap
      Some(contributor)
    }
    Local(_, _) => None
  }
}

///|
fn PiecewiseYieldCurveBase::interpolated(
  self : PiecewiseYieldCurveBase,
) -> @termstructures.InterpolatedCurveBase {
  match self {
    DiscountCurve(curve) => curve.curve_base()
    ZeroCurve(curve) => curve.curve_base()
    ForwardCurve(curve) => curve.curve_base()
    SimpleZeroCurve(curve) => curve.curve_base()
    SpreadCurve(curve) => curve.curve_base()
  }
}

///|
fn PiecewiseYieldCurveBase::term_structure(
  self : PiecewiseYieldCurveBase,
) -> @curvebase.TermStructureBase {
  self.yield_base().term_structure()
}

///|
fn PiecewiseYieldCurveBase::yield_base(
  self : PiecewiseYieldCurveBase,
) -> @yield.YieldTermStructureBase {
  match self {
    DiscountCurve(curve) => curve.yield_base()
    ZeroCurve(curve) => curve.zero_base().yield_base()
    ForwardCurve(curve) => curve.zero_base().yield_base()
    SimpleZeroCurve(curve) => curve.yield_base()
    SpreadCurve(curve) => curve.yield_base()
  }
}

///|
fn PiecewiseYieldCurveBase::dates(
  self : PiecewiseYieldCurveBase,
) -> Array[@time.Date] {
  match self {
    DiscountCurve(curve) => curve.dates()
    ZeroCurve(curve) => curve.dates()
    ForwardCurve(curve) => curve.dates()
    SimpleZeroCurve(curve) => curve.dates()
    SpreadCurve(curve) => curve.dates()
  }
}

///|
fn PiecewiseYieldCurveBase::set_dates(
  self : PiecewiseYieldCurveBase,
  dates : Array[@time.Date],
) -> Unit {
  match self {
    DiscountCurve(curve) => curve.set_dates(dates)
    ZeroCurve(curve) => curve.set_dates(dates)
    ForwardCurve(curve) => curve.set_dates(dates)
    SimpleZeroCurve(curve) => curve.set_dates(dates)
    SpreadCurve(curve) => curve.set_dates(dates)
  }
}

///|
fn PiecewiseYieldCurveBase::discount_impl(
  self : PiecewiseYieldCurveBase,
  time : Double,
) -> Double raise @base.QlError {
  match self {
    DiscountCurve(curve) => curve.discount_impl(time)
    SpreadCurve(curve) => curve.discount_impl(time)
    ZeroCurve(curve) =>
      if time == 0.0 {
        1.0
      } else {
        @math.exp(-curve.zero_yield_impl(time) * time)
      }
    ForwardCurve(curve) =>
      if time == 0.0 {
        1.0
      } else {
        @math.exp(-curve.zero_yield_impl(time) * time)
      }
    SimpleZeroCurve(curve) =>
      if time == 0.0 {
        1.0
      } else {
        curve.discount_impl(time)
      }
  }
}

///|
fn PiecewiseYieldCurveBase::with_reference_date(
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
  traits : PiecewiseYieldCurveTraits,
  factory : @interpolations.InterpolationFactory,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> PiecewiseYieldCurveBase raise @base.QlError {
  match traits {
    Discount =>
      DiscountCurve(
        @yield.InterpolatedDiscountCurveBase::with_reference_date(
          reference_date,
          day_counter,
          jumps?,
          jump_dates?,
          interpolator=factory,
        ),
      )
    ZeroYield =>
      ZeroCurve(
        @yield.InterpolatedZeroCurveBase::with_reference_date(
          reference_date,
          day_counter,
          jumps?,
          jump_dates?,
          interpolator=factory,
        ),
      )
    ForwardRate =>
      ForwardCurve(
        @yield.InterpolatedForwardCurveBase::with_reference_date(
          reference_date,
          day_counter,
          jumps?,
          jump_dates?,
          interpolator=factory,
        ),
      )
    SimpleZeroYield =>
      SimpleZeroCurve(
        @yield.InterpolatedSimpleZeroCurveBase::with_reference_date(
          reference_date,
          day_counter,
          jumps?,
          jump_dates?,
          interpolator=factory,
        ),
      )
  }
}

///|
fn PiecewiseYieldCurveBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  traits : PiecewiseYieldCurveTraits,
  factory : @interpolations.InterpolationFactory,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> PiecewiseYieldCurveBase raise @base.QlError {
  match traits {
    Discount =>
      DiscountCurve(
        @yield.InterpolatedDiscountCurveBase::with_settlement_days(
          settlement_days,
          calendar,
          day_counter,
          jumps?,
          jump_dates?,
          interpolator=factory,
        ),
      )
    ZeroYield =>
      ZeroCurve(
        @yield.InterpolatedZeroCurveBase::with_settlement_days(
          settlement_days,
          calendar,
          day_counter,
          jumps?,
          jump_dates?,
          interpolator=factory,
        ),
      )
    ForwardRate =>
      ForwardCurve(
        @yield.InterpolatedForwardCurveBase::with_settlement_days(
          settlement_days,
          calendar,
          day_counter,
          jumps?,
          jump_dates?,
          interpolator=factory,
        ),
      )
    SimpleZeroYield =>
      SimpleZeroCurve(
        @yield.InterpolatedSimpleZeroCurveBase::with_settlement_days(
          settlement_days,
          calendar,
          day_counter,
          jumps?,
          jump_dates?,
          interpolator=factory,
        ),
      )
  }
}

///|
/// Piecewise-interpolated yield term structure bootstrapped from rate helpers.
/// Curve traits and interpolators follow K0061. IterativeBootstrap is the
/// default, and D0261 adds GlobalBootstrap for joint calibration.
pub struct PiecewiseYieldCurve {
  priv curve : PiecewiseYieldCurveBase
  priv mut helpers : Array[&@termstructures.BootstrapHelper]
  priv interpolator : &BootstrapInterpolator
  priv bootstrap : PiecewiseYieldCurveBootstrap
  priv lazy_base : @observe.LazyObjectBase
}

///|
/// Constructs a piecewise curve with a fixed reference date.
pub fn PiecewiseYieldCurve::new(
  reference_date : @time.Date,
  instruments : Array[&@termstructures.BootstrapHelper],
  day_counter : @time.DayCounter,
  traits~ : PiecewiseYieldCurveTraits,
  interpolator~ : &BootstrapInterpolator,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  bootstrap? : IterativeBootstrap,
) -> PiecewiseYieldCurve raise @base.QlError {
  let curve = PiecewiseYieldCurveBase::with_reference_date(
    reference_date,
    day_counter,
    traits,
    interpolator.factory(),
    jumps?,
    jump_dates?,
  )
  let bootstrap = match bootstrap {
    Some(bootstrap) => Iterative(bootstrap.copy_configuration())
    None => Iterative(IterativeBootstrap::new())
  }
  PiecewiseYieldCurve::attach(curve, instruments, interpolator, bootstrap)
}

///|
/// Constructs a fixed-reference-date curve using a global bootstrap.
pub fn PiecewiseYieldCurve::new_with_global_bootstrap(
  reference_date : @time.Date,
  instruments : Array[&@termstructures.BootstrapHelper],
  day_counter : @time.DayCounter,
  traits~ : PiecewiseYieldCurveTraits,
  interpolator~ : &BootstrapInterpolator,
  bootstrap~ : GlobalBootstrap,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> PiecewiseYieldCurve raise @base.QlError {
  let curve = PiecewiseYieldCurveBase::with_reference_date(
    reference_date,
    day_counter,
    traits,
    interpolator.factory(),
    jumps?,
    jump_dates?,
  )
  PiecewiseYieldCurve::attach(
    curve,
    instruments,
    interpolator,
    Global(bootstrap.copy_configuration()),
  )
}

///|
/// Constructs a fixed-reference-date curve using a local bootstrap.
pub fn PiecewiseYieldCurve::new_with_local_bootstrap(
  reference_date : @time.Date,
  instruments : Array[&@termstructures.BootstrapHelper],
  day_counter : @time.DayCounter,
  traits~ : PiecewiseYieldCurveTraits,
  interpolator~ : @interpolations.ConvexMonotone,
  bootstrap~ : @termstructures.LocalBootstrap,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> PiecewiseYieldCurve raise @base.QlError {
  let bootstrap_interpolator = StandardBootstrapInterpolator::ConvexMonotone(
    interpolator,
  )
  let bootstrap_interpolator_ref : &BootstrapInterpolator = bootstrap_interpolator
  let local_interpolator : &@termstructures.LocalBootstrapInterpolator = interpolator
  let curve = PiecewiseYieldCurveBase::with_reference_date(
    reference_date,
    day_counter,
    traits,
    BootstrapInterpolator::factory(bootstrap_interpolator_ref),
    jumps?,
    jump_dates?,
  )
  PiecewiseYieldCurve::attach(
    curve,
    instruments,
    bootstrap_interpolator_ref,
    Local(bootstrap, local_interpolator),
  )
}

///|
/// Constructs a piecewise curve with a moving reference date.
pub fn PiecewiseYieldCurve::new_with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  instruments : Array[&@termstructures.BootstrapHelper],
  day_counter : @time.DayCounter,
  traits~ : PiecewiseYieldCurveTraits,
  interpolator~ : &BootstrapInterpolator,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  bootstrap? : IterativeBootstrap,
) -> PiecewiseYieldCurve raise @base.QlError {
  let curve = PiecewiseYieldCurveBase::with_settlement_days(
    settlement_days,
    calendar,
    day_counter,
    traits,
    interpolator.factory(),
    jumps?,
    jump_dates?,
  )
  let bootstrap = match bootstrap {
    Some(bootstrap) => Iterative(bootstrap.copy_configuration())
    None => Iterative(IterativeBootstrap::new())
  }
  PiecewiseYieldCurve::attach(curve, instruments, interpolator, bootstrap)
}

///|
/// Constructs a moving-reference-date curve using a global bootstrap.
pub fn PiecewiseYieldCurve::new_with_settlement_days_global_bootstrap(
  settlement_days : Int32,
  calendar : @time.Calendar,
  instruments : Array[&@termstructures.BootstrapHelper],
  day_counter : @time.DayCounter,
  traits~ : PiecewiseYieldCurveTraits,
  interpolator~ : &BootstrapInterpolator,
  bootstrap~ : GlobalBootstrap,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> PiecewiseYieldCurve raise @base.QlError {
  let curve = PiecewiseYieldCurveBase::with_settlement_days(
    settlement_days,
    calendar,
    day_counter,
    traits,
    interpolator.factory(),
    jumps?,
    jump_dates?,
  )
  PiecewiseYieldCurve::attach(
    curve,
    instruments,
    interpolator,
    Global(bootstrap.copy_configuration()),
  )
}

///|
fn PiecewiseYieldCurve::attach(
  curve : PiecewiseYieldCurveBase,
  instruments : Array[&@termstructures.BootstrapHelper],
  interpolator : &BootstrapInterpolator,
  bootstrap : PiecewiseYieldCurveBootstrap,
) -> PiecewiseYieldCurve raise @base.QlError {
  let lazy_base = @observe.LazyObjectBase::new()
  lazy_base.node().register_with_observables(curve.term_structure().node)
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
fn PiecewiseYieldCurve::ensure_calculated(
  self : PiecewiseYieldCurve,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
}

///|
/// Returns the maximum date after bootstrapping.
pub fn PiecewiseYieldCurve::max_date(
  self : PiecewiseYieldCurve,
) -> @time.Date raise @base.QlError {
  self.ensure_calculated()
  match self.curve {
    SpreadCurve(curve) => curve.max_date_checked()
    _ => self.curve.interpolated().max_date()
  }
}

///|
/// Returns a copy of the calibrated times (K0033).
pub fn PiecewiseYieldCurve::times(
  self : PiecewiseYieldCurve,
) -> Array[Double] raise @base.QlError {
  self.ensure_calculated()
  BootstrapCurve::times(self)
}

///|
/// Returns a copy of the calibrated dates (K0033).
pub fn PiecewiseYieldCurve::dates(
  self : PiecewiseYieldCurve,
) -> Array[@time.Date] raise @base.QlError {
  self.ensure_calculated()
  BootstrapCurve::dates(self)
}

///|
/// Returns a copy of the calibrated data (K0033).
pub fn PiecewiseYieldCurve::data(
  self : PiecewiseYieldCurve,
) -> Array[Double] raise @base.QlError {
  self.ensure_calculated()
  BootstrapCurve::data(self)
}

///|
/// Returns the calibrated dates paired with their node values.
pub fn PiecewiseYieldCurve::nodes(
  self : PiecewiseYieldCurve,
) -> Array[(@time.Date, Double)] raise @base.QlError {
  self.ensure_calculated()
  let dates = self.curve.dates()
  let data = self.curve.interpolated().data()
  let nodes : Array[(@time.Date, Double)] = []
  for index in 0..<dates.length() {
    nodes.push((dates[index], data[index]))
  }
  nodes
}

///|
/// Invalidates the lazy curve and its moving reference date.
pub fn PiecewiseYieldCurve::update(self : PiecewiseYieldCurve) -> Unit {
  self.lazy_base.update()
  @curvebase.TermStructure::base(self).invalidate_reference_date()
}

///|
pub fn PiecewiseYieldCurve::multi_curve_bootstrap_contributor(
  self : PiecewiseYieldCurve,
) -> &MultiCurveBootstrapContributor? {
  self.bootstrap.contributor()
}

///|
pub impl MultiCurveBootstrapProvider for PiecewiseYieldCurve with fn multi_curve_bootstrap_contributor(
  self,
) {
  PiecewiseYieldCurve::multi_curve_bootstrap_contributor(self)
}

///|
pub impl @observe.Observable for PiecewiseYieldCurve with fn node(self) {
  self.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseYieldCurve with fn base(self) {
  self.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseYieldCurve with fn perform_calculations(
  self,
) raise {
  self.bootstrap.calculate()
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseYieldCurve with fn update(
  self,
) {
  PiecewiseYieldCurve::update(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseYieldCurve with fn base(self) {
  self.curve.term_structure()
}

///|
pub impl @curvebase.TermStructure for PiecewiseYieldCurve with fn reference_date(
  self,
) raise @base.QlError {
  match self.curve {
    SpreadCurve(curve) =>
      @curvebase.TermStructure::reference_date(
        curve.derived_base().original_curve().get(),
      )
    _ => self.curve.term_structure().reference_date(self)
  }
}

///|
pub impl @curvebase.TermStructure for PiecewiseYieldCurve with fn day_counter(
  self,
) {
  match self.curve {
    SpreadCurve(curve) =>
      @curvebase.TermStructure::day_counter(
        curve.derived_base().original_curve().get(),
      ) catch {
        _ => self.curve.term_structure().day_counter()
      }
    _ => self.curve.term_structure().day_counter()
  }
}

///|
pub impl @curvebase.TermStructure for PiecewiseYieldCurve with fn calendar(self) {
  match self.curve {
    SpreadCurve(curve) =>
      @curvebase.TermStructure::calendar(
        curve.derived_base().original_curve().get(),
      ) catch {
        _ => self.curve.term_structure().calendar()
      }
    _ => self.curve.term_structure().calendar()
  }
}

///|
pub impl @curvebase.TermStructure for PiecewiseYieldCurve with fn settlement_days(
  self,
) raise @base.QlError {
  match self.curve {
    SpreadCurve(curve) =>
      @curvebase.TermStructure::settlement_days(
        curve.derived_base().original_curve().get(),
      )
    _ => self.curve.term_structure().settlement_days()
  }
}

///|
pub impl @curvebase.TermStructure for PiecewiseYieldCurve with fn max_date(self) {
  PiecewiseYieldCurve::max_date(self) catch {
    error => abort(error.message())
  }
}

///|
pub impl @curvebase.TermStructure for PiecewiseYieldCurve with fn max_time(self) raise @base.QlError {
  @curvebase.TermStructure::time_from_reference(
    self,
    PiecewiseYieldCurve::max_date(self),
  )
}

///|
pub impl @curvebase.TermStructure for PiecewiseYieldCurve with fn publish_self(
  self,
) {
  @yield.publish_yield_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseYieldCurve with fn update(self) {
  PiecewiseYieldCurve::update(self)
}

///|
pub impl @yield.YieldTermStructure for PiecewiseYieldCurve with fn yield_base(
  self,
) {
  self.curve.yield_base()
}

///|
pub impl @yield.YieldTermStructure for PiecewiseYieldCurve with fn curve_description(
  self,
) {
  match self.curve {
    DiscountCurve(curve) =>
      Some(
        @yield.YieldCurveDescription::DiscountCurve(
          curve.curve_base().interpolator().kind(),
          self.curve.dates(),
        ),
      )
    ForwardCurve(curve) =>
      Some(
        @yield.YieldCurveDescription::ForwardCurve(
          curve.curve_base().interpolator().kind(),
          self.curve.dates(),
        ),
      )
    ZeroCurve(_) | SimpleZeroCurve(_) | SpreadCurve(_) => None
  }
}

///|
pub impl @yield.YieldTermStructure for PiecewiseYieldCurve with fn discount_impl(
  self,
  time,
) raise @base.QlError {
  self.ensure_calculated()
  self.curve.discount_impl(time)
}

// The bootstrap slots expose C++ protected curve state while the solver fills it.

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn instruments(self) {
  self.helpers.copy()
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn set_instruments(
  self,
  instruments,
) {
  self.helpers = instruments.copy()
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn dates(self) {
  self.curve.dates()
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn set_dates(self, dates) {
  self.curve.set_dates(dates)
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn times(self) {
  self.curve.interpolated().times().copy()
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn set_times(self, times) {
  self.curve.interpolated().set_times(times.copy())
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn accuracy(_) {
  1.0e-12
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn set_max_date(self, date) {
  self.curve.interpolated().set_max_date(date)
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn data(self) {
  self.curve.interpolated().data().copy()
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn set_data(self, data) {
  self.curve.interpolated().set_data(data.copy())
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn interpolation(self) {
  self.curve.interpolated().interpolation()
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn set_interpolation(
  self,
  interpolation,
) {
  self.curve.interpolated().set_interpolation(interpolation)
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn interpolator(self) {
  self.curve.interpolated().interpolator()
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn interpolator_type(self) {
  self.interpolator
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn traits(self) {
  match self.curve {
    DiscountCurve(_) | SpreadCurve(_) => {
      let traits : &BootstrapTraits = Discount::Discount(())
      traits
    }
    ZeroCurve(_) => {
      let traits : &BootstrapTraits = ZeroYield::ZeroYield(())
      traits
    }
    ForwardCurve(_) => {
      let traits : &BootstrapTraits = ForwardRate::ForwardRate(())
      traits
    }
    SimpleZeroCurve(_) => {
      let traits : &BootstrapTraits = SimpleZeroYield::SimpleZeroYield(())
      traits
    }
  }
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn moving(self) {
  @curvebase.TermStructure::base(self).moving
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn register_helper(
  self,
  helper,
) raise @base.QlError {
  self.lazy_base
  .node()
  .register_with_observables(@observe.Observable::node(helper))
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn set_calculated(
  self,
  calculated,
) {
  self.lazy_base.set_calculated(calculated)
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn transform_direct(
  self,
  value,
  index,
) {
  BootstrapCurve::traits(self).transform_direct(value, index, self)
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn transform_inverse(
  self,
  value,
  index,
) {
  BootstrapCurve::traits(self).transform_inverse(value, index, self)
}

///|
pub impl BootstrapCurve for PiecewiseYieldCurve with fn global_guess(
  self,
  valid_data,
) {
  BootstrapCurve::traits(self).global_guess(self, valid_data)
}
