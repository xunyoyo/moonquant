// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/gsr.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/gsr.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013, 2015 Peter Caspers

///|
/// One-factor GSR model in the forward measure.
pub struct Gsr {
  priv calibrated_base : @models.CalibratedModelBase
  priv gaussian_base : Gaussian1dModelBase
  priv step_dates : Array[@time.Date]
  priv process : GsrStateProcess
}

///|
/// Builds the model from volatility values and a constant reversion.
pub fn Gsr::new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  volatility_step_dates : Array[@time.Date],
  volatilities : Array[Double],
  reversion : Double,
  numeraire_time~ : Double = 60.0,
) -> Gsr raise @base.QlError {
  let volatility_quotes = volatilities.map(@quotes.make_quote_handle)
  let reversion_quotes = [@quotes.make_quote_handle(reversion)]
  gsr_new(
    term_structure, volatility_step_dates, volatility_quotes, reversion_quotes, numeraire_time,
  )
}

///|
/// Builds the model from volatility values and piecewise reversions.
pub fn Gsr::with_reversions(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  volatility_step_dates : Array[@time.Date],
  volatilities : Array[Double],
  reversions : Array[Double],
  numeraire_time~ : Double = 60.0,
) -> Gsr raise @base.QlError {
  let volatility_quotes = volatilities.map(@quotes.make_quote_handle)
  let reversion_quotes = reversions.map(@quotes.make_quote_handle)
  gsr_new(
    term_structure, volatility_step_dates, volatility_quotes, reversion_quotes, numeraire_time,
  )
}

///|
/// Builds the model from quote handles and a constant reversion quote.
pub fn Gsr::with_quote_handles(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  volatility_step_dates : Array[@time.Date],
  volatilities : Array[@observe.Handle[&@quotes.Quote]],
  reversion : @observe.Handle[&@quotes.Quote],
  numeraire_time~ : Double = 60.0,
) -> Gsr raise @base.QlError {
  gsr_new(
    term_structure,
    volatility_step_dates,
    volatilities,
    [reversion],
    numeraire_time,
  )
}

///|
/// Builds the model from volatility and piecewise reversion quote handles.
pub fn Gsr::with_quote_handles_and_reversions(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  volatility_step_dates : Array[@time.Date],
  volatilities : Array[@observe.Handle[&@quotes.Quote]],
  reversions : Array[@observe.Handle[&@quotes.Quote]],
  numeraire_time~ : Double = 60.0,
) -> Gsr raise @base.QlError {
  gsr_new(
    term_structure, volatility_step_dates, volatilities, reversions, numeraire_time,
  )
}

///|
/// Initializes Gsr's quote observers, parameters and state process.
fn gsr_new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  volatility_step_dates : Array[@time.Date],
  volatility_quotes : Array[@observe.Handle[&@quotes.Quote]],
  reversion_quotes : Array[@observe.Handle[&@quotes.Quote]],
  numeraire_time : Double,
) -> Gsr raise @base.QlError {
  @base.ql_require(
    !term_structure.empty(),
    "yield term structure handle is empty",
  )
  let owned_step_dates = volatility_step_dates.copy()
  let owned_volatility_quotes = volatility_quotes.copy()
  let owned_reversion_quotes = reversion_quotes.copy()
  let gaussian_base = Gaussian1dModelBase::new(term_structure)
  let model_base = @models.CalibratedModelBase::new(2)
  let volatility_step_times = gsr_step_times(term_structure, owned_step_dates)
  @base.ql_require(
    owned_volatility_quotes.length() == volatility_step_times.length() + 1,
    "there must be n+1 volatilities (\{owned_volatility_quotes.length()}) for n volatility step times (\{volatility_step_times.length()})",
  )
  @base.ql_require(
    owned_reversion_quotes.length() == 1 ||
    owned_reversion_quotes.length() == volatility_step_times.length() + 1,
    "there must be 1 or n+1 reversions (\{owned_reversion_quotes.length()}) for n volatility step times (\{volatility_step_times.length()})",
  )
  let reversion_values = gsr_quote_values(owned_reversion_quotes)
  let volatility_values = gsr_quote_values(owned_volatility_quotes)
  let reversion_parameter = if reversion_values.length() == 1 {
    @base.ql_wrap(() => {
      @models.ParameterLike::parameter(
        @models.ConstantParameter::with_value(
          reversion_values[0],
          @optimization.NoConstraint::new(),
        ),
      )
    })
  } else {
    let parameter = @base.ql_wrap(() => {
      @models.ParameterLike::parameter(
        @models.PiecewiseConstantParameter::new(
          volatility_step_times.exact_view(),
        ),
      )
    })
    for index in 0..<parameter.size() {
      parameter.set_param(index, reversion_values[index])
    }
    parameter
  }
  let volatility_parameter = @base.ql_wrap(() => {
    @models.ParameterLike::parameter(
      @models.PiecewiseConstantParameter::new(
        volatility_step_times.exact_view(),
      ),
    )
  })
  for index in 0..<volatility_parameter.size() {
    volatility_parameter.set_param(index, volatility_values[index])
  }
  model_base.set_arguments([reversion_parameter, volatility_parameter])
  let curve_node = @observe.Observable::node(term_structure)
  let inputs = GsrProcessInputs::{
    times: @linear_algebra.QlArray::from_iter(volatility_step_times.iter()),
    vols: volatility_parameter.params(),
    reversions: reversion_parameter.params(),
  }
  let process = GsrStateProcess::{
    base: @rates.ForwardMeasureProcess1DBase::new(
      forward_measure_time=numeraire_time,
    ),
    volatility: {
      parameter: volatility_parameter,
      quotes: owned_volatility_quotes,
      revisions: gsr_quote_revisions(owned_volatility_quotes),
    },
    reversion: {
      parameter: reversion_parameter,
      quotes: owned_reversion_quotes,
      revisions: gsr_quote_revisions(owned_reversion_quotes),
    },
    inputs,
    core: inputs.make_core(numeraire_time),
    core_horizon: numeraire_time,
    horizon: numeraire_time,
  }
  @observe.Observable::node(process).register_with(@observe.Settings::node())
  // Process observers can detect market changes even before model pricing.
  // Both objects depend on the inputs directly, with no cycle between them.
  for
    node in [
      gaussian_base.lazy_object_base().node(),
      @observe.Observable::node(process),
    ] {
    node.register_with(curve_node)
    for quote in owned_volatility_quotes {
      node.register_with(@observe.Observable::node(quote))
    }
    for quote in owned_reversion_quotes {
      node.register_with(@observe.Observable::node(quote))
    }
  }
  gaussian_base.set_state_process(Some(process))
  {
    calibrated_base: model_base,
    gaussian_base,
    step_dates: owned_step_dates,
    process,
  }
}

///|
fn gsr_step_times(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  dates : Array[@time.Date],
) -> Array[Double] raise @base.QlError {
  let curve = term_structure.get()
  let times : Array[Double] = Array(capacity=dates.length())
  for index, date in dates {
    let time = @curvebase.TermStructure::time_from_reference(curve, date)
    if index == 0 {
      @base.ql_require(time > 0.0, "volsteptimes must be positive (\{time})")
    } else {
      @base.ql_require(
        time > times[index - 1],
        "volsteptimes must be strictly increasing (\{times[index - 1]}@\{index - 1}, \{time}@\{index})",
      )
    }
    times.push(time)
  }
  times
}

///|
fn gsr_quote_values(
  quotes : Array[@observe.Handle[&@quotes.Quote]],
) -> Array[Double] raise @base.QlError {
  quotes.map(quote => @quotes.Quote::value(quote.get()))
}

///|
fn gsr_quote_revisions(
  quotes : Array[@observe.Handle[&@quotes.Quote]],
) -> Array[UInt64] {
  quotes.map(quote => @observe.Observable::node(quote).verify())
}

///|
priv struct GsrProcessInputs {
  times : @linear_algebra.QlArray
  vols : @linear_algebra.QlArray
  reversions : @linear_algebra.QlArray
}

///|
fn GsrProcessInputs::make_core(
  self : Self,
  horizon : Double,
) -> @rates.GsrProcessCore raise @base.QlError {
  @rates.GsrProcessCore::new(
    self.times,
    self.vols,
    self.reversions,
    forward_measure_time=horizon,
  )
}

///|
priv struct GsrQuoteParameters {
  parameter : @models.Parameter
  quotes : Array[@observe.Handle[&@quotes.Quote]]
  mut revisions : Array[UInt64]
}

///|
// Quote observers sample the entire group on demand (K0046).
fn GsrQuoteParameters::refresh(self : Self) -> Unit raise @base.QlError {
  let revisions = gsr_quote_revisions(self.quotes)
  if revisions != self.revisions {
    let values = gsr_quote_values(self.quotes)
    for index, value in values {
      self.parameter.set_param(index, value)
    }
    self.revisions = revisions
  }
}

///|
// K0046: non-raising accessors retain the last valid group when a quote
// is unavailable. Pricing reports that error and retries after recovery.
fn GsrQuoteParameters::snapshot(self : Self) -> @linear_algebra.QlArray {
  self.refresh() catch {
    _ => ()
  }
  self.parameter.params()
}

///|
// Gaussian1dModel publishes this process once. The rates package exposes the
// analytic core constructor, so a changed input snapshot refreshes that core
// inside the same observable process.
priv struct GsrStateProcess {
  base : @rates.ForwardMeasureProcess1DBase
  volatility : GsrQuoteParameters
  reversion : GsrQuoteParameters
  mut inputs : GsrProcessInputs
  mut core : @rates.GsrProcessCore
  // QuantLib v1.44 keeps the constructor horizon in the expectation core.
  core_horizon : Double
  mut horizon : Double
}

///|
fn GsrStateProcess::refresh(
  self : Self,
  step_times? : @linear_algebra.QlArray,
) -> @rates.GsrProcessCore raise @base.QlError {
  self.reversion.refresh()
  self.volatility.refresh()
  let times = step_times.unwrap_or(self.inputs.times)
  let vols = self.volatility.parameter.params()
  let reversions = self.reversion.parameter.params()
  if times != self.inputs.times ||
    vols != self.inputs.vols ||
    reversions != self.inputs.reversions {
    let inputs = GsrProcessInputs::{ times, vols, reversions, }
    self.core = inputs.make_core(self.core_horizon)
    self.inputs = inputs
  }
  self.core
}

///|
fn GsrStateProcess::check_time(
  self : Self,
  time : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(
    time >= 0.0 && time <= self.horizon,
    "time must be non-negative and no greater than forward measure time",
  )
}

///|
impl @observe.Observable for GsrStateProcess with fn node(self) {
  self.base.process_base().node()
}

///|
impl @processes.StochasticProcess1D for GsrStateProcess with fn base_1d(self) {
  self.base.process_base()
}

///|
impl @rates.ForwardMeasureProcess1D for GsrStateProcess with fn forward_measure_base(
  self,
) {
  self.base
}

///|
impl @rates.ForwardMeasureProcess1D for GsrStateProcess with fn getForwardMeasureTime(
  self,
) {
  self.horizon
}

///|
impl @rates.ForwardMeasureProcess1D for GsrStateProcess with fn setForwardMeasureTime(
  self,
  horizon,
) {
  self.horizon = horizon
  @processes.StochasticProcess1D::update(self)
}

///|
impl @processes.StochasticProcess1D for GsrStateProcess with fn x0(_) {
  0.0
}

///|
impl @processes.StochasticProcess1D for GsrStateProcess with fn drift(
  self,
  t,
  x,
) {
  let core = self.refresh()
  let sigma = core.sigma(t)
  core.y(t) - core.g(t, self.horizon) * sigma * sigma - core.reversion(t) * x
}

///|
impl @processes.StochasticProcess1D for GsrStateProcess with fn diffusion(
  self,
  t,
  _,
) {
  self.check_time(t)
  self.refresh().sigma(t)
}

///|
impl @processes.StochasticProcess1D for GsrStateProcess with fn expectation(
  self,
  t,
  x,
  dt,
) {
  self.check_time(t + dt)
  gsr_expectation(self.refresh(), t, x, dt)
}

///|
fn gsr_expectation(
  core : @rates.GsrProcessCore,
  t : Double,
  x : Double,
  dt : Double,
) -> Double {
  core.expectation_x0dep_part(t, x, dt) +
  core.expectation_rn_part(t, dt) +
  core.expectation_tf_part(t, dt)
}

///|
impl @processes.StochasticProcess1D for GsrStateProcess with fn variance(
  self,
  t,
  _,
  dt,
) {
  self.check_time(t + dt)
  self.refresh().variance(t, dt)
}

///|
impl @processes.StochasticProcess1D for GsrStateProcess with fn std_deviation(
  self,
  t,
  x,
  dt,
) {
  @processes.StochasticProcess1D::variance(self, t, x, dt).sqrt()
}

///|
impl @processes.StochasticProcess1D for GsrStateProcess with fn time(_, _) {
  @base.ql_fail(
    "time cannot be computed without reference date and day counter",
  )
}

///|
/// Returns the forward-measure horizon.
pub fn Gsr::numeraire_time(self : Gsr) -> Double {
  @rates.ForwardMeasureProcess1D::getForwardMeasureTime(self.process)
}

///|
/// Sets the forward-measure horizon.
pub fn Gsr::set_numeraire_time(self : Gsr, time : Double) -> Unit {
  @rates.ForwardMeasureProcess1D::setForwardMeasureTime(self.process, time)
}

///|
/// Returns a copy of the reversion parameters.
/// K0033: Parameter::params returns a detached QlArray copy.
pub fn Gsr::reversion(self : Gsr) -> @linear_algebra.QlArray {
  self.process.reversion.snapshot()
}

///|
/// Returns a copy of the volatility parameters.
/// K0033: Parameter::params returns a detached QlArray copy.
pub fn Gsr::volatility(self : Gsr) -> @linear_algebra.QlArray {
  self.process.volatility.snapshot()
}

///|
/// Fixes reversion parameters and leaves volatilities free.
pub fn Gsr::fixed_reversions(self : Gsr) -> Array[Bool] {
  let reversions = self.process.reversion.parameter.size()
  let volatilities = self.process.volatility.parameter.size()
  Array::make(reversions, true) + Array::make(volatilities, false)
}

///|
/// Fixes volatility parameters and leaves reversions free.
pub fn Gsr::fixed_volatilities(self : Gsr) -> Array[Bool] {
  let reversions = self.process.reversion.parameter.size()
  let volatilities = self.process.volatility.parameter.size()
  Array::make(reversions, false) + Array::make(volatilities, true)
}

///|
/// Fixes all parameters except the selected volatility.
pub fn Gsr::move_volatility(
  self : Gsr,
  index : Int32,
) -> Array[Bool] raise @base.QlError {
  let reversions = self.process.reversion.parameter.size()
  let volatilities = self.process.volatility.parameter.size()
  @base.ql_require(
    index >= 0 && index < volatilities,
    "volatility with index \{index} does not exist (0...\{volatilities - 1})",
  )
  let result = Array::make(reversions + volatilities, true)
  result[reversions + index] = false
  result
}

///|
/// Fixes all parameters except the selected reversion.
pub fn Gsr::move_reversion(
  self : Gsr,
  index : Int32,
) -> Array[Bool] raise @base.QlError {
  let reversions = self.process.reversion.parameter.size()
  let volatilities = self.process.volatility.parameter.size()
  @base.ql_require(
    index >= 0 && index < reversions,
    "reversion with index \{index} does not exist (0...\{reversions - 1})",
  )
  let result = Array::make(reversions + volatilities, true)
  result[index] = false
  result
}

///|
/// Calibrates the volatilities successively to one helper at a time.
pub fn Gsr::calibrate_volatilities_iterative(
  self : Gsr,
  helpers : ArrayView[&@models.BlackCalibrationHelper],
  optimizer : &@optimization.OptimizationMethod,
  end_criteria : @optimization.EndCriteria,
  constraint~ : @optimization.Constraint = @optimization.NoConstraint::new(),
  weights~ : Array[Double] = [],
) -> Unit raise {
  for index in 0..<helpers.length() {
    let helper : &@models.CalibrationHelper = helpers[index]
    @models.CalibratedModel::calibrate(
      self,
      [helper].exact_view(),
      optimizer,
      end_criteria,
      additional_constraint=constraint,
      weights~,
      fix_parameters=self.move_volatility(index).exact_view(),
    )
  }
}

///|
/// Calibrates the reversions successively to one helper at a time.
pub fn Gsr::calibrate_reversions_iterative(
  self : Gsr,
  helpers : ArrayView[&@models.BlackCalibrationHelper],
  optimizer : &@optimization.OptimizationMethod,
  end_criteria : @optimization.EndCriteria,
  constraint~ : @optimization.Constraint = @optimization.NoConstraint::new(),
  weights~ : Array[Double] = [],
) -> Unit raise {
  for index in 0..<helpers.length() {
    let helper : &@models.CalibrationHelper = helpers[index]
    @models.CalibratedModel::calibrate(
      self,
      [helper].exact_view(),
      optimizer,
      end_criteria,
      additional_constraint=constraint,
      weights~,
      fix_parameters=self.move_reversion(index).exact_view(),
    )
  }
}

///|
/// Calculates the zero-coupon bond price under the selected yield curve.
pub impl Gaussian1dModel for Gsr with fn zerobond_impl(
  self,
  maturity,
  time,
  y,
  yield_curve,
) raise {
  self.gsr_zerobond(maturity, time, y, yield_curve)
}

///|
fn Gsr::gsr_zerobond(
  self : Gsr,
  maturity : Double,
  time : Double,
  y : Double,
  yield_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  if time == 0.0 {
    let curve = if yield_curve.empty() {
      @models.TermStructureConsistentModel::term_structure(self).get()
    } else {
      yield_curve.get()
    }
    return curve.discount_time(maturity, extrapolate=true)
  }
  let process = self.process
  process.check_time(time)
  let core = process.refresh()
  let std_dev = core.variance(0.0, time).sqrt()
  let expectation = gsr_expectation(core, 0.0, 0.0, time)
  let state = y * std_dev + expectation
  @base.ql_require(
    maturity >= time,
    "G(t,T) should be called with T not less than t",
  )
  process.check_time(maturity)
  let loading = core.g(time, maturity)
  let curve = if yield_curve.empty() {
    @models.TermStructureConsistentModel::term_structure(self).get()
  } else {
    yield_curve.get()
  }
  let discount = curve.discount_time(maturity, extrapolate=true) /
    curve.discount_time(time, extrapolate=true)
  discount *
  @math.exp(-state * loading - 0.5 * core.y(time) * loading * loading)
}

///|
/// Calculates the numeraire associated with the model's forward measure.
pub impl Gaussian1dModel for Gsr with fn numeraire_impl(
  self,
  time,
  y,
  yield_curve,
) raise {
  @observe.LazyObjectBehavior::calculate(self)
  let maturity = self.numeraire_time()
  if time == 0.0 {
    if yield_curve.empty() {
      let curve = @models.TermStructureConsistentModel::term_structure(self).get()
      return curve.discount_time(maturity, extrapolate=true)
    }
    return yield_curve.get().discount_time(maturity)
  }
  self.gsr_zerobond(maturity, time, y, yield_curve)
}

///|
pub impl Gaussian1dModel for Gsr with fn gaussian1d_base(self) {
  self.gaussian_base
}

///|
pub impl @models.CalibratedModel for Gsr with fn calibrated_model_base(self) {
  self.calibrated_base
}

///|
pub impl @models.CalibratedModel for Gsr with fn params(self) {
  let reversions = self.reversion()
  let volatilities = self.volatility()
  @linear_algebra.QlArray::from_iter(
    reversions.iter().concat(volatilities.iter()),
  )
}

///|
pub impl @models.CalibratedModel for Gsr with fn set_params(self, params) raise {
  let reversion = self.process.reversion
  let volatility = self.process.volatility
  let reversion_count = reversion.parameter.size()
  let volatility_count = volatility.parameter.size()
  let count = reversion_count + volatility_count
  @base.ql_require(params.length() >= count, "parameter array too small")
  @base.ql_require(params.length() <= count, "parameter array too big!")
  reversion.refresh()
  volatility.refresh()
  for index in 0..<reversion_count {
    reversion.parameter.set_param(index, params[index])
  }
  for index in 0..<volatility_count {
    volatility.parameter.set_param(index, params[reversion_count + index])
  }
  @models.CalibratedModel::generate_arguments(self)
  self.calibrated_base.node().touch()
}

///|
pub impl @models.CalibratedModel for Gsr with fn generate_arguments(self) {
  ignore(
    Gaussian1dModelBase::generate_arguments(self.gaussian_base, self) catch {
      _ => ()
    },
  )
  self.process.core.flushCache()
}

///|
pub impl @observe.Observable for Gsr with fn node(self) {
  @observe.LazyObjectBase::node(
    Gaussian1dModelBase::lazy_object_base(self.gaussian_base),
  )
}

///|
pub impl @models.TermStructureConsistentModel for Gsr with fn term_structure_base(
  self,
) {
  Gaussian1dModelBase::term_structure_base(self.gaussian_base)
}

///|
pub impl @models.TermStructureConsistentModel for Gsr with fn node(self) {
  @observe.Observable::node(self)
}

///|
pub impl @observe.LazyObjectBehavior for Gsr with fn base(self) {
  Gaussian1dModelBase::lazy_object_base(self.gaussian_base)
}

///|
pub impl @observe.LazyObjectBehavior for Gsr with fn perform_calculations(self) raise {
  Gaussian1dModelBase::perform_calculations(self.gaussian_base)
  let curve = @models.TermStructureConsistentModel::term_structure(self)
  let times = gsr_step_times(curve, self.step_dates)
  self.process
  .refresh(step_times=@linear_algebra.QlArray::from_iter(times.iter()))
  .flushCache()
}

///|
pub impl @observe.LazyObjectBehavior for Gsr with fn update(self) {
  self.update_model()
}

///|
pub impl @models.CalibratedModel for Gsr with fn update(self) {
  self.update_model()
}

///|
pub impl @models.CalibratedModel for Gsr with fn node(self) {
  @observe.Observable::node(self)
}

///|
fn Gsr::update_model(self : Self) -> Unit {
  @processes.StochasticProcess1D::update(self.process)
  self.gaussian_base.lazy_object_base().update()
}

///|
impl @processes.StochasticProcess1D for GsrStateProcess with fn update(self) {
  self.core.flushCache()
  self.base.process_base().node().touch()
}
