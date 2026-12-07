// Ported from QuantLib v1.44 ql/methods/montecarlo/longstaffschwartzpathpricer.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Klaus Spanderen
// Copyright (C) 2015 Peter Caspers
// Copyright (C) 2015 Thema Consulting SA

///|
/// Path value-copy operation required while collecting calibration paths.
pub(open) trait LongstaffSchwartzPathType {
  fn copy_path(Self) -> Self raise @base.QlError
}

///|
/// Copies scalar paths so calibration owns a snapshot of each supplied path.
pub impl LongstaffSchwartzPathType for Path with fn copy_path(path) raise {
  Path::new(
    path.time_grid(),
    values=@linear_algebra.QlArray::from_iter(path.begin()),
  )
}

///|
/// Copies multi-asset paths so calibration owns a snapshot of each supplied path.
pub impl LongstaffSchwartzPathType for MultiPath with fn copy_path(path) raise {
  let paths : Array[Path] = []
  for i in 0..<path.asset_number() {
    paths.push(LongstaffSchwartzPathType::copy_path(path[i]))
  }
  MultiPath::from_paths(paths)
}

///|
/// State exposed to subclasses of the Longstaff-Schwartz path pricer.
/// These fields correspond to protected members in the C++ base class.
pub struct LongstaffSchwartzPathPricerBase[PathType, StateType] {
  mut calibration_phase : Bool
  path_pricer : EarlyExercisePathPricer[PathType, StateType, Int32, Double]
  exercise_probability : @statistics.IncrementalStatistics
  coefficients : Array[Array[Double]]
  discount_factors : Array[Double]
  mut paths : Array[PathType]
  basis_functions : Array[(StateType) -> Double raise]
  len : Int32
  post_processing : (Int32, Array[StateType], Array[Double], Array[Double]) -> Unit raise
}

///|
/// Creates the shared state used by Longstaff-Schwartz pricer implementations.
pub fn[PathType, StateType : EarlyExerciseState] LongstaffSchwartzPathPricerBase::new(
  times : @lattice.TimeGrid,
  path_pricer : EarlyExercisePathPricer[PathType, StateType, Int32, Double],
  term_structure : &@yield.YieldTermStructure,
  post_processing? : (Int32, Array[StateType], Array[Double], Array[Double]) -> Unit raise,
) -> LongstaffSchwartzPathPricerBase[PathType, StateType] raise {
  let len = times.size()
  @base.ql_require(len >= 2, "at least two time points are required")
  let discount_factors = Array::make(len - 1, 0.0)
  for i in 0..<(len - 1) {
    discount_factors[i] = term_structure.discount_time(times[i + 1]) /
      term_structure.discount_time(times[i])
  }
  let basis_functions = path_pricer.basis_system()
  let coefficients : Array[Array[Double]] = Array::make(len - 2, [])
  let post_processing = match post_processing {
    Some(callback) => callback
    None =>
      fn(
        _time : Int32,
        _states : Array[StateType],
        _prices : Array[Double],
        _exercise_values : Array[Double],
      ) {

      }
  }
  {
    calibration_phase: true,
    path_pricer,
    exercise_probability: @statistics.IncrementalStatistics::new(),
    coefficients,
    discount_factors,
    paths: [],
    basis_functions,
    len,
    post_processing,
  }
}

///|
/// Base state for Longstaff-Schwartz path pricing.
/// The callback represents the C++ protected virtual `post_processing` hook.
pub struct LongstaffSchwartzPathPricer[PathType, StateType] {
  base : LongstaffSchwartzPathPricerBase[PathType, StateType]
}

///|
/// Creates a Longstaff-Schwartz pricer using the supplied exercise pricer and yield curve.
pub fn[PathType : LongstaffSchwartzPathType, StateType : EarlyExerciseState] LongstaffSchwartzPathPricer::new(
  times : @lattice.TimeGrid,
  path_pricer : EarlyExercisePathPricer[PathType, StateType, Int32, Double],
  term_structure : &@yield.YieldTermStructure,
  post_processing? : (Int32, Array[StateType], Array[Double], Array[Double]) -> Unit raise,
) -> LongstaffSchwartzPathPricer[PathType, StateType] raise {
  {
    base: LongstaffSchwartzPathPricerBase::new(
      times,
      path_pricer,
      term_structure,
      post_processing?,
    ),
  }
}

///|
/// Prices a path, collecting it during calibration and using the fitted policy afterward.
pub fn[PathType : LongstaffSchwartzPathType, StateType : EarlyExerciseState] LongstaffSchwartzPathPricer::call(
  self : LongstaffSchwartzPathPricer[PathType, StateType],
  path : PathType,
) -> Double raise {
  let state = self.base
  if state.calibration_phase {
    state.paths.push(LongstaffSchwartzPathType::copy_path(path))
    0.0
  } else {
    let mut price = state.path_pricer.call(path, state.len - 1)
    let mut exercised = price > 0.0
    for i = state.len - 2; i > 0; i = i - 1 {
      price *= state.discount_factors[i]
      let exercise = state.path_pricer.call(path, i)
      if exercise > 0.0 {
        let exercise_state = state.path_pricer.state(path, i)
        let mut continuation_value = 0.0
        for l in 0..<state.basis_functions.length() {
          continuation_value += state.coefficients[i - 1][l] *
            state.basis_functions[l](exercise_state)
        }
        if continuation_value < exercise {
          price = exercise
          exercised = true
        }
      }
    }
    state.exercise_probability.add(if exercised { 1.0 } else { 0.0 })
    price * state.discount_factors[0]
  }
}

///|
/// Calibrates continuation values from the paths collected during the calibration phase.
pub fn[PathType, StateType : EarlyExerciseState] LongstaffSchwartzPathPricer::calibrate(
  self : LongstaffSchwartzPathPricer[PathType, StateType],
) -> Unit raise {
  let state = self.base
  let number_of_paths = state.paths.length()
  let prices = Array::make(number_of_paths, 0.0)
  let exercise_values = Array::make(number_of_paths, 0.0)
  let states : Array[StateType] = []
  for j in 0..<number_of_paths {
    states.push(state.path_pricer.state(state.paths[j], state.len - 1))
    prices[j] = state.path_pricer.call(state.paths[j], state.len - 1)
    exercise_values[j] = prices[j]
  }
  (state.post_processing)(
    state.len - 1,
    states.copy(),
    prices.copy(),
    exercise_values.copy(),
  )

  for i = state.len - 2; i > 0; i = i - 1 {
    let regression_states : Array[StateType] = []
    let regression_targets : Array[Double] = []
    let mut regression_state_index = 0
    for j in 0..<number_of_paths {
      exercise_values[j] = state.path_pricer.call(state.paths[j], i)
      if exercise_values[j] > 0.0 {
        regression_states.push(state.path_pricer.state(state.paths[j], i))
        regression_targets.push(state.discount_factors[i] * prices[j])
      }
    }
    if state.basis_functions.length() <= regression_states.length() {
      let regression = @linear_algebra.GeneralLinearLeastSquares::new(
        regression_states,
        regression_targets,
        state.basis_functions,
      )
      state.coefficients[i - 1] = Array::from_iter(
        regression.coefficients().iter(),
      )
    } else {
      state.coefficients[i - 1] = Array::make(
        state.basis_functions.length(),
        0.0,
      )
    }

    let post_states : Array[StateType] = []
    for j in 0..<number_of_paths {
      prices[j] *= state.discount_factors[i]
      if exercise_values[j] > 0.0 {
        let mut continuation_value = 0.0
        for l in 0..<state.basis_functions.length() {
          continuation_value += state.coefficients[i - 1][l] *
            state.basis_functions[l](regression_states[regression_state_index])
        }
        if continuation_value < exercise_values[j] {
          prices[j] = exercise_values[j]
        }
        regression_state_index += 1
      }
      post_states.push(state.path_pricer.state(state.paths[j], i))
    }
    (state.post_processing)(
      i,
      post_states,
      prices.copy(),
      exercise_values.copy(),
    )
  }
  self.base.paths = []
  self.base.calibration_phase = false
}

///|
/// Returns the estimated probability of early exercise after calibration.
pub fn[PathType, StateType] LongstaffSchwartzPathPricer::exercise_probability(
  self : LongstaffSchwartzPathPricer[PathType, StateType],
) -> Double raise {
  self.base.exercise_probability.mean()
}
