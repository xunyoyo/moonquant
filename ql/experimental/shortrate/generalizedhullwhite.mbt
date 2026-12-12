// Ported from QuantLib v1.44 ql/experimental/shortrate/generalizedhullwhite.hpp.
// Ported from QuantLib v1.44 ql/experimental/shortrate/generalizedhullwhite.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 SunTrust Bank
// Copyright (C) 2010, 2014 Cavit Hafizoglu

///|
/// Flat-extrapolating linear interpolation implementation.
priv struct LinearFlatInterpolationImpl {
  priv template : @interpolations.TemplateImpl
  priv xs : Array[Double]
  priv ys : Array[Double]
  priv count : Int32
  priv primitive_constants : Array[Double]
  priv slopes : Array[Double]
}

///|
fn LinearFlatInterpolationImpl::new(
  x : Array[Double],
  y : Array[Double],
) -> LinearFlatInterpolationImpl raise @base.QlError {
  let template = @interpolations.TemplateImpl::new(x, y, required_points=1)
  let result : LinearFlatInterpolationImpl = {
    template,
    xs: x,
    ys: y,
    count: x.length(),
    primitive_constants: Array::make(x.length(), 0.0),
    slopes: Array::make(x.length(), 0.0),
  }
  @interpolations.InterpolationImpl::update(result)
  result
}

///|
impl @interpolations.InterpolationImpl for LinearFlatInterpolationImpl with fn update(
  self,
) raise @base.QlError {
  let x = self.xs
  let y = self.ys
  self.primitive_constants[0] = 0.0
  for i in 1..<self.count {
    let dx = x[i] - x[i - 1]
    self.slopes[i - 1] = (y[i] - y[i - 1]) / dx
    self.primitive_constants[i] = self.primitive_constants[i - 1] +
      dx * (y[i - 1] + 0.5 * dx * self.slopes[i - 1])
  }
}

///|
impl @interpolations.InterpolationImpl for LinearFlatInterpolationImpl with fn x_min(
  self,
) {
  self.template.x_min()
}

///|
impl @interpolations.InterpolationImpl for LinearFlatInterpolationImpl with fn x_max(
  self,
) {
  self.template.x_max()
}

///|
impl @interpolations.InterpolationImpl for LinearFlatInterpolationImpl with fn x_values(
  self,
) {
  self.template.x_values()
}

///|
impl @interpolations.InterpolationImpl for LinearFlatInterpolationImpl with fn y_values(
  self,
) {
  self.template.y_values()
}

///|
impl @interpolations.InterpolationImpl for LinearFlatInterpolationImpl with fn is_in_range(
  self,
  x,
) {
  self.template.is_in_range(x)
}

///|
impl @interpolations.InterpolationImpl for LinearFlatInterpolationImpl with fn value(
  self,
  x,
) raise @base.QlError {
  let xs = self.xs
  let ys = self.ys
  if x <= xs[0] {
    ys[0]
  } else if x >= xs[self.count - 1] {
    ys[self.count - 1]
  } else {
    let i = self.template.locate(x)
    ys[i] + (x - xs[i]) * self.slopes[i]
  }
}

///|
impl @interpolations.InterpolationImpl for LinearFlatInterpolationImpl with fn primitive(
  self,
  x,
) raise @base.QlError {
  let i = self.locate_checked(x, "primitive")
  let dx = x - self.xs[i]
  self.primitive_constants[i] + dx * (self.ys[i] + 0.5 * dx * self.slopes[i])
}

///|
impl @interpolations.InterpolationImpl for LinearFlatInterpolationImpl with fn derivative(
  self,
  x,
) raise @base.QlError {
  if !self.template.is_in_range(x) {
    0.0
  } else {
    self.slopes[self.locate_checked(x, "derivative")]
  }
}

///|
fn LinearFlatInterpolationImpl::locate_checked(
  self : LinearFlatInterpolationImpl,
  x : Double,
  operation : String,
) -> Int32 raise @base.QlError {
  // D0317: QuantLib's locate underflows for a singleton at or above its knot.
  if self.count == 1 && !(x < self.xs[0]) {
    @base.ql_fail(
      "LinearFlatInterpolation::\{operation}: invalid interval index at x=\{x} for single knot \{self.xs[0]}",
    )
  } else {
    self.template.locate(x)
  }
}

///|
impl @interpolations.InterpolationImpl for LinearFlatInterpolationImpl with fn second_derivative(
  _self,
  _x,
) raise @base.QlError {
  0.0
}

///|
/// A flat-extrapolating linear interpolation object.
pub struct LinearFlatInterpolation {
  priv interpolation : @interpolations.Interpolation
}

///|
pub fn LinearFlatInterpolation::new(
  x : Array[Double],
  y : Array[Double],
) -> LinearFlatInterpolation raise @base.QlError {
  let implementation = LinearFlatInterpolationImpl::new(x, y)
  let implementation_ref : &@interpolations.InterpolationImpl = implementation
  let interpolation = @interpolations.Interpolation::new(
    implementation=Some(implementation_ref),
  )
  { interpolation, }
}

///|
pub fn LinearFlatInterpolation::interpolation(
  self : LinearFlatInterpolation,
) -> @interpolations.Interpolation {
  self.interpolation
}

///|
pub fn LinearFlatInterpolation::value(
  self : LinearFlatInterpolation,
  x : Double,
) -> Double raise {
  self.interpolation.call(x)
}

///|
pub fn LinearFlatInterpolation::call(
  self : LinearFlatInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise {
  self.interpolation.call(x, allow_extrapolation~)
}

///|
pub fn LinearFlatInterpolation::allows_extrapolation(
  self : LinearFlatInterpolation,
) -> Bool {
  self.interpolation.allows_extrapolation()
}

///|
pub fn LinearFlatInterpolation::enable_extrapolation(
  self : LinearFlatInterpolation,
  enabled~ : Bool = true,
) -> Unit {
  self.interpolation.enable_extrapolation(enabled~)
}

///|
pub fn LinearFlatInterpolation::disable_extrapolation(
  self : LinearFlatInterpolation,
  disabled~ : Bool = true,
) -> Unit {
  self.interpolation.disable_extrapolation(disabled~)
}

///|
pub fn LinearFlatInterpolation::is_in_range(
  self : LinearFlatInterpolation,
  x : Double,
) -> Bool raise @base.QlError {
  @interpolations.Interpolation::is_in_range(self.interpolation, x)
}

///|
pub fn LinearFlatInterpolation::x_min(
  self : LinearFlatInterpolation,
) -> Double raise @base.QlError {
  @interpolations.Interpolation::x_min(self.interpolation)
}

///|
pub fn LinearFlatInterpolation::x_max(
  self : LinearFlatInterpolation,
) -> Double raise @base.QlError {
  @interpolations.Interpolation::x_max(self.interpolation)
}

///|
pub fn LinearFlatInterpolation::x_values(
  self : LinearFlatInterpolation,
) -> Array[Double] raise @base.QlError {
  @interpolations.Interpolation::x_values(self.interpolation)
}

///|
pub fn LinearFlatInterpolation::y_values(
  self : LinearFlatInterpolation,
) -> Array[Double] raise @base.QlError {
  @interpolations.Interpolation::y_values(self.interpolation)
}

///|
pub fn LinearFlatInterpolation::primitive(
  self : LinearFlatInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.primitive(x, allow_extrapolation~)
}

///|
pub fn LinearFlatInterpolation::derivative(
  self : LinearFlatInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.derivative(x, allow_extrapolation~)
}

///|
pub fn LinearFlatInterpolation::second_derivative(
  self : LinearFlatInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.second_derivative(x, allow_extrapolation~)
}

///|
pub fn LinearFlatInterpolation::update(
  self : LinearFlatInterpolation,
) -> Unit raise {
  @interpolations.Interpolation::update(self.interpolation)
}

///|
/// Factory for the flat-extrapolating linear interpolator.
pub struct LinearFlat(Unit)

///|
pub fn LinearFlat::new() -> LinearFlat {
  LinearFlat(())
}

///|
pub fn LinearFlat::interpolate(
  _self : LinearFlat,
  x : Array[Double],
  y : Array[Double],
) -> @interpolations.Interpolation raise @base.QlError {
  LinearFlatInterpolation::new(x, y).interpolation()
}

///|
pub fn LinearFlat::global(_self : LinearFlat) -> Bool {
  false
}

///|
pub fn LinearFlat::required_points(_self : LinearFlat) -> Int32 {
  1
}

///|
/// Parameter implementation that delegates to the current interpolator.
priv struct InterpolatedParameterImpl {
  mut interpolation : @interpolations.Interpolation
}

///|
priv struct HullWhiteInterpolationSamples {
  values : Array[Double]
  interpolation : @interpolations.Interpolation
  mut cache : HullWhiteInterpolationCache?
}

///|
priv struct HullWhiteInterpolationCache {
  speed : HullWhiteInterpolationSamples
  vol : HullWhiteInterpolationSamples
  speed_parameter : @models.Parameter
  vol_parameter : @models.Parameter
  curve_node : @observe.Node
  mut curve_revision : UInt64?
  mut fitted_at_zero : (Double, Double)
  mut refreshing : Bool
}

///|
impl @models.ParameterImpl for InterpolatedParameterImpl with fn value(
  self,
  _params,
  time,
) raise {
  self.interpolation.call(time)
}

///|
impl @models.ParameterImpl for HullWhiteInterpolationSamples with fn value(
  self,
  _params,
  time,
) raise {
  if self.cache is Some(cache) {
    let _ = cache.refresh()
  }
  self.interpolation.call(time)
}

///|
fn HullWhiteInterpolationCache::sync_samples(
  self : HullWhiteInterpolationCache,
  samples : HullWhiteInterpolationSamples,
  params : @linear_algebra.QlArray,
) -> Unit {
  for i in 0..<samples.values.length() {
    if samples.values[i].reinterpret_as_uint64() !=
      params[i].reinterpret_as_uint64() {
      self.curve_revision = None
      samples.values[i] = params[i]
    }
  }
}

///|
fn HullWhiteInterpolationCache::refresh(
  self : HullWhiteInterpolationCache,
) -> (Double, Double) raise @base.QlError {
  // During generateArguments, coefficient readers use the live interpolators.
  // The analytical fitting parameter (phi_) still holds the previous fit.
  if self.refreshing {
    return self.fitted_at_zero
  }
  // QuantLib's interpolators reference the two parameters' arrays directly.
  self.sync_samples(self.speed, self.speed_parameter.params())
  self.sync_samples(self.vol, self.vol_parameter.params())
  // Sample curve notifications on demand (K0046), including handle relinks.
  let revision = self.curve_node.verify()
  if self.curve_revision == Some(revision) {
    return self.fitted_at_zero
  }
  // QuantLib generates the fitting coefficients after both interpolators
  // update. Volatility's update can read the freshly updated speed.
  self.refreshing = true
  defer {
    self.refreshing = false
  }
  self.speed.interpolation.update()
  self.vol.interpolation.update()
  self.fitted_at_zero = hull_white_fit_at_zero(self.speed, self.vol)
  self.curve_revision = Some(revision)
  self.fitted_at_zero
}

///|
fn hull_white_fit_at_zero(
  speed : HullWhiteInterpolationSamples,
  vol : HullWhiteInterpolationSamples,
) -> (Double, Double) raise @base.QlError {
  let a = speed.interpolation.call(0.0)
  let sigma = vol.interpolation.call(0.0)
  (a, sigma)
}

///|
/// Interpolation-backed parameter used for mean reversion and volatility.
pub struct InterpolationParameter {
  priv parameter_ : @models.Parameter
  priv implementation : InterpolatedParameterImpl
}

///|
pub fn InterpolationParameter::new(
  count : Int32,
  constraint~ : @optimization.Constraint = @optimization.NoConstraint::new(),
) -> InterpolationParameter raise {
  let implementation = InterpolatedParameterImpl::{
    interpolation: @interpolations.Interpolation::new(),
  }
  let parameter_impl : &@models.ParameterImpl = implementation
  let parameter = @models.Parameter::with_implementation(
    count,
    Some(parameter_impl),
    constraint,
  )
  { parameter_: parameter, implementation, }
}

///|
pub fn InterpolationParameter::reset(
  self : InterpolationParameter,
  interpolation : @interpolations.Interpolation,
) -> Unit {
  self.implementation.interpolation = interpolation.copy()
}

///|
pub impl @models.ParameterLike for InterpolationParameter with fn parameter(
  self,
) {
  self.parameter_
}

///|
/// Generalized Hull-White short-rate model with piecewise-linear coefficients.
pub struct GeneralizedHullWhite {
  priv model_base : @models.CalibratedModelBase
  priv term_structure_base : @models.TermStructureConsistentModelBase
  priv interpolation_cache : HullWhiteInterpolationCache
  priv f : (Double) -> Double raise
  priv f_inverse : (Double) -> Double raise
}

///|
pub fn GeneralizedHullWhite::new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  speed_structure : Array[@time.Date],
  vol_structure : Array[@time.Date],
  speed_values : Array[Double],
  vol_values : Array[Double],
  f~ : (Double) -> Double raise = x => x,
  f_inverse~ : (Double) -> Double raise = x => x,
) -> GeneralizedHullWhite raise {
  let factory = @interpolations.InterpolationFactory::without_update_flag((x, y) => {
    LinearFlat::new().interpolate(x, y)
  })
  GeneralizedHullWhite::with_interpolations(
    term_structure,
    speed_structure,
    vol_structure,
    speed_values,
    vol_values,
    factory,
    factory,
    f~,
    f_inverse~,
  )
}

///|
pub fn GeneralizedHullWhite::with_interpolations(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  speed_structure : Array[@time.Date],
  vol_structure : Array[@time.Date],
  speed_values : Array[Double],
  vol_values : Array[Double],
  speed_factory : @interpolations.InterpolationFactory,
  vol_factory : @interpolations.InterpolationFactory,
  f~ : (Double) -> Double raise = x => x,
  f_inverse~ : (Double) -> Double raise = x => x,
) -> GeneralizedHullWhite raise {
  @base.ql_require(
    speed_structure.length() == speed_values.length(),
    "mean reversion inputs inconsistent",
  )
  @base.ql_require(
    vol_structure.length() == vol_values.length(),
    "volatility inputs inconsistent",
  )
  let curve = term_structure.get()
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let day_counter = @curvebase.TermStructure::day_counter(curve)
  let speed_times = speed_structure.map(date => {
    day_counter.year_fraction(reference_date, date)
  })
  let vol_times = vol_structure.map(date => {
    day_counter.year_fraction(reference_date, date)
  })
  let curve_node = @observe.Observable::node(term_structure)
  let speed = make_hull_white_samples(speed_times, speed_values, speed_factory)
  let vol = make_hull_white_samples(vol_times, vol_values, vol_factory)
  let speed_parameter = make_hull_white_parameter(
    speed,
    @optimization.NoConstraint::new(),
  )
  let vol_parameter = make_hull_white_parameter(
    vol,
    @optimization.PositiveConstraint::new(),
  )
  let interpolation_cache = HullWhiteInterpolationCache::{
    speed,
    vol,
    speed_parameter,
    vol_parameter,
    curve_node,
    curve_revision: None,
    fitted_at_zero: (0.0, 0.0),
    refreshing: false,
  }
  speed.cache = Some(interpolation_cache)
  vol.cache = Some(interpolation_cache)
  let _ = interpolation_cache.refresh()
  let model_base = @models.CalibratedModelBase::new(2)
  model_base.set_arguments([speed_parameter, vol_parameter])
  model_base.node().register_with(curve_node)
  {
    model_base,
    term_structure_base: @models.TermStructureConsistentModelBase::new(
      term_structure,
    ),
    interpolation_cache,
    f,
    f_inverse,
  }
}

///|
fn make_hull_white_samples(
  times : Array[Double],
  values : Array[Double],
  factory : @interpolations.InterpolationFactory,
) -> HullWhiteInterpolationSamples raise @base.QlError {
  let samples = values.copy()
  let interpolation = @interpolations.interpolate_with_default_update(
    factory, times, samples,
  )
  interpolation.enable_extrapolation()
  { values: samples, interpolation: interpolation.copy(), cache: None, }
}

///|
fn make_hull_white_parameter(
  samples : HullWhiteInterpolationSamples,
  constraint : @optimization.Constraint,
) -> @models.Parameter raise {
  let coefficient : &@models.ParameterImpl = samples
  let parameter = @models.Parameter::with_implementation(
    samples.values.length(),
    Some(coefficient),
    constraint,
  )
  for i in 0..<samples.values.length() {
    parameter.set_param(i, samples.values[i])
  }
  parameter
}

///|
/// Constructs the classical constant-parameter Hull-White specialization.
pub fn GeneralizedHullWhite::classical(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  a~ : Double = 0.1,
  sigma~ : Double = 0.01,
) -> GeneralizedHullWhite raise {
  let reference_date = @curvebase.TermStructure::reference_date(
    term_structure.get(),
  )
  let factory = @interpolations.InterpolationFactory::without_update_flag((x, y) => {
    @interpolations.BackwardFlat::interpolate(x, y)
  })
  GeneralizedHullWhite::with_interpolations(
    term_structure,
    [reference_date],
    [reference_date],
    [a],
    [sigma],
    factory,
    factory,
  )
}

///|
pub fn GeneralizedHullWhite::a(self : GeneralizedHullWhite) -> Double raise {
  self.speed_at(0.0)
}

///|
pub fn GeneralizedHullWhite::sigma(self : GeneralizedHullWhite) -> Double raise {
  self.volatility_at(0.0)
}

///|
fn GeneralizedHullWhite::speed_at(
  self : GeneralizedHullWhite,
  time : Double,
) -> Double raise {
  let _ = self.interpolation_cache.refresh()
  self.interpolation_cache.speed.interpolation.call(time)
}

///|
fn GeneralizedHullWhite::volatility_at(
  self : GeneralizedHullWhite,
  time : Double,
) -> Double raise {
  let _ = self.interpolation_cache.refresh()
  self.interpolation_cache.vol.interpolation.call(time)
}

///|
pub fn GeneralizedHullWhite::speed(
  self : GeneralizedHullWhite,
) -> (Double) -> Double raise {
  time => self.speed_at(time)
}

///|
pub fn GeneralizedHullWhite::vol(
  self : GeneralizedHullWhite,
) -> (Double) -> Double raise {
  time => self.volatility_at(time)
}

///|
pub fn GeneralizedHullWhite::fixed_reversion(
  self : GeneralizedHullWhite,
) -> Array[Bool] {
  let n_speed = self.interpolation_cache.speed_parameter.size()
  let n_vol = self.interpolation_cache.vol_parameter.size()
  let result = Array::make(n_speed + n_vol, false)
  for i in 0..<n_speed {
    result[i] = true
  }
  result
}

///|
priv struct GeneralizedHullWhiteDynamics {
  base : @rate_models.ShortRateDynamicsBase
  fitting_parameter : @models.Parameter
  f : (Double) -> Double raise
  f_inverse : (Double) -> Double raise
}

///|
impl @rate_models.ShortRateDynamics for GeneralizedHullWhiteDynamics with fn base(
  self,
) {
  self.base
}

///|
impl @rate_models.ShortRateDynamics for GeneralizedHullWhiteDynamics with fn variable(
  self,
  time,
  rate,
) raise {
  (self.f)(rate) - @models.ParameterLike::value(self.fitting_parameter, time)
}

///|
impl @rate_models.ShortRateDynamics for GeneralizedHullWhiteDynamics with fn short_rate(
  self,
  time,
  state,
) raise {
  (self.f_inverse)(
    state + @models.ParameterLike::value(self.fitting_parameter, time),
  )
}

///|
fn generalized_hull_white_dynamics(
  model : GeneralizedHullWhite,
  fitting_parameter : @models.Parameter,
) -> GeneralizedHullWhiteDynamics raise {
  let process : &@processes.StochasticProcess1D = @base.ql_wrap(() => {
    GeneralizedOrnsteinUhlenbeckProcess::new(time => model.speed_at(time), time => {
      model.volatility_at(time)
    })
  })
  {
    base: @rate_models.ShortRateDynamicsBase::new(process),
    fitting_parameter,
    f: model.f,
    f_inverse: model.f_inverse,
  }
}

///|
pub impl @observe.Observable for GeneralizedHullWhite with fn node(self) {
  self.model_base.node()
}

///|
pub impl @models.CalibratedModel for GeneralizedHullWhite with fn calibrated_model_base(
  self,
) {
  self.model_base
}

///|
pub impl @models.CalibratedModel for GeneralizedHullWhite with fn generate_arguments(
  self,
) {
  self.interpolation_cache.curve_revision = None
}

///|
pub impl @models.CalibratedModel for GeneralizedHullWhite with fn set_params(
  self,
  params,
) raise {
  let cache = self.interpolation_cache
  let speed = cache.speed_parameter
  let vol = cache.vol_parameter
  let n_speed = speed.size()
  let n_vol = vol.size()
  @base.ql_require(
    params.length() >= n_speed + n_vol,
    "parameter array too small",
  )
  @base.ql_require(
    params.length() == n_speed + n_vol,
    "parameter array too big!",
  )
  for i in 0..<n_speed {
    speed.set_param(i, params[i])
  }
  for i in 0..<n_vol {
    vol.set_param(i, params[n_speed + i])
  }
  // Both sample arrays must contain the new parameters before either
  // factory's update runs. Publish the refresh only after fitting succeeds.
  @models.CalibratedModel::generate_arguments(self)
  let _ = cache.refresh()
  self.model_base.node().touch()
}

///|
pub impl @models.TermStructureConsistentModel for GeneralizedHullWhite with fn term_structure_base(
  self,
) {
  self.term_structure_base
}

///|
pub impl @models.TermStructureConsistentModel for GeneralizedHullWhite with fn node(
  self,
) {
  self.model_base.node()
}

///|
pub impl @models.ShortRateModel for GeneralizedHullWhite with fn as_term_structure_consistent_model(
  self,
) {
  Some(self)
}

///|
pub impl @models.ShortRateModel for GeneralizedHullWhite with fn tree(
  self,
  grid,
) raise {
  let tree = @rate_models.OneFactorModel::one_factor_tree(self, grid)
  let lattice : &@lattice.Lattice = tree
  lattice
}

///|
priv struct HullWhiteTreeFittingFunction {
  discount_bond : Double
  state_prices : @linear_algebra.QlArray
  node_count : Int32
  dt : Double
  dx : Double
  x_min : Double
  f_inverse : (Double) -> Double raise
}

///|
impl @solvers1d.SolverFunction for HullWhiteTreeFittingFunction with fn value(
  self,
  theta,
) raise {
  let mut price = self.discount_bond
  let mut x = self.x_min
  for j in 0..<self.node_count {
    let rate = (self.f_inverse)(theta + x)
    price -= self.state_prices[j] * @math.exp(-rate * self.dt)
    x += self.dx
  }
  price
}

///|
impl @solvers1d.SolverFunction for HullWhiteTreeFittingFunction with fn derivative(
  _self,
  _theta,
) {
  None
}

///|
pub impl @rate_models.OneFactorModel for GeneralizedHullWhite with fn one_factor_tree(
  self,
  grid,
) raise {
  let term_structure = self.term_structure_base.term_structure()
  let fitting_impl = @models.NumericalImpl::new(term_structure)
  let fitting : &@models.ParameterImpl = fitting_impl
  let fitting_parameter = @models.ParameterLike::parameter(
    @models.TermStructureFittingParameter::with_implementation(fitting),
  )
  let dynamics = generalized_hull_white_dynamics(self, fitting_parameter)
  let process = @rate_models.ShortRateDynamics::process(dynamics)
  let trinomial = @lattices.TrinomialTree::new(process, grid)
  let short_tree = @rate_models.ShortRateTree::new(trinomial, dynamics, grid)
  fitting_impl.reset()
  let mut theta = 1.0
  for i in 0..<(grid.size() - 1) {
    let discount_bond = @yield.YieldTermStructure::discount_time(
      term_structure.get(),
      grid.get(i + 1),
    )
    let state_prices = @lattices.TreeLattice::state_prices(short_tree, i)
    let finder = HullWhiteTreeFittingFunction::{
      discount_bond,
      state_prices,
      node_count: short_tree.size(i),
      dt: grid.dt(i),
      dx: trinomial.dx(i),
      x_min: trinomial.underlying(i, 0),
      f_inverse: self.f_inverse,
    }
    let solver = @solvers1d.Brent::new()
    solver.set_max_evaluations(2000)
    theta = solver.solve_with_bracket(finder, 1.0e-8, theta, -50.0, 50.0)
    fitting_impl.set(grid.get(i), theta)
  }
  short_tree
}

///|
pub impl @rate_models.OneFactorModel for GeneralizedHullWhite with fn dynamics(
  _self,
) raise {
  @base.ql_fail(
    "no defined process for generalized Hull-White model, use HWdynamics()",
  )
}

///|
priv struct GeneralizedHullWhiteAnalyticFittingParameter {
  term_structure : @observe.Handle[&@yield.YieldTermStructure]
  a : Double
  sigma : Double
}

///|
impl @models.ParameterImpl for GeneralizedHullWhiteAnalyticFittingParameter with fn value(
  self,
  _params,
  time,
) raise {
  let forward_rate = @yield.YieldTermStructure::forward_rate_times(
    self.term_structure.get(),
    time,
    time,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let temp = if self.a < @base.QL_EPSILON.sqrt() {
    self.sigma * time
  } else {
    self.sigma * (1.0 - @math.exp(-self.a * time)) / self.a
  }
  forward_rate + 0.5 * temp * temp
}

///|
pub fn GeneralizedHullWhite::hw_dynamics(
  self : GeneralizedHullWhite,
) -> &@rate_models.ShortRateDynamics raise {
  let a = self.a()
  let sigma = self.sigma()
  let (fitting_a, fitting_sigma) = self.interpolation_cache.refresh()
  let implementation : &@models.ParameterImpl = GeneralizedHullWhiteAnalyticFittingParameter::{
    term_structure: self.term_structure_base.term_structure(),
    a: fitting_a,
    sigma: fitting_sigma,
  }
  let fitting_parameter = @models.ParameterLike::parameter(
    @models.TermStructureFittingParameter::with_implementation(implementation),
  )
  let process : &@processes.StochasticProcess1D = @core.OrnsteinUhlenbeckProcess::new(
    a, sigma,
  )
  let dynamics = GeneralizedHullWhiteDynamics::{
    base: @rate_models.ShortRateDynamicsBase::new(process),
    fitting_parameter,
    f: x => x,
    f_inverse: x => x,
  }
  dynamics
}

///|
pub impl @rate_models.OneFactorAffineModel for GeneralizedHullWhite with fn b(
  self,
  t,
  maturity,
) raise {
  let log_e_t = self.integrated_reversion(0.0, t)
  let e_t = @math.exp(log_e_t)
  let n = ((maturity - t) * 365.0).min(2000.0).to_int().max(1)
  let dt = 0.5 * (maturity - t) / n.to_double()
  let mut time = t
  let mut c = self.speed_at(time)
  time += dt
  let mut total = 0.0
  let mut result = 0.0
  for _ in 0..<n {
    let a = c
    let b = self.speed_at(time)
    c = self.speed_at(time + dt)
    total += dt * (2.0 / 6.0) * (a + 4.0 * b + c)
    result += 2.0 * dt / @math.exp(log_e_t + total)
    time += 2.0 * dt
  }
  result * e_t
}

///|
pub impl @rate_models.OneFactorAffineModel for GeneralizedHullWhite with fn a(
  self,
  t,
  maturity,
) raise {
  let term_structure = self.term_structure_base.term_structure().get()
  let discount_t = @yield.YieldTermStructure::discount_time(term_structure, t)
  let discount_maturity = @yield.YieldTermStructure::discount_time(
    term_structure, maturity,
  )
  let forward = @yield.YieldTermStructure::forward_rate_times(
    term_structure,
    t,
    t,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let bond_b = @rate_models.OneFactorAffineModel::b(self, t, maturity)
  let variance = self.variance_between(0.0, t)
  let exponent = @math.ln(discount_maturity / discount_t) +
    bond_b * forward -
    0.5 * bond_b * bond_b * variance
  @math.exp(exponent)
}

///|
pub impl @models.AffineModel for GeneralizedHullWhite with fn as_term_structure_consistent_model(
  self,
) {
  Some(self)
}

///|
pub impl @models.AffineModel for GeneralizedHullWhite with fn discount(
  self,
  time,
) raise {
  @rate_models.OneFactorAffineModel::affine_discount(self, time)
}

///|
pub impl @models.AffineModel for GeneralizedHullWhite with fn discount_bond(
  self,
  now,
  maturity,
  factors,
) raise {
  @rate_models.OneFactorAffineModel::affine_discount_bond(
    self, now, maturity, factors,
  )
}

///|
pub impl @models.AffineModel for GeneralizedHullWhite with fn discount_bond_option(
  self,
  option_type,
  strike,
  maturity,
  bond_maturity,
) raise {
  self.discount_bond_option(option_type, strike, maturity, bond_maturity)
}

///|
fn GeneralizedHullWhite::integrated_reversion(
  self : GeneralizedHullWhite,
  t : Double,
  maturity : Double,
) -> Double raise {
  if maturity - t < @base.QL_EPSILON {
    return 0.0
  }
  let integrator = @integrals.SimpsonIntegral::new(1.0e-5, 1000)
  @integrals.Integrator::call(
    integrator,
    time => self.speed_at(time),
    t,
    maturity,
  )
}

///|
/// Variance coefficient V(t,T), protected in the C++ model.
pub fn GeneralizedHullWhite::variance_between(
  self : GeneralizedHullWhite,
  t : Double,
  maturity : Double,
) -> Double raise {
  let mut log_e = self.integrated_reversion(0.0, t)
  let n = ((maturity - t) * 365.0).min(2000.0).to_int().max(1)
  let dt = 0.5 * (maturity - t) / n.to_double()
  let mut time = t
  let mut vol = self.volatility_at(time)
  let mut end_e = @math.exp(log_e)
  let mut c = end_e * end_e * vol * vol
  time += dt
  let mut total = 0.0
  for _ in 0..<n {
    let a = c
    vol = self.volatility_at(time)
    log_e += self.speed_at(time) * dt
    end_e = @math.exp(log_e)
    let b = end_e * end_e * vol * vol
    vol = self.volatility_at(time + dt)
    log_e += self.speed_at(time + dt) * dt
    end_e = @math.exp(log_e)
    c = end_e * end_e * vol * vol
    total += dt * (2.0 / 6.0) * (a + 4.0 * b + c)
    time += 2.0 * dt
  }
  total / (end_e * end_e)
}

///|
pub fn GeneralizedHullWhite::discount_bond_option(
  self : GeneralizedHullWhite,
  option_type : @valuation.OptionType,
  strike : Double,
  maturity : Double,
  bond_maturity : Double,
) -> Double raise {
  let b = @rate_models.OneFactorAffineModel::b(self, maturity, bond_maturity)
  let variance = self.variance_between(0.0, maturity) * b * b
  let term_structure = self.term_structure_base.term_structure().get()
  let forward = @yield.YieldTermStructure::discount_time(
    term_structure, bond_maturity,
  )
  let k = @yield.YieldTermStructure::discount_time(term_structure, maturity) *
    strike
  @formulas.black_formula(option_type, k, forward, variance.sqrt())
}
