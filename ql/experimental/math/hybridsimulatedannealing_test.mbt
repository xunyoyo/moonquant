// Ported from QuantLib v1.44 test-suite/optimizers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2012 Ralph Schreyer
// Copyright (C) 2012 Mateusz Kapturski

///|
fn annealing_run_test(
  max_iterations : Int32,
  max_stationary : Int32,
  staged_cooling : Bool,
  improve : Bool,
) -> (@optimization.Type, Int32) raise {
  let cost = @optimization.SimpleCostFunction::new(point => point.copy())
  let problem = @optimization.Problem::new(
    cost,
    @optimization.NoConstraint::new(),
    initial_value=@linear_algebra.QlArray::new(2, fill=1.0),
  )
  let criteria = @optimization.EndCriteria::new(
    max_iterations, max_stationary, 1.0e-8, 1.0e-8, 1.0e-8,
  )
  let sampler = (
    _state : Unit,
    output : @linear_algebra.QlArray,
    current : @linear_algebra.QlArray,
    _temperature : @linear_algebra.QlArray,
  ) => {
    @base.ql_require(true, "")
    for i in 0..<2 {
      output.set(i, if improve { current[i] / 2.0 } else { current[i] })
    }
  }
  let probability = (
    _state : Unit,
    _current : Double,
    _proposed : Double,
    _temperature : @linear_algebra.QlArray,
  ) => {
    @base.ql_require(true, "")
    improve
  }
  let temperature = (
    _state : Unit,
    output : @linear_algebra.QlArray,
    current : @linear_algebra.QlArray,
    steps : @linear_algebra.QlArray,
  ) => {
    @base.ql_require(true, "")
    for i in 0..<2 {
      output.set(
        i,
        if staged_cooling && steps[0] <= 2.0 && i == 1 {
          0.5
        } else if staged_cooling {
          0.0
        } else {
          current[i]
        },
      )
    }
  }
  let annealer = HybridSimulatedAnnealing::new(
    (),
    sampler,
    (),
    probability,
    (),
    temperature,
    (),
    (
      _state : Unit,
      _steps : @linear_algebra.QlArray,
      _current : @linear_algebra.QlArray,
      _value : Double,
      _temperature : @linear_algebra.QlArray,
    ) => (),
    (_state, _problem) => (),
    start_temperature=1.0,
    end_temperature=0.5,
    reanneal_steps=0,
    reset_scheme=NoResetScheme,
    reset_steps=0,
    local_optimizer=None,
    optimize_scheme=NoLocalOptimize,
  )
  let result = @optimization.OptimizationMethod::minimize(
    annealer, problem, criteria,
  )
  (result, problem.function_evaluation())
}

///|
test "optimizers.cpp::testHybridSimulatedAnnealingTemperatureTermination" {
  let result = annealing_run_test(100, 50, true, false)
  match result.0 {
    @optimization.None => ()
    _ => abort("unexpected hybrid annealing end state")
  }
  assert_eq(result.1, 3)
}

///|
test "optimizers.cpp::testHybridSimulatedAnnealingIterationTermination" {
  let result = annealing_run_test(3, 2, false, true)
  match result.0 {
    @optimization.MaxIterations => ()
    _ => abort("unexpected hybrid annealing end state")
  }
  assert_eq(result.1, 4)
}

///|
test "optimizers.cpp::testHybridSimulatedAnnealingStationaryTermination" {
  let result = annealing_run_test(100, 2, false, false)
  match result.0 {
    @optimization.StationaryPoint => ()
    _ => abort("unexpected hybrid annealing end state")
  }
  assert_eq(result.1, 3)
}

///|
priv struct NestedOptimizationCost {}

///|
impl @optimization.CostFunction for NestedOptimizationCost with fn value(_, _) {
  1.0
}

///|
impl @optimization.CostFunction for NestedOptimizationCost with fn values(_, _) {
  let inner = OptimizerObjective::{
    evaluate: point => {
      @base.ql_require(
        point.length() == 1,
        "independent variable must be 1 dimensional",
      )
      1.0 + point[0] + point[0] * point[0]
    },
    repeated_values: false,
  }
  let inner_problem = @optimization.Problem::new(
    inner,
    @optimization.NoConstraint::new(),
    initial_value=@linear_algebra.QlArray::new(1, fill=100.0),
  )
  let criteria = @optimization.EndCriteria::new(
    1000, 100, 1.0e-5, 1.0e-5, 1.0e-5,
  )
  let optimizer = @optimization.LevenbergMarquardt::new()
  ignore(
    @optimization.OptimizationMethod::minimize(
      optimizer, inner_problem, criteria,
    ),
  )
  @linear_algebra.QlArray::new(1)
}

///|
test "optimizers.cpp::nestedOptimizationTest" {
  let problem = @optimization.Problem::new(
    NestedOptimizationCost::{ },
    @optimization.NoConstraint::new(),
    initial_value=@linear_algebra.QlArray::new(1),
  )
  let criteria = @optimization.EndCriteria::new(
    1000, 100, 1.0e-5, 1.0e-5, 1.0e-5,
  )
  ignore(
    @optimization.OptimizationMethod::minimize(
      @optimization.LevenbergMarquardt::new(),
      problem,
      criteria,
    ),
  )
  assert_true(problem.function_evaluation() > 0)
}
