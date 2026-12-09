// Ported from QuantLib v1.44 ql/termstructures/globalbootstrap.hpp.
// Ported from QuantLib v1.44 ql/termstructures/globalbootstrap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2019 SoftSolutions! S.r.l.
// Copyright (C) 2025 Peter Caspers

///|
/// Additional variables optimized together with the curve nodes.
pub(open) trait AdditionalBootstrapVariables {
  fn initialize(Self, Bool) -> Array[Double] raise
  fn update(Self, Array[Double]) -> Unit raise
}

///|
/// A participant in a joint multi-curve optimization.
pub(open) trait MultiCurveBootstrapContributor {
  fn set_parent_bootstrapper(Self, MultiCurveBootstrap) -> Unit
  fn setup_cost_function(Self) -> Array[Double] raise
  fn set_cost_function_argument(Self, Array[Double]) -> Unit raise
  fn evaluate_cost_function(Self) -> Array[Double] raise
  fn set_to_valid(Self) -> Unit
}

///|
/// A bootstrap callback can propagate errors from user-supplied variables,
/// penalties and contributors through the optimizer.
priv struct BootstrapCostFunction {
  residuals : (@linear_algebra.QlArray) -> @linear_algebra.QlArray raise
}

///|
impl @optimization.CostFunction for BootstrapCostFunction with fn values(
  self,
  x,
) raise {
  (self.residuals)(x)
}

///|
/// Joint optimizer shared by multiple global bootstrappers.
pub struct MultiCurveBootstrap {
  priv optimizer : &@optimization.OptimizationMethod
  priv end_criteria : @optimization.EndCriteria
  priv contributors : Array[&MultiCurveBootstrapContributor]
  priv observers : Array[@observe.Node]
}

///|
pub fn MultiCurveBootstrap::new(
  optimizer? : &@optimization.OptimizationMethod,
  end_criteria? : @optimization.EndCriteria,
) -> MultiCurveBootstrap raise @base.QlError {
  let accuracy = 1.0e-10
  let default_optimizer = @optimization.LevenbergMarquardt::new(
    epsfcn=accuracy,
    xtol=accuracy,
    gtol=accuracy,
  )
  let optimizer : &@optimization.OptimizationMethod = match optimizer {
    Some(value) => value
    None => default_optimizer
  }
  {
    optimizer,
    end_criteria: end_criteria.unwrap_or(
      @optimization.EndCriteria::new(1000, 10, accuracy, accuracy, accuracy),
    ),
    contributors: [],
    observers: [],
  }
}

///|
/// Creates a joint bootstrapper with optimizer tolerances tied to accuracy.
pub fn MultiCurveBootstrap::with_accuracy(
  accuracy : Double,
) -> MultiCurveBootstrap raise @base.QlError {
  let optimizer = @optimization.LevenbergMarquardt::new(
    epsfcn=accuracy,
    xtol=accuracy,
    gtol=accuracy,
  )
  let end_criteria = @optimization.EndCriteria::new(
    1000, 10, accuracy, accuracy, accuracy,
  )
  MultiCurveBootstrap::new(optimizer~, end_criteria~)
}

///|
/// Adds a contributor and links it to this joint optimizer.
pub fn MultiCurveBootstrap::add(
  self : MultiCurveBootstrap,
  contributor : &MultiCurveBootstrapContributor,
) -> Unit {
  self.contributors.push(contributor)
  contributor.set_parent_bootstrapper(self)
}

///|
/// The observer is updated once per registration on every optimizer trial.
pub fn MultiCurveBootstrap::add_observer(
  self : MultiCurveBootstrap,
  observer : @observe.Node,
) -> Unit {
  self.observers.push(observer)
}

///|
/// Runs all contributors against one concatenated least-squares problem.
pub fn MultiCurveBootstrap::run_multi_curve_bootstrap(
  self : MultiCurveBootstrap,
) -> Unit raise {
  let guesses : Array[Array[Double]] = []
  for contributor in self.contributors {
    guesses.push(contributor.setup_cost_function().copy())
  }
  let lengths = guesses.map(a => a.length())
  let initial = @linear_algebra.QlArray::new(
    lengths.fold(init=0, (a, n) => a + n),
  )
  let mut offset = 0
  for guess in guesses {
    for i in 0..<guess.length() {
      initial.set(offset + i, guess[i])
    }
    offset += guess.length()
  }
  let observers = self.observers
  let contributors = self.contributors
  fn residuals(x : @linear_algebra.QlArray) -> @linear_algebra.QlArray raise {
    let mut start = 0
    for i in 0..<contributors.length() {
      let n = lengths[i]
      let part = Array::make(n, 0.0)
      for j in 0..<n {
        part[j] = x[start + j]
      }
      contributors[i].set_cost_function_argument(part)
      start += n
    }
    for node in observers {
      node.touch()
    }
    let results : Array[Array[Double]] = []
    for contributor in contributors {
      results.push(contributor.evaluate_cost_function().copy())
    }
    let result_size = results.fold(init=0, (n, a) => n + a.length())
    let result = @linear_algebra.QlArray::new(result_size)
    start = 0
    for values in results {
      for j in 0..<values.length() {
        result.set(start + j, values[j])
      }
      start += values.length()
    }
    result
  }
  let problem = @optimization.Problem::new(
    BootstrapCostFunction::{ residuals, },
    @optimization.NoConstraint::new(),
    initial_value=initial,
  )
  let outcome = self.optimizer.minimize(problem, self.end_criteria)
  @base.ql_require(
    @optimization.EndCriteria::succeeded(outcome),
    "global bootstrap failed to minimize to required accuracy (during multi curve bootstrap): " +
    Show::to_string(outcome),
  )
  for contributor in self.contributors {
    contributor.set_to_valid()
  }
}

///|
/// Global least-squares bootstrapper for a single curve or a joint bootstrap.
pub struct GlobalBootstrap {
  priv mut curve : &BootstrapCurve?
  priv accuracy : Double
  priv mut optimizer : &@optimization.OptimizationMethod?
  priv mut end_criteria : @optimization.EndCriteria?
  priv additional_helpers : Array[&@termstructures.BootstrapHelper]
  priv additional_dates : (() -> Array[@time.Date] raise)?
  priv additional_penalties : ((Array[Double], Array[Double]) -> Array[Double] raise)?
  priv additional_variables : &AdditionalBootstrapVariables?
  priv mut instrument_weights : Array[Double]
  priv initial_guess_fn : ((Array[Double], Array[Double]) -> Array[Double] raise)?
  priv mut alive_instruments : Array[&@termstructures.BootstrapHelper]
  priv mut alive_additional_helpers : Array[&@termstructures.BootstrapHelper]
  priv mut alive_weights : Array[Double]
  priv mut initialized : Bool
  priv mut valid_curve : Bool
  priv mut parent : MultiCurveBootstrap?
  priv mut interpolation_times : Array[Double]
  priv mut interpolation_data : Array[Double]
}

///|
pub fn GlobalBootstrap::new(
  accuracy? : Double,
  optimizer? : &@optimization.OptimizationMethod,
  end_criteria? : @optimization.EndCriteria,
  instrument_weights? : Array[Double],
  initial_guess_fn? : (Array[Double], Array[Double]) -> Array[Double] raise,
) -> GlobalBootstrap {
  let weights = match instrument_weights {
    Some(values) => values.copy()
    None => []
  }
  {
    curve: None,
    accuracy: accuracy.unwrap_or(@base.null()),
    optimizer,
    end_criteria,
    additional_helpers: [],
    additional_dates: None,
    additional_penalties: None,
    additional_variables: None,
    instrument_weights: weights,
    initial_guess_fn,
    alive_instruments: [],
    alive_additional_helpers: [],
    alive_weights: [],
    initialized: false,
    valid_curve: false,
    parent: None,
    interpolation_times: [],
    interpolation_data: [],
  }
}

///|
/// Copies configuration for a new curve with fresh calibration state.
fn GlobalBootstrap::copy_configuration(
  self : GlobalBootstrap,
) -> GlobalBootstrap {
  let bootstrap = GlobalBootstrap::new(
    accuracy=self.accuracy,
    optimizer?=self.optimizer,
    end_criteria?=self.end_criteria,
    instrument_weights=self.instrument_weights,
    initial_guess_fn?=self.initial_guess_fn,
  )
  {
    ..bootstrap,
    additional_helpers: self.additional_helpers.copy(),
    additional_dates: self.additional_dates,
    additional_penalties: self.additional_penalties,
    additional_variables: self.additional_variables,
  }
}

///|
pub fn GlobalBootstrap::with_additional(
  additional_helpers : Array[&@termstructures.BootstrapHelper],
  additional_dates : () -> Array[@time.Date] raise,
  additional_penalties : (Array[Double], Array[Double]) -> Array[Double] raise,
  accuracy? : Double,
  optimizer? : &@optimization.OptimizationMethod,
  end_criteria? : @optimization.EndCriteria,
  additional_variables? : &AdditionalBootstrapVariables,
  instrument_weights? : Array[Double],
  initial_guess_fn? : (Array[Double], Array[Double]) -> Array[Double] raise,
) -> GlobalBootstrap {
  let result = GlobalBootstrap::new(
    accuracy?,
    optimizer?,
    end_criteria?,
    instrument_weights?,
    initial_guess_fn?,
  )
  {
    ..result,
    additional_helpers: additional_helpers.copy(),
    additional_dates: Some(additional_dates),
    additional_penalties: Some(additional_penalties),
    additional_variables,
  }
}

///|
/// Wraps a fixed penalty callback in the time/data-aware callback form.
pub fn GlobalBootstrap::with_additional_fixed_penalties(
  additional_helpers : Array[&@termstructures.BootstrapHelper],
  additional_dates : () -> Array[@time.Date] raise,
  additional_penalties : () -> Array[Double] raise,
  accuracy? : Double,
  optimizer? : &@optimization.OptimizationMethod,
  end_criteria? : @optimization.EndCriteria,
  additional_variables? : &AdditionalBootstrapVariables,
  instrument_weights? : Array[Double],
  initial_guess_fn? : (Array[Double], Array[Double]) -> Array[Double] raise,
) -> GlobalBootstrap {
  GlobalBootstrap::with_additional(
    additional_helpers,
    additional_dates,
    (_times, _data) => additional_penalties(),
    accuracy?,
    optimizer?,
    end_criteria?,
    additional_variables?,
    instrument_weights?,
    initial_guess_fn?,
  )
}

///|
pub fn GlobalBootstrap::setup(
  self : GlobalBootstrap,
  curve : &BootstrapCurve,
) -> Unit raise @base.QlError {
  let helpers = BootstrapCurve::instruments(curve)
  for helper in helpers {
    BootstrapCurve::register_helper(curve, helper)
  }
  for helper in self.additional_helpers {
    BootstrapCurve::register_helper(curve, helper)
  }
  let accuracy = if @base.is_null(self.accuracy) {
    BootstrapCurve::accuracy(curve)
  } else {
    self.accuracy
  }
  if self.optimizer is None {
    self.optimizer = Some(
      @optimization.LevenbergMarquardt::new(
        epsfcn=accuracy,
        xtol=accuracy,
        gtol=accuracy,
      ),
    )
  }
  if self.end_criteria is None {
    self.end_criteria = Some(
      @optimization.EndCriteria::new(1000, 10, accuracy, accuracy, accuracy),
    )
  }
  @base.ql_require(
    self.instrument_weights.length() == 0 ||
    self.instrument_weights.length() == helpers.length(),
    "GlobalBootstrap: instrument weight count must match instrument count",
  )
  if self.instrument_weights.length() == 0 {
    self.instrument_weights = Array::make(helpers.length(), 1.0)
  }
  self.curve = Some(curve)
}

///|
pub fn GlobalBootstrap::calculate(self : GlobalBootstrap) -> Unit raise {
  match self.parent {
    Some(parent) => {
      parent.run_multi_curve_bootstrap()
      return
    }
    None => ()
  }
  let curve = self.require_curve()
  let guess = self.setup_cost_function(curve)
  let cost = BootstrapCostFunction::{
    residuals: x => {
      self.set_cost_function_argument(curve, x)
      self.evaluate_cost_function(curve)
    },
  }
  let initial = @linear_algebra.QlArray::new(guess.length())
  for i in 0..<guess.length() {
    initial.set(i, guess[i])
  }
  let result = @optimization.Problem::new(
    cost,
    @optimization.NoConstraint::new(),
    initial_value=initial,
  )
  let outcome = self.optimizer
    .unwrap()
    .minimize(result, self.end_criteria.unwrap())
  @base.ql_require(
    @optimization.EndCriteria::succeeded(outcome),
    "global bootstrap failed to minimize to required accuracy: " +
    Show::to_string(outcome),
  )
  self.valid_curve = true
}

///|
fn GlobalBootstrap::require_curve(
  self : GlobalBootstrap,
) -> &BootstrapCurve raise @base.QlError {
  match self.curve {
    Some(curve) => curve
    None => @base.ql_fail("global bootstrap curve has not been set up")
  }
}

///|
fn GlobalBootstrap::setup_cost_function(
  self : GlobalBootstrap,
  curve : &BootstrapCurve,
) -> Array[Double] raise {
  BootstrapCurve::set_calculated(curve, true)
  if !self.initialized || BootstrapCurve::moving(curve) {
    self.initialize(curve)
  }
  for helper in self.alive_instruments {
    @base.ql_require(
      helper.quote().get().is_valid(),
      "global bootstrap instrument has an invalid quote",
    )
    helper.set_term_structure(Some(curve))
  }
  for helper in self.alive_additional_helpers {
    @base.ql_require(
      helper.quote().get().is_valid(),
      "global bootstrap additional instrument has an invalid quote",
    )
    helper.set_term_structure(Some(curve))
  }
  if !self.valid_curve {
    self.interpolation_data = BootstrapCurve::data(curve)
    BootstrapCurve::set_interpolation(
      curve,
      @interpolations.interpolate_without_update(
        BootstrapCurve::interpolator(curve),
        self.interpolation_times,
        self.interpolation_data,
      ),
    )
  }
  let (guess_values, needs_transform) = match self.initial_guess_fn {
    Some(f) =>
      (
        f(
          BootstrapCurve::times(curve),
          if self.valid_curve {
            BootstrapCurve::data(curve)
          } else {
            []
          },
        ),
        true,
      )
    None =>
      match BootstrapCurve::global_guess(curve, self.valid_curve) {
        Some((values, transform)) => (values.copy(), transform)
        None => {
          // The fallback pointwise traits guess may query interpolation
          // coefficients. The custom and global guess paths do not require
          // placeholder data to be interpolated first.
          if !self.valid_curve {
            BootstrapCurve::interpolation(curve).update()
          }
          let n = BootstrapCurve::times(curve).length() - 1
          let values = Array::make(n, 0.0)
          let data = self.interpolation_data
          for i in 0..<n {
            let node = i + 1
            let guess = BootstrapCurve::traits(curve).guess(
              node,
              curve,
              self.valid_curve,
              0,
            )
            BootstrapCurve::traits(curve).update_guess(data, guess, node)
            BootstrapCurve::set_data(curve, data)
            values[i] = data[node]
          }
          (values, true)
        }
      }
  }
  let guess = guess_values.copy()
  if needs_transform {
    for i in 0..<guess.length() {
      guess[i] = BootstrapCurve::transform_inverse(curve, guess[i], i + 1)
    }
  }
  match self.additional_variables {
    Some(vars) => guess.append(vars.initialize(self.valid_curve))
    None => ()
  }
  guess
}

///|
fn GlobalBootstrap::initialize(
  self : GlobalBootstrap,
  curve : &BootstrapCurve,
) -> Unit raise {
  let first_date = BootstrapCurve::traits(curve).initial_date(curve)
  self.alive_instruments = []
  self.alive_additional_helpers = []
  self.alive_weights = []
  let helpers = BootstrapCurve::instruments(curve)
  for i in 0..<helpers.length() {
    let helper = helpers[i]
    if helper.pillar_date() > first_date {
      self.alive_instruments.push(helper)
      self.alive_weights.push(self.instrument_weights[i])
    }
  }
  for helper in self.additional_helpers {
    if helper.pillar_date() > first_date {
      self.alive_additional_helpers.push(helper)
    }
  }
  let dates = Array::make(1, first_date)
  for helper in self.alive_instruments {
    dates.push(helper.pillar_date())
  }
  match self.additional_dates {
    Some(f) =>
      for date in f() {
        if date > first_date {
          dates.push(date)
        }
      }
    None => ()
  }
  dates.sort()
  let unique = Array::make(0, first_date)
  for date in dates {
    if unique.length() == 0 || unique[unique.length() - 1] != date {
      unique.push(date)
    }
  }
  @base.ql_require(
    unique.length() >=
    BootstrapCurve::interpolator_type(curve).required_points(),
    "GlobalBootstrap: not enough curve points for interpolation",
  )
  BootstrapCurve::set_dates(curve, unique)
  let times = unique.map(date => {
    @curvebase.TermStructure::time_from_reference(curve, date)
  })
  // The interpolation keeps the time samples passed to its factory. Refresh
  // them in place on a moving grid while retaining the calibrated coefficients.
  if self.interpolation_times.length() == times.length() {
    for i in 0..<times.length() {
      self.interpolation_times[i] = times[i]
    }
  } else {
    self.interpolation_times = times
  }
  BootstrapCurve::set_times(curve, self.interpolation_times)
  let mut max_date = unique[unique.length() - 1]
  for helper in self.alive_instruments {
    if helper.latest_relevant_date() > max_date {
      max_date = helper.latest_relevant_date()
    }
  }
  for helper in self.alive_additional_helpers {
    if helper.latest_relevant_date() > max_date {
      max_date = helper.latest_relevant_date()
    }
  }
  BootstrapCurve::set_max_date(curve, max_date)
  if !self.valid_curve ||
    BootstrapCurve::data(curve).length() != unique.length() {
    BootstrapCurve::set_data(
      curve,
      Array::make(
        unique.length(),
        BootstrapCurve::traits(curve).initial_value(curve),
      ),
    )
    self.valid_curve = false
  }
  self.initialized = true
}

///|
fn GlobalBootstrap::set_cost_function_argument(
  self : GlobalBootstrap,
  curve : &BootstrapCurve,
  x : @linear_algebra.QlArray,
) -> Unit raise {
  let n = BootstrapCurve::times(curve).length() - 1
  let data = self.interpolation_data
  for i in 0..<n {
    BootstrapCurve::traits(curve).update_guess(
      data,
      BootstrapCurve::transform_direct(curve, x[i], i + 1),
      i + 1,
    )
  }
  BootstrapCurve::set_data(curve, data)
  BootstrapCurve::interpolation(curve).update()
  match self.additional_variables {
    Some(vars) => {
      let tail = Array::make(x.length() - n, 0.0)
      for i in 0..<tail.length() {
        tail[i] = x[n + i]
      }
      vars.update(tail)
    }
    None => ()
  }
}

///|
fn GlobalBootstrap::evaluate_cost_function(
  self : GlobalBootstrap,
  curve : &BootstrapCurve,
) -> @linear_algebra.QlArray raise {
  let penalties = match self.additional_penalties {
    Some(f) =>
      f(BootstrapCurve::times(curve), BootstrapCurve::data(curve)).copy()
    None => []
  }
  let result = @linear_algebra.QlArray::new(
    self.alive_instruments.length() + penalties.length(),
  )
  for i in 0..<self.alive_instruments.length() {
    result.set(
      i,
      self.alive_instruments[i].quote_error() * self.alive_weights[i],
    )
  }
  for i in 0..<penalties.length() {
    result.set(self.alive_instruments.length() + i, penalties[i])
  }
  result
}

///|
/// Adapts a curve bootstrapper to the C++ contributor interface.
pub impl MultiCurveBootstrapContributor for GlobalBootstrap with fn set_parent_bootstrapper(
  self,
  bootstrapper,
) {
  self.parent = Some(bootstrapper)
}

///|
pub impl MultiCurveBootstrapContributor for GlobalBootstrap with fn setup_cost_function(
  self,
) raise {
  self.setup_cost_function(self.require_curve())
}

///|
pub impl MultiCurveBootstrapContributor for GlobalBootstrap with fn set_cost_function_argument(
  self,
  values,
) raise {
  let arguments = @linear_algebra.QlArray::new(values.length())
  for i in 0..<values.length() {
    arguments.set(i, values[i])
  }
  self.set_cost_function_argument(self.require_curve(), arguments)
}

///|
pub impl MultiCurveBootstrapContributor for GlobalBootstrap with fn evaluate_cost_function(
  self,
) raise {
  let values = self.evaluate_cost_function(self.require_curve())
  Array::makei(values.length(), i => values[i])
}

///|
pub impl MultiCurveBootstrapContributor for GlobalBootstrap with fn set_to_valid(
  self,
) {
  self.valid_curve = true
}
