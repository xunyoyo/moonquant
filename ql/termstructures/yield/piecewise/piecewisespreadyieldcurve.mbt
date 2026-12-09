// Ported from QuantLib v1.44 ql/termstructures/yield/piecewisespreadyieldcurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Bootstraps multiplicative discount-factor spreads over a base yield curve.
/// QuantLib's `SpreadTraits<Discount>` uses the existing `Discount` bootstrap
/// traits with an interpolated spread discount curve as its base (K0061).
pub struct PiecewiseSpreadYieldCurve {
  priv curve : PiecewiseYieldCurve
  priv derived_base : @yield.DerivedYieldTermStructureBase
}

///|
/// Constructs a spread curve with IterativeBootstrap and log-linear
/// interpolation by default.
pub fn PiecewiseSpreadYieldCurve::new(
  base_curve : @observe.Handle[&@yield.YieldTermStructure],
  instruments : Array[DiscountHelper],
  interpolator~ : &BootstrapInterpolator = StandardBootstrapInterpolator::LogLinear,
  bootstrap? : IterativeBootstrap,
) -> PiecewiseSpreadYieldCurve raise @base.QlError {
  let spread = @yield.InterpolatedSpreadDiscountCurveBase::new(
    base_curve,
    interpolator.factory(),
  )
  let bootstrap = match bootstrap {
    Some(bootstrap) => Iterative(bootstrap.copy_configuration())
    None => Iterative(IterativeBootstrap::new())
  }
  PiecewiseSpreadYieldCurve::attach(
    spread, instruments, interpolator, bootstrap,
  )
}

///|
/// Constructs a spread curve with GlobalBootstrap (D0261).
pub fn PiecewiseSpreadYieldCurve::new_with_global_bootstrap(
  base_curve : @observe.Handle[&@yield.YieldTermStructure],
  instruments : Array[DiscountHelper],
  interpolator~ : &BootstrapInterpolator = StandardBootstrapInterpolator::LogLinear,
  bootstrap~ : GlobalBootstrap,
) -> PiecewiseSpreadYieldCurve raise @base.QlError {
  let spread = @yield.InterpolatedSpreadDiscountCurveBase::new(
    base_curve,
    interpolator.factory(),
  )
  PiecewiseSpreadYieldCurve::attach(
    spread,
    instruments,
    interpolator,
    Global(bootstrap.copy_configuration()),
  )
}

///|
fn PiecewiseSpreadYieldCurve::attach(
  spread : @yield.InterpolatedSpreadDiscountCurveBase,
  instruments : Array[DiscountHelper],
  interpolator : &BootstrapInterpolator,
  bootstrap : PiecewiseYieldCurveBootstrap,
) -> PiecewiseSpreadYieldCurve raise @base.QlError {
  let curve = PiecewiseYieldCurve::attach(
    SpreadCurve(spread),
    instruments,
    interpolator,
    bootstrap,
  )
  { curve, derived_base: spread.derived_base(), }
}

///|
/// Returns the shared handle to the underlying yield curve.
pub fn PiecewiseSpreadYieldCurve::base_curve(
  self : PiecewiseSpreadYieldCurve,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.derived_base.original_curve()
}

///|
pub fn PiecewiseSpreadYieldCurve::max_date(
  self : PiecewiseSpreadYieldCurve,
) -> @time.Date raise @base.QlError {
  self.curve.max_date()
}

///|
pub fn PiecewiseSpreadYieldCurve::times(
  self : PiecewiseSpreadYieldCurve,
) -> Array[Double] raise @base.QlError {
  self.curve.times()
}

///|
pub fn PiecewiseSpreadYieldCurve::dates(
  self : PiecewiseSpreadYieldCurve,
) -> Array[@time.Date] raise @base.QlError {
  self.curve.dates()
}

///|
pub fn PiecewiseSpreadYieldCurve::data(
  self : PiecewiseSpreadYieldCurve,
) -> Array[Double] raise @base.QlError {
  self.curve.data()
}

///|
pub fn PiecewiseSpreadYieldCurve::nodes(
  self : PiecewiseSpreadYieldCurve,
) -> Array[(@time.Date, Double)] raise @base.QlError {
  self.curve.nodes()
}

///|
pub fn PiecewiseSpreadYieldCurve::update(
  self : PiecewiseSpreadYieldCurve,
) -> Unit {
  self.curve.update()
}

///|
pub fn PiecewiseSpreadYieldCurve::multi_curve_bootstrap_contributor(
  self : PiecewiseSpreadYieldCurve,
) -> &MultiCurveBootstrapContributor? {
  self.curve.multi_curve_bootstrap_contributor()
}

///|
pub impl MultiCurveBootstrapProvider for PiecewiseSpreadYieldCurve with fn multi_curve_bootstrap_contributor(
  self,
) {
  PiecewiseSpreadYieldCurve::multi_curve_bootstrap_contributor(self)
}

///|
pub impl @observe.Observable for PiecewiseSpreadYieldCurve with fn node(self) {
  @observe.Observable::node(self.curve)
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseSpreadYieldCurve with fn base(
  self,
) {
  @observe.LazyObjectBehavior::base(self.curve)
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseSpreadYieldCurve with fn perform_calculations(
  self,
) raise {
  @observe.LazyObjectBehavior::perform_calculations(self.curve)
}

///|
pub impl @observe.LazyObjectBehavior for PiecewiseSpreadYieldCurve with fn update(
  self,
) {
  self.update()
}

///|
pub impl @curvebase.TermStructure for PiecewiseSpreadYieldCurve with fn base(
  self,
) {
  @curvebase.TermStructure::base(self.curve)
}

///|
pub impl @curvebase.TermStructure for PiecewiseSpreadYieldCurve with fn max_date(
  self,
) {
  @curvebase.TermStructure::max_date(self.curve)
}

///|
pub impl @curvebase.TermStructure for PiecewiseSpreadYieldCurve with fn max_time(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::max_time(self.curve)
}

///|
pub impl @curvebase.TermStructure for PiecewiseSpreadYieldCurve with fn day_counter(
  self,
) {
  @yield.derived_term_structure_day_counter(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseSpreadYieldCurve with fn calendar(
  self,
) {
  @yield.relative_term_structure_calendar(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseSpreadYieldCurve with fn reference_date(
  self,
) raise @base.QlError {
  @yield.relative_term_structure_reference_date(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseSpreadYieldCurve with fn settlement_days(
  self,
) raise @base.QlError {
  @yield.relative_term_structure_settlement_days(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseSpreadYieldCurve with fn publish_self(
  self,
) {
  @yield.publish_yield_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for PiecewiseSpreadYieldCurve with fn update(
  self,
) {
  self.update()
}

///|
pub impl @yield.YieldTermStructure for PiecewiseSpreadYieldCurve with fn yield_base(
  self,
) {
  @yield.YieldTermStructure::yield_base(self.curve)
}

///|
pub impl @yield.YieldTermStructure for PiecewiseSpreadYieldCurve with fn discount_impl(
  self,
  time,
) raise @base.QlError {
  @yield.YieldTermStructure::discount_impl(self.curve, time)
}

///|
pub impl @yield.YieldTermStructure for PiecewiseSpreadYieldCurve with fn update(
  self,
) {
  self.update()
}

///|
pub impl @yield.DerivedYieldTermStructure for PiecewiseSpreadYieldCurve with fn derived_base(
  self,
) {
  self.derived_base
}

///|
pub impl @yield.DerivedYieldTermStructure for PiecewiseSpreadYieldCurve with fn max_date(
  self,
) {
  @curvebase.TermStructure::max_date(self)
}

///|
pub impl @yield.DerivedYieldTermStructure for PiecewiseSpreadYieldCurve with fn update(
  self,
) {
  self.update()
}

///|
pub impl @yield.RelativeDerivedYieldTermStructure for PiecewiseSpreadYieldCurve with fn update(
  self,
) {
  self.update()
}
