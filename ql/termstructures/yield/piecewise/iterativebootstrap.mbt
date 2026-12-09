// Ported from QuantLib v1.44 ql/termstructures/iterativebootstrap.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2011, 2015 Ferdinando Ametrano
// Copyright (C) 2007 Chris Kenyon
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2015 Paolo Mazzocchi

///|
/// Interpolator properties used by IterativeBootstrap. These correspond to
/// `Interpolator::global` and `Interpolator::requiredPoints` (C++ lines 78,
/// 136, 169, and 302).
pub(open) trait BootstrapInterpolator {
  /// C++ `Interpolator::global` (lines 78, 136, and 302).
  fn global(Self) -> Bool
  /// C++ `Interpolator::requiredPoints` (line 169).
  fn required_points(Self) -> Int32
  /// D0239. Supplies the interpolation factory for piecewise curves.
  fn factory(Self) -> @interpolations.InterpolationFactory
}

///|
/// The compile-time hooks supplied by `Curve::traits_type` in C++ (lines
/// 77, 161, 216, 251, 277, 287, 314, and 373). The explicit curve argument
/// carries the C++ `Curve*` context.
pub(open) trait BootstrapTraits {
  /// C++ `Traits::initialDate` (line 161).
  fn initial_date(Self, &BootstrapCurve) -> @time.Date raise @base.QlError
  /// C++ `Traits::initialValue` (line 216).
  fn initial_value(Self, &BootstrapCurve) -> Double
  /// C++ `Traits::minValueAfter` (line 277).
  fn min_value_after(Self, Int32, &BootstrapCurve, Bool, Int32) -> Double
  /// C++ `Traits::maxValueAfter` (line 277).
  fn max_value_after(Self, Int32, &BootstrapCurve, Bool, Int32) -> Double
  /// C++ `Traits::guess` (line 287).
  fn guess(Self, Int32, &BootstrapCurve, Bool, Int32) -> Double
  /// D0239, K0059. A curve query used to extrapolate the guess can fail.
  fn guess_checked(Self, Int32, &BootstrapCurve, Bool, Int32) -> Double raise @base.QlError = _
  /// C++ `Traits::updateGuess` (line 314).
  fn update_guess(Self, Array[Double], Double, Int32) -> Unit
  /// C++ `Traits::maxIterations` (line 251).
  fn max_iterations(Self) -> Int32
  /// C++ `Traits::globalGuess` where supported.
  fn global_guess(Self, &BootstrapCurve, Bool) -> (Array[Double], Bool)? = _
  /// C++ `Traits::transformDirect` where supported.
  fn transform_direct(Self, Double, Int32, &BootstrapCurve) -> Double = _
  /// C++ `Traits::transformInverse` where supported.
  fn transform_inverse(Self, Double, Int32, &BootstrapCurve) -> Double = _
}

///|
impl BootstrapTraits with fn guess_checked(
  self,
  i,
  curve,
  valid_data,
  first_alive_helper,
) raise @base.QlError {
  self.guess(i, curve, valid_data, first_alive_helper)
}

///|
impl BootstrapTraits with fn global_guess(_, _, _) {
  None
}

///|
impl BootstrapTraits with fn transform_direct(_, value, _, _) {
  value
}

///|
impl BootstrapTraits with fn transform_inverse(_, value, _, _) {
  value
}

///|
/// Local adapter for the protected members read or written by C++
/// `IterativeBootstrap` (lines 145-149, 158-216, 230-251, 262-314, and 357).
/// A curve package implements this alongside `@curvebase.TermStructure`.
/// Inherited `max_date` reads `maxDate_` (line 209), while inherited
/// `time_from_reference` supplies the calls at lines 180 and 188.
pub(open) trait BootstrapCurve: @curvebase.TermStructure {
  /// Returns a copy of C++ `instruments_`, sorted by `BootstrapHelperSorter`
  /// and registered by `setup` (lines 146, 149, 158).
  fn instruments(Self) -> Array[&@termstructures.BootstrapHelper]
  /// Writes the sorted C++ `instruments_` sequence (line 158).
  fn set_instruments(Self, Array[&@termstructures.BootstrapHelper]) -> Unit
  /// Returns a copy of C++ protected `dates_` (line 175, K0033).
  fn dates(Self) -> Array[@time.Date]
  /// Resizes and fills the C++ protected `dates_` sequence (lines 175-180).
  fn set_dates(Self, Array[@time.Date]) -> Unit
  /// Returns a copy of C++ protected `times_` (lines 176, 247, K0033).
  fn times(Self) -> Array[Double]
  /// Resizes and fills the C++ protected `times_` sequence (lines 176-180).
  fn set_times(Self, Array[Double]) -> Unit
  /// C++ `accuracy_` fallback to the term structure's accuracy (line 249).
  fn accuracy(Self) -> Double
  /// Writes C++ `maxDate_` (line 209).
  fn set_max_date(Self, @time.Date) -> Unit
  /// Returns a copy of C++ `data_` (lines 212, 248, 259, 369, K0033).
  fn data(Self) -> Array[Double]
  /// Writes C++ `data_` (lines 216, 314, 347).
  fn set_data(Self, Array[Double]) -> Unit
  /// Reads C++ `interpolation_` (lines 299-315).
  fn interpolation(Self) -> @interpolations.Interpolation
  /// Writes C++ `interpolation_` (lines 299, 307).
  fn set_interpolation(Self, @interpolations.Interpolation) -> Unit
  /// Reads C++ `interpolator_` (lines 299, 307). The factory binds to the
  /// supplied sample arrays so later updates see new times and data.
  fn interpolator(Self) -> @interpolations.InterpolationFactory
  /// C++ `Curve::interpolator_type` (line 78).
  fn interpolator_type(Self) -> &BootstrapInterpolator
  /// C++ `Curve::traits_type` (line 77).
  fn traits(Self) -> &BootstrapTraits
  /// C++ `moving_` state used by the global bootstrap setup path.
  fn moving(Self) -> Bool
  /// Registers an extra helper as an observable dependency.
  fn register_helper(Self, &@termstructures.BootstrapHelper) -> Unit raise @base.QlError
  /// Marks the curve calculated before a joint bootstrap.
  fn set_calculated(Self, Bool) -> Unit
  /// C++ `Traits::transformDirect` when available.
  fn transform_direct(Self, Double, Int32) -> Double
  /// C++ `Traits::transformInverse` when available.
  fn transform_inverse(Self, Double, Int32) -> Double
  /// C++ `Traits::globalGuess` when available.
  fn global_guess(Self, Bool) -> (Array[Double], Bool)?
}

///|
/// Returns the in-range value with the smallest absolute error. The range is
/// sampled at `steps` equal intervals, including both endpoints, as in the
/// C++ detail helper (lines 57-75).
fn dont_throw_fallback(
  error : &@solvers1d.SolverFunction,
  x_min : Double,
  x_max : Double,
  steps : Int32,
) -> Double raise {
  @base.ql_require(x_min < x_max, "Expected xMin to be less than xMax")
  let mut result = x_min
  let mut min_error = error.value(x_min).abs()
  let step_size = (x_max - x_min) / steps.to_double()
  for i in 1..<=steps {
    let x = x_min + step_size * i.to_double()
    let abs_error = error.value(x).abs()
    if abs_error < min_error {
      result = x
      min_error = abs_error
    }
  }
  result
}

///|
/// Universal piecewise-term-structure bootstrapper.
pub struct IterativeBootstrap {
  priv accuracy_ : Double
  priv min_value_ : Double
  priv max_value_ : Double
  priv max_attempts_ : Int32
  priv max_factor_ : Double
  priv min_factor_ : Double
  priv dont_throw_ : Bool
  priv dont_throw_steps_ : Int32
  priv max_evaluations_ : Int32
  priv mut ts_ : &BootstrapCurve?
  priv mut n_ : Int32
  priv first_solver_ : @solvers1d.Brent
  priv solver_ : @solvers1d.FiniteDifferenceNewtonSafe
  priv mut initialized_ : Bool
  priv mut valid_curve_ : Bool
  priv mut loop_required_ : Bool
  priv mut first_alive_helper_ : Int32
  priv mut alive_ : Int32
  priv mut interpolation_times_ : Array[Double]
  priv mut interpolation_data_ : Array[Double]
}

///|
/// Creates an iterative bootstrapper. Constructor parameters correspond to
/// the C++ constructor (lines 93-118).
pub fn IterativeBootstrap::new(
  accuracy? : Double,
  min_value? : Double,
  max_value? : Double,
  max_attempts~ : Int32 = 1,
  max_factor~ : Double = 2.0,
  min_factor~ : Double = 2.0,
  dont_throw~ : Bool = false,
  dont_throw_steps~ : Int32 = 10,
  max_evaluations~ : Int32 = 100,
) -> IterativeBootstrap raise @base.QlError {
  @base.ql_require(
    max_factor >= 1.0,
    "Expected that maxFactor would be at least 1.0 but got " +
    max_factor.to_string(),
  )
  @base.ql_require(
    min_factor >= 1.0,
    "Expected that minFactor would be at least 1.0 but got " +
    min_factor.to_string(),
  )
  let first_solver = @solvers1d.Brent::new()
  first_solver.set_max_evaluations(max_evaluations)
  let solver = @solvers1d.FiniteDifferenceNewtonSafe::new()
  solver.set_max_evaluations(max_evaluations)
  {
    accuracy_: accuracy.unwrap_or(@base.null()),
    min_value_: min_value.unwrap_or(@base.null()),
    max_value_: max_value.unwrap_or(@base.null()),
    max_attempts_: max_attempts,
    max_factor_: max_factor,
    min_factor_: min_factor,
    dont_throw_: dont_throw,
    dont_throw_steps_: dont_throw_steps,
    max_evaluations_: max_evaluations,
    ts_: None,
    n_: 0,
    first_solver_: first_solver,
    solver_: solver,
    initialized_: false,
    valid_curve_: false,
    loop_required_: false,
    first_alive_helper_: 0,
    alive_: 0,
    interpolation_times_: [],
    interpolation_data_: [],
  }
}

///|
/// Creates an unbound bootstrapper with the same configuration and fresh solvers.
pub fn IterativeBootstrap::copy_configuration(
  self : IterativeBootstrap,
) -> IterativeBootstrap raise @base.QlError {
  IterativeBootstrap::new(
    accuracy=self.accuracy_,
    min_value=self.min_value_,
    max_value=self.max_value_,
    max_attempts=self.max_attempts_,
    max_factor=self.max_factor_,
    min_factor=self.min_factor_,
    dont_throw=self.dont_throw_,
    dont_throw_steps=self.dont_throw_steps_,
    max_evaluations=self.max_evaluations_,
  )
}

///|
/// Attaches a curve and registers every helper for observable updates, matching
/// C++ `setup` (lines 144-152).
pub fn IterativeBootstrap::setup(
  self : IterativeBootstrap,
  ts : &BootstrapCurve,
) -> Unit raise @base.QlError {
  self.ts_ = Some(ts)
  let helpers = ts.instruments()
  self.n_ = helpers.length()
  @base.ql_require(self.n_ > 0, "no bootstrap helpers given")
  let curve_node = @observe.Observable::node(ts)
  for helper in helpers {
    curve_node.register_with_observables(@observe.Observable::node(helper))
  }
}

///|
/// Sorts instruments, removes expired helpers from the live range, and builds
/// the initial date/time vectors. This implements C++ `initialize` (lines
/// 156-219).
fn IterativeBootstrap::initialize(
  self : IterativeBootstrap,
) -> Unit raise @base.QlError {
  let ts = self.require_curve()
  let helpers = ts.instruments()
  let keyed = Array(capacity=helpers.length())
  for helper in helpers {
    keyed.push((helper.pillar_date(), helper))
  }
  keyed.sort_by((left, right) => {
    if left.0 < right.0 {
      -1
    } else if left.0 > right.0 {
      1
    } else {
      0
    }
  })
  let sorted = keyed.map(pair => pair.1)
  ts.set_instruments(sorted)
  let first_date = ts.traits().initial_date(ts)
  let helpers = ts.instruments()
  @base.ql_require(
    helpers[self.n_ - 1].pillar_date() > first_date,
    "all instruments expired",
  )
  self.first_alive_helper_ = 0
  while helpers[self.first_alive_helper_].pillar_date() <= first_date {
    self.first_alive_helper_ += 1
  }
  self.alive_ = self.n_ - self.first_alive_helper_
  let nodes = self.alive_ + 1
  let required_points = ts.interpolator_type().required_points()
  @base.ql_require(
    nodes >= required_points,
    "not enough alive instruments: " +
    self.alive_.to_string() +
    " provided, " +
    (required_points - 1).to_string() +
    " required",
  )
  let dates = Array::make(nodes, first_date)
  let times = Array::make(nodes, 0.0)
  times[0] = @curvebase.TermStructure::time_from_reference(ts, first_date)
  let mut max_date = first_date
  self.loop_required_ = ts.interpolator_type().global()
  for i in 1..<nodes {
    let helper = helpers[self.first_alive_helper_ + i - 1]
    let pillar_date = helper.pillar_date()
    dates[i] = pillar_date
    times[i] = @curvebase.TermStructure::time_from_reference(ts, pillar_date)
    @base.ql_require(
      dates[i - 1] != pillar_date,
      "more than one instrument with pillar " + Show::to_string(pillar_date),
    )
    let latest_relevant_date = helper.latest_relevant_date()
    @base.ql_require(
      latest_relevant_date > max_date,
      ordinal(self.first_alive_helper_ + i) +
      " instrument (pillar: " +
      Show::to_string(pillar_date) +
      ") has latestRelevantDate (" +
      Show::to_string(latest_relevant_date) +
      ") before or equal to previous instrument's latestRelevantDate (" +
      Show::to_string(max_date) +
      ")",
    )
    max_date = if pillar_date > latest_relevant_date {
      pillar_date
    } else {
      latest_relevant_date
    }
    if pillar_date < latest_relevant_date {
      self.loop_required_ = true
    }
  }
  ts.set_dates(dates)
  ts.set_times(times)
  ts.set_max_date(max_date)
  if !self.valid_curve_ || ts.data().length() != nodes {
    ts.set_data(Array::make(nodes, ts.traits().initial_value(ts)))
    self.valid_curve_ = false
  } else {
    // Keep the installed interpolation and its guesses. Its sample times
    // mirror the in-place changes to times_ in C++ (lines 174-188).
    for i in 0..<nodes {
      self.interpolation_times_[i] = times[i]
    }
  }
  self.initialized_ = true
}

///|
fn IterativeBootstrap::install_interpolation(
  self : IterativeBootstrap,
  ts : &BootstrapCurve,
  times : Array[Double],
  data : Array[Double],
) -> Unit raise @base.QlError {
  let interpolation = @interpolations.interpolate_without_update(
    ts.interpolator(),
    times,
    data,
  ) catch {
    error => {
      if !ts.interpolator_type().global() {
        raise error
      }
      @interpolations.Linear::interpolate(times, data, update=false)
    }
  }
  self.interpolation_times_ = times
  self.interpolation_data_ = data
  ts.set_interpolation(interpolation)
}

///|
/// Performs the iterative bootstrap. The root search and retry order follows
/// C++ `calculate` (lines 223-386).
pub fn IterativeBootstrap::calculate(self : IterativeBootstrap) -> Unit raise {
  let ts = self.require_curve()
  if !self.initialized_ || @curvebase.TermStructure::base(ts).moving {
    self.initialize()
  }
  let helpers = ts.instruments()
  for j in self.first_alive_helper_..<self.n_ {
    let helper = helpers[j]
    let quote = helper.quote().get()
    @base.ql_require(
      quote.is_valid(),
      ordinal(j + 1) +
      " instrument (maturity: " +
      Show::to_string(helper.maturity_date()) +
      ", pillar: " +
      Show::to_string(helper.pillar_date()) +
      ") has an invalid quote",
    )
    helper.set_term_structure(Some(ts))
  }
  let accuracy : Double = if !@base.is_null(self.accuracy_) {
    self.accuracy_
  } else {
    ts.accuracy()
  }
  let max_iterations = ts.traits().max_iterations() - 1
  let mut valid_data = self.valid_curve_
  let mut previous_data : Array[Double] = []
  let mut iteration = 0
  while true {
    if self.loop_required_ && valid_data {
      previous_data = ts.data()
    }
    let min_values = Array::make(self.alive_ + 1, @base.null())
    let max_values = Array::make(self.alive_ + 1, @base.null())
    let attempts = Array::make(self.alive_ + 1, 1)
    let mut i = 1
    let mut j = self.first_alive_helper_
    while j < self.n_ {
      let mut min = min_values[i]
      let mut max = max_values[i]
      if @base.is_null(min) {
        min = if !@base.is_null(self.min_value_) {
          self.min_value_
        } else {
          ts
          .traits()
          .min_value_after(i, ts, valid_data, self.first_alive_helper_)
        }
        max = if !@base.is_null(self.max_value_) {
          self.max_value_
        } else {
          ts
          .traits()
          .max_value_after(i, ts, valid_data, self.first_alive_helper_)
        }
      } else {
        min = if min < 0.0 {
          min * self.min_factor_
        } else {
          min / self.min_factor_
        }
        max = if max > 0.0 {
          max * self.max_factor_
        } else {
          max / self.max_factor_
        }
      }
      min_values[i] = min
      max_values[i] = max
      let mut guess = ts
        .traits()
        .guess_checked(i, ts, valid_data, self.first_alive_helper_)
      if guess >= max {
        guess = max - (max - min) / 5.0
      } else if guess <= min {
        guess = min + (max - min) / 5.0
      }
      if !valid_data {
        self.install_interpolation(
          ts,
          ts.times()[0:i + 1].to_owned(),
          ts.data()[0:i + 1].to_owned(),
        )
      }
      let helper = helpers[j]
      let error = BootstrapErrorFunction::{
        ts,
        helper,
        traits: ts.traits(),
        index: i,
        interpolation_data: self.interpolation_data_,
      }
      let mut retry = false
      try {
        if valid_data {
          let _ = self.solver_.solve_with_bracket(
            error, accuracy, guess, min, max,
          )
        } else {
          let _ = self.first_solver_.solve_with_bracket(
            error, accuracy, guess, min, max,
          )
        }
      } catch {
        _failure => {
          if self.valid_curve_ {
            self.valid_curve_ = false
            self.initialized_ = false
            self.calculate()
            return
          }
          if attempts[i] < self.max_attempts_ {
            attempts[i] += 1
            min_values[i] = min
            max_values[i] = max
            retry = true
          } else if self.dont_throw_ {
            let fallback_value = dont_throw_fallback(
              error,
              min,
              max,
              self.dont_throw_steps_,
            )
            let fallback_data = ts.data()
            // The scan already applied the traits' trial side effects.
            fallback_data[i] = fallback_value
            error.update_data(fallback_data)
          } else {
            @base.ql_fail(
              ordinal(iteration + 1) +
              " iteration: failed at " +
              ordinal(i) +
              " alive instrument, pillar " +
              Show::to_string(helper.pillar_date()) +
              ", maturity " +
              Show::to_string(helper.maturity_date()) +
              ", reference date " +
              Show::to_string(ts.dates()[0]) +
              ": bootstrap solver failed",
            )
          }
        }
      }
      if !retry {
        i += 1
        j += 1
      }
    }
    if !self.loop_required_ {
      break
    }
    let mut change = 0.0
    if valid_data {
      let current_data = ts.data()
      for k in 1..<=self.alive_ {
        let difference = (current_data[k] - previous_data[k]).abs()
        if difference > change {
          change = difference
        }
      }
      if change <= accuracy {
        break
      }
    }
    if iteration == max_iterations {
      if self.dont_throw_ {
        break
      }
      @base.ql_fail(
        "convergence not reached after " +
        iteration.to_string() +
        " iterations; last improvement " +
        change.to_string() +
        ", required accuracy " +
        accuracy.to_string(),
      )
    }
    valid_data = true
    iteration += 1
  }
  self.valid_curve_ = true
}

///|
fn IterativeBootstrap::require_curve(
  self : IterativeBootstrap,
) -> &BootstrapCurve raise @base.QlError {
  match self.ts_ {
    Some(ts) => ts
    None => @base.ql_fail("bootstrap curve has not been set up")
  }
}

///|
priv struct BootstrapErrorFunction {
  ts : &BootstrapCurve
  helper : &@termstructures.BootstrapHelper
  traits : &BootstrapTraits
  index : Int32
  interpolation_data : Array[Double]
}

///|
fn BootstrapErrorFunction::update_data(
  self : BootstrapErrorFunction,
  data : Array[Double],
) -> Unit raise @base.QlError {
  self.ts.set_data(data)
  // The interpolation holds the active prefix by reference. A traits hook
  // can change earlier nodes as well as the pillar being solved.
  for i in 0..<self.interpolation_data.length() {
    self.interpolation_data[i] = data[i]
  }
  self.ts.interpolation().update()
}

///|
impl @solvers1d.SolverFunction for BootstrapErrorFunction with fn value(
  self,
  guess,
) raise {
  let data = self.ts.data()
  self.traits.update_guess(data, guess, self.index)
  self.update_data(data)
  self.helper.quote_error()
}

///|
impl @solvers1d.SolverFunction for BootstrapErrorFunction with fn derivative(
  _,
  _,
) {
  None
}

///|
fn ordinal(n : Int32) -> String {
  match n % 10 {
    1 if n % 100 != 11 => n.to_string() + "st"
    2 if n % 100 != 12 => n.to_string() + "nd"
    3 if n % 100 != 13 => n.to_string() + "rd"
    _ => n.to_string() + "th"
  }
}
