// Ported from QuantLib v1.44 ql/experimental/math/hybridsimulatedannealing.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Andres Hernandez

///|
/// Local search frequency used by HybridSimulatedAnnealing.
pub(all) enum LocalOptimizeScheme {
  NoLocalOptimize
  EveryNewPoint
  EveryBestPoint
}

///|
pub impl Eq for LocalOptimizeScheme with fn equal(self, other) {
  match (self, other) {
    (NoLocalOptimize, NoLocalOptimize)
    | (EveryNewPoint, EveryNewPoint)
    | (EveryBestPoint, EveryBestPoint) => true
    _ => false
  }
}

///|
/// Current-point reset policy used by HybridSimulatedAnnealing.
pub(all) enum ResetScheme {
  NoResetScheme
  ResetToBestPoint
  ResetToOrigin
}

///|
pub impl Eq for ResetScheme with fn equal(self, other) {
  match (self, other) {
    (NoResetScheme, NoResetScheme)
    | (ResetToBestPoint, ResetToBestPoint)
    | (ResetToOrigin, ResetToOrigin) => true
    _ => false
  }
}

///|
/// Callbacks corresponding to the four C++ functor template arguments.
pub struct HybridSimulatedAnnealing[S, P, T, R] {
  priv sampler : (
    S,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
  ) -> Unit raise @base.QlError
  priv probability : (P, Double, Double, @linear_algebra.QlArray) -> Bool raise @base.QlError
  priv temperature : (
    T,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
  ) -> Unit raise @base.QlError
  priv reannealing : (
    R,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
    Double,
    @linear_algebra.QlArray,
  ) -> Unit raise @base.QlError
  priv set_problem : (R, @optimization.Problem) -> Unit
  priv sampler_state : S
  priv probability_state : P
  priv temperature_state : T
  priv reannealing_state : R
  priv start_temperature : Double
  priv end_temperature : Double
  priv reanneal_steps : Int32
  priv reset_scheme : ResetScheme
  priv reset_steps : Int32
  priv local_optimizer : &@optimization.OptimizationMethod?
  priv optimize_scheme : LocalOptimizeScheme
}

///|
pub fn[S, P, T, R] HybridSimulatedAnnealing::new(
  sampler_state : S,
  sampler : (
    S,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
  ) -> Unit raise @base.QlError,
  probability_state : P,
  probability : (P, Double, Double, @linear_algebra.QlArray) -> Bool raise @base.QlError,
  temperature_state : T,
  temperature : (
    T,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
  ) -> Unit raise @base.QlError,
  reannealing_state : R,
  reannealing : (
    R,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
    Double,
    @linear_algebra.QlArray,
  ) -> Unit raise @base.QlError,
  set_problem : (R, @optimization.Problem) -> Unit,
  start_temperature? : Double,
  end_temperature? : Double,
  reanneal_steps? : Int32,
  reset_scheme? : ResetScheme,
  reset_steps? : Int32,
  local_optimizer~ : &@optimization.OptimizationMethod? = Some(
    @optimization.LevenbergMarquardt::new(),
  ),
  optimize_scheme? : LocalOptimizeScheme,
) -> HybridSimulatedAnnealing[S, P, T, R] {
  let optimize_scheme = if local_optimizer is None {
    NoLocalOptimize
  } else {
    optimize_scheme.unwrap_or(EveryBestPoint)
  }
  {
    sampler,
    probability,
    temperature,
    reannealing,
    set_problem,
    sampler_state,
    probability_state,
    temperature_state,
    reannealing_state,
    start_temperature: start_temperature.unwrap_or(200.0),
    end_temperature: end_temperature.unwrap_or(0.01),
    reanneal_steps: if reanneal_steps.unwrap_or(50) == 0 {
      @base.QL_MAX_INTEGER
    } else {
      reanneal_steps.unwrap_or(50)
    },
    reset_scheme: reset_scheme.unwrap_or(ResetToBestPoint),
    reset_steps: if reset_steps.unwrap_or(150) == 0 {
      @base.QL_MAX_INTEGER
    } else {
      reset_steps.unwrap_or(150)
    },
    local_optimizer,
    optimize_scheme,
  }
}

///|
pub type GaussianSimulatedAnnealing = HybridSimulatedAnnealing[
  SamplerGaussian,
  ProbabilityBoltzmannDownhill,
  TemperatureExponential,
  ReannealingTrivial,
]

///|
pub type LogNormalSimulatedAnnealing = HybridSimulatedAnnealing[
  SamplerLogNormal,
  ProbabilityBoltzmannDownhill,
  TemperatureExponential,
  ReannealingTrivial,
]

///|
pub type MirrorGaussianSimulatedAnnealing = HybridSimulatedAnnealing[
  SamplerMirrorGaussian,
  ProbabilityBoltzmannDownhill,
  TemperatureExponential,
  ReannealingTrivial,
]

///|
pub type GaussianSimulatedReAnnealing = HybridSimulatedAnnealing[
  SamplerGaussian,
  ProbabilityBoltzmannDownhill,
  TemperatureExponential,
  ReannealingFiniteDifferences,
]

///|
pub type VeryFastSimulatedAnnealing = HybridSimulatedAnnealing[
  SamplerVeryFastAnnealing,
  ProbabilityBoltzmannDownhill,
  TemperatureVeryFastAnnealing,
  ReannealingTrivial,
]

///|
pub type VeryFastSimulatedReAnnealing = HybridSimulatedAnnealing[
  SamplerVeryFastAnnealing,
  ProbabilityBoltzmannDownhill,
  TemperatureVeryFastAnnealing,
  ReannealingFiniteDifferences,
]

///|
/// Runs the simulated annealing loop and commits the best point to the problem.
pub fn[S, P, T, R] HybridSimulatedAnnealing::minimize(
  self : HybridSimulatedAnnealing[S, P, T, R],
  problem : @optimization.Problem,
  end_criteria : @optimization.EndCriteria,
) -> @optimization.Type raise {
  problem.reset()
  (self.set_problem)(self.reannealing_state, problem)
  let starting_point = problem.current_value()
  let mut current_point = starting_point.copy()
  let mut best_point = starting_point.copy()
  let dimension = starting_point.length()
  let current_temperature = @linear_algebra.QlArray::new(
    dimension,
    fill=self.start_temperature,
  )
  let anneal_step = @linear_algebra.QlArray::new(dimension, fill=1.0)
  let mut new_point = starting_point.copy()
  let mut best_value = problem.value(best_point)
  let mut current_value = best_value
  let starting_value = best_value
  let mut iteration = 1
  let mut stationary = 1
  let mut reanneal_count = 1
  let mut reset_count = 1
  let mut temperature_breached = false
  while iteration <= end_criteria.max_iterations() &&
        stationary <= end_criteria.max_stationary_state_iterations() &&
        !temperature_breached {
    (self.sampler)(
      self.sampler_state,
      new_point,
      current_point,
      current_temperature,
    )
    try {
      let mut candidate_value = problem.value(new_point)
      let accepted = (self.probability)(
        self.probability_state,
        current_value,
        candidate_value,
        current_temperature,
      )
      if accepted && self.optimize_scheme == EveryNewPoint {
        problem.set_current_value(new_point)
        problem.set_function_value(candidate_value)
        match self.local_optimizer {
          Some(optimizer) =>
            ignore(
              @optimization.OptimizationMethod::minimize(
                optimizer, problem, end_criteria,
              ),
            )
          None => ()
        }
        new_point = problem.current_value()
        candidate_value = problem.function_value()
      }
      if accepted {
        current_point = new_point.copy()
        current_value = candidate_value
      }
      if candidate_value < best_value {
        if self.optimize_scheme == EveryBestPoint {
          problem.set_current_value(new_point)
          problem.set_function_value(candidate_value)
          match self.local_optimizer {
            Some(optimizer) =>
              ignore(
                @optimization.OptimizationMethod::minimize(
                  optimizer, problem, end_criteria,
                ),
              )
            None => ()
          }
          new_point = problem.current_value()
          candidate_value = problem.function_value()
        }
        best_value = candidate_value
        best_point = new_point.copy()
        stationary = 0
      }
    } catch {
      _ => ()
    }
    iteration += 1
    stationary += 1
    for i in 0..<anneal_step.length() {
      anneal_step[i] += 1.0
    }
    if reanneal_count == self.reanneal_steps {
      reanneal_count = 0
      (self.reannealing)(
        self.reannealing_state,
        anneal_step,
        current_point,
        current_value,
        current_temperature,
      )
    }
    reanneal_count += 1
    if reset_count == self.reset_steps {
      reset_count = 0
      match self.reset_scheme {
        NoResetScheme => ()
        ResetToOrigin => {
          current_point = starting_point.copy()
          current_value = starting_value
        }
        ResetToBestPoint => {
          current_point = best_point.copy()
          current_value = best_value
        }
      }
    }
    reset_count += 1
    (self.temperature)(
      self.temperature_state,
      current_temperature,
      current_temperature,
      anneal_step,
    )
    temperature_breached = true
    for i in 0..<current_temperature.length() {
      if !(current_temperature[i] < self.end_temperature) {
        temperature_breached = false
      }
    }
  }
  problem.set_current_value(best_point)
  problem.set_function_value(best_value)
  if iteration > end_criteria.max_iterations() {
    @optimization.MaxIterations
  } else if stationary > end_criteria.max_stationary_state_iterations() {
    @optimization.StationaryPoint
  } else {
    @optimization.None
  }
}

///|
pub impl[S, P, T, R] @optimization.OptimizationMethod for HybridSimulatedAnnealing[
  S,
  P,
  T,
  R,
] with fn minimize(self, problem, end_criteria) {
  HybridSimulatedAnnealing::minimize(self, problem, end_criteria)
}
