// Ported from QuantLib v1.44 `test-suite/solvers.cpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2012 StatPro Italia srl

///|
struct F1 {}

///|
impl SolverFunction for F1 with fn value(_, x) {
  x * x - 1.0
}

///|
impl SolverFunction for F1 with fn derivative(_, x) {
  Some(2.0 * x)
}

///|
impl HalleyFunction for F1 with fn second_derivative(_, _) {
  2.0
}

///|
struct F2 {}

///|
impl SolverFunction for F2 with fn value(_, x) {
  1.0 - x * x
}

///|
impl SolverFunction for F2 with fn derivative(_, x) {
  Some(-2.0 * x)
}

///|
impl HalleyFunction for F2 with fn second_derivative(_, _) {
  -2.0
}

///|
struct F3 {}

///|
impl SolverFunction for F3 with fn value(_, x) {
  let u = x - 1.0
  let u2 = u * u
  let u3 = u * u2
  let u5 = u3 * u2
  let u7 = u5 * u2
  let u9 = u7 * u2
  let u11 = u9 * u2
  u - u3 / 3.0 + u5 / 5.0 - u7 / 7.0 + u9 / 9.0 - u11 / 11.0
}

///|
impl SolverFunction for F3 with fn derivative(_, x) {
  let u = x - 1.0
  Some(1.0 / (1.0 + u * u))
}

///|
impl HalleyFunction for F3 with fn second_derivative(_, x) {
  let u = x - 1.0
  -2.0 * u / ((1.0 + u * u) * (1.0 + u * u))
}

///|
struct Probe {
  mut last_x : Double
  offset : Double
}

///|
impl SolverFunction for Probe with fn value(self, x) {
  self.last_x = x
  self.offset - x * x
}

///|
impl SolverFunction for Probe with fn derivative(_, x) {
  Some(2.0 * x)
}

///|
impl HalleyFunction for Probe with fn second_derivative(_, _) {
  2.0
}

///|
fn case_function(case : Int32) -> &SolverFunction {
  if case == 0 {
    let function : &SolverFunction = F1::{ }
    function
  } else if case == 1 {
    let function : &SolverFunction = F2::{ }
    function
  } else {
    let function : &SolverFunction = F3::{ }
    function
  }
}

///|
fn check_case_root(root : Double, accuracy : Double) -> Unit raise {
  assert_true((root - 1.0).abs() <= accuracy)
}

///|
fn check_solver_cases(
  solve_step : (Int32, Double, Double, Double) -> Double raise,
  solve_bracket : (Int32, Double, Double, Double, Double) -> Double raise,
  solve_probe_step : (Probe, Double, Double, Double) -> Double raise,
  solve_probe_bracket : (Probe, Double, Double, Double, Double) -> Double raise,
  last_call_accuracy : Double?,
) -> Unit raise {
  for case in [0, 1] {
    for guess in [0.5, 1.5] {
      for accuracy in [1.0e-4, 1.0e-6, 1.0e-8] {
        check_case_root(solve_step(case, accuracy, guess, 0.1), accuracy)
        check_case_root(
          solve_bracket(case, accuracy, guess, 0.0, 2.0),
          accuracy,
        )
      }
    }
  }
  for accuracy in [1.0e-4, 1.0e-6, 1.0e-8] {
    check_case_root(solve_step(2, accuracy, 1.00001, 0.1), accuracy)
  }
  match last_call_accuracy {
    Some(accuracy) => {
      let mins = [3.0, 2.25, 1.5, 1.0]
      let maxs = [7.0, 5.75, 4.5, 3.0]
      let steps = [0.2, 0.2, 0.1, 0.1]
      let offsets = [25.0, 11.0, 5.0, 1.0]
      let guesses = [4.5, 4.5, 2.5, 2.5]
      for i in 0..<4 {
        let probe = Probe::{ last_x: 0.0, offset: offsets[i], }
        let root = solve_probe_step(probe, accuracy, guesses[i], steps[i])
        assert_true((root - probe.last_x).abs() <= 2.0 * @base.QL_EPSILON)
        let bracket_probe = Probe::{ last_x: 0.0, offset: offsets[i], }
        let bracket_root = solve_probe_bracket(
          bracket_probe,
          accuracy,
          guesses[i],
          mins[i],
          maxs[i],
        )
        assert_true(
          (bracket_root - bracket_probe.last_x).abs() <= 2.0 * @base.QL_EPSILON,
        )
      }
    }
    None => ()
  }
}

///|
test "solvers.cpp::testBisection" {
  let solver = Bisection::new()
  check_solver_cases(
    fn(case, accuracy, guess, step) {
      solver.solve_with_step(case_function(case), accuracy, guess, step)
    },
    fn(case, accuracy, guess, x_min, x_max) {
      solver.solve_with_bracket(
        case_function(case),
        accuracy,
        guess,
        x_min,
        x_max,
      )
    },
    fn(probe, accuracy, guess, step) {
      let f : &SolverFunction = probe
      solver.solve_with_step(f, accuracy, guess, step)
    },
    fn(probe, accuracy, guess, x_min, x_max) {
      let f : &SolverFunction = probe
      solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
    },
    Some(1.0e-6),
  )
}

///|
test "solvers.cpp::testBrent" {
  let solver = Brent::new()
  check_solver_cases(
    fn(case, accuracy, guess, step) {
      solver.solve_with_step(case_function(case), accuracy, guess, step)
    },
    fn(case, accuracy, guess, x_min, x_max) {
      solver.solve_with_bracket(
        case_function(case),
        accuracy,
        guess,
        x_min,
        x_max,
      )
    },
    fn(probe, accuracy, guess, step) {
      let f : &SolverFunction = probe
      solver.solve_with_step(f, accuracy, guess, step)
    },
    fn(probe, accuracy, guess, x_min, x_max) {
      let f : &SolverFunction = probe
      solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
    },
    Some(1.0e-6),
  )
}

///|
test "solvers.cpp::testFalsePosition" {
  let solver = FalsePosition::new()
  check_solver_cases(
    fn(case, accuracy, guess, step) {
      solver.solve_with_step(case_function(case), accuracy, guess, step)
    },
    fn(case, accuracy, guess, x_min, x_max) {
      solver.solve_with_bracket(
        case_function(case),
        accuracy,
        guess,
        x_min,
        x_max,
      )
    },
    fn(probe, accuracy, guess, step) {
      let f : &SolverFunction = probe
      solver.solve_with_step(f, accuracy, guess, step)
    },
    fn(probe, accuracy, guess, x_min, x_max) {
      let f : &SolverFunction = probe
      solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
    },
    Some(1.0e-6),
  )
}

///|
test "solvers.cpp::testFiniteDifferenceNewtonSafe" {
  let solver = FiniteDifferenceNewtonSafe::new()
  check_solver_cases(
    fn(case, accuracy, guess, step) {
      solver.solve_with_step(case_function(case), accuracy, guess, step)
    },
    fn(case, accuracy, guess, x_min, x_max) {
      solver.solve_with_bracket(
        case_function(case),
        accuracy,
        guess,
        x_min,
        x_max,
      )
    },
    fn(probe, accuracy, guess, step) {
      let f : &SolverFunction = probe
      solver.solve_with_step(f, accuracy, guess, step)
    },
    fn(probe, accuracy, guess, x_min, x_max) {
      let f : &SolverFunction = probe
      solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
    },
    None,
  )
}

///|
test "solvers.cpp::testHalley" {
  let solver = Halley::new()
  check_halley_cases(solver)
}

///|
fn check_halley_cases(solver : Halley) -> Unit raise {
  for case in [0, 1] {
    for guess in [0.5, 1.5] {
      for accuracy in [1.0e-4, 1.0e-6, 1.0e-8] {
        check_halley_root(
          solver.solve_with_step(halley_case(case), accuracy, guess, 0.1),
          accuracy,
        )
        check_halley_root(
          solver.solve_with_bracket(
            halley_case(case),
            accuracy,
            guess,
            0.0,
            2.0,
          ),
          accuracy,
        )
      }
    }
  }
  for accuracy in [1.0e-4, 1.0e-6, 1.0e-8] {
    check_halley_root(
      solver.solve_with_step(halley_case(2), accuracy, 1.00001, 0.1),
      accuracy,
    )
  }
  let mins = [3.0, 2.25, 1.5, 1.0]
  let maxs = [7.0, 5.75, 4.5, 3.0]
  let steps = [0.2, 0.2, 0.1, 0.1]
  let offsets = [25.0, 11.0, 5.0, 1.0]
  let guesses = [4.5, 4.5, 2.5, 2.5]
  for i in 0..<4 {
    let probe = Probe::{ last_x: 0.0, offset: offsets[i], }
    let function : &HalleyFunction = probe
    let root = solver.solve_with_step(function, 1.0e-6, guesses[i], steps[i])
    assert_true((root - probe.last_x).abs() <= 2.0 * @base.QL_EPSILON)
    let bracket_probe = Probe::{ last_x: 0.0, offset: offsets[i], }
    let bracket_function : &HalleyFunction = bracket_probe
    let bracket_root = solver.solve_with_bracket(
      bracket_function,
      1.0e-6,
      guesses[i],
      mins[i],
      maxs[i],
    )
    assert_true(
      (bracket_root - bracket_probe.last_x).abs() <= 2.0 * @base.QL_EPSILON,
    )
  }
}

///|
fn halley_case(case : Int32) -> &HalleyFunction {
  if case == 0 {
    let function : &HalleyFunction = F1::{ }
    function
  } else if case == 1 {
    let function : &HalleyFunction = F2::{ }
    function
  } else {
    let function : &HalleyFunction = F3::{ }
    function
  }
}

///|
fn check_halley_root(root : Double, accuracy : Double) -> Unit raise {
  assert_true((root - 1.0).abs() <= accuracy)
}

///|
test "solvers.cpp::testNewton" {
  let solver = Newton::new()
  check_solver_cases(
    fn(case, accuracy, guess, step) {
      solver.solve_with_step(case_function(case), accuracy, guess, step)
    },
    fn(case, accuracy, guess, x_min, x_max) {
      solver.solve_with_bracket(
        case_function(case),
        accuracy,
        guess,
        x_min,
        x_max,
      )
    },
    fn(probe, accuracy, guess, step) {
      let f : &SolverFunction = probe
      solver.solve_with_step(f, accuracy, guess, step)
    },
    fn(probe, accuracy, guess, x_min, x_max) {
      let f : &SolverFunction = probe
      solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
    },
    Some(1.0e-12),
  )
}

///|
test "solvers.cpp::testNewtonSafe" {
  let solver = NewtonSafe::new()
  check_solver_cases(
    fn(case, accuracy, guess, step) {
      solver.solve_with_step(case_function(case), accuracy, guess, step)
    },
    fn(case, accuracy, guess, x_min, x_max) {
      solver.solve_with_bracket(
        case_function(case),
        accuracy,
        guess,
        x_min,
        x_max,
      )
    },
    fn(probe, accuracy, guess, step) {
      let f : &SolverFunction = probe
      solver.solve_with_step(f, accuracy, guess, step)
    },
    fn(probe, accuracy, guess, x_min, x_max) {
      let f : &SolverFunction = probe
      solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
    },
    Some(1.0e-9),
  )
}

///|
test "solvers.cpp::testRidder" {
  let solver = Ridder::new()
  check_solver_cases(
    fn(case, accuracy, guess, step) {
      solver.solve_with_step(case_function(case), accuracy, guess, step)
    },
    fn(case, accuracy, guess, x_min, x_max) {
      solver.solve_with_bracket(
        case_function(case),
        accuracy,
        guess,
        x_min,
        x_max,
      )
    },
    fn(probe, accuracy, guess, step) {
      let f : &SolverFunction = probe
      solver.solve_with_step(f, accuracy, guess, step)
    },
    fn(probe, accuracy, guess, x_min, x_max) {
      let f : &SolverFunction = probe
      solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
    },
    Some(1.0e-6),
  )
}

///|
test "solvers.cpp::testSecant" {
  let solver = Secant::new()
  check_solver_cases(
    fn(case, accuracy, guess, step) {
      solver.solve_with_step(case_function(case), accuracy, guess, step)
    },
    fn(case, accuracy, guess, x_min, x_max) {
      solver.solve_with_bracket(
        case_function(case),
        accuracy,
        guess,
        x_min,
        x_max,
      )
    },
    fn(probe, accuracy, guess, step) {
      let f : &SolverFunction = probe
      solver.solve_with_step(f, accuracy, guess, step)
    },
    fn(probe, accuracy, guess, x_min, x_max) {
      let f : &SolverFunction = probe
      solver.solve_with_bracket(f, accuracy, guess, x_min, x_max)
    },
    Some(1.0e-6),
  )
}
