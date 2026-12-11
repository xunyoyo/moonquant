// Ported from QuantLib v1.44 test-suite/optimizers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2012 Ralph Schreyer
// Copyright (C) 2012 Mateusz Kapturski

///|
priv struct OptimizerObjective {
  evaluate : (@linear_algebra.QlArray) -> Double raise
  repeated_values : Bool
}

///|
impl @optimization.CostFunction for OptimizerObjective with fn value(self, x) {
  (self.evaluate)(x)
}

///|
impl @optimization.CostFunction for OptimizerObjective with fn values(self, x) {
  @linear_algebra.QlArray::new(
    if self.repeated_values {
      x.length()
    } else {
      1
    },
    fill=(self.evaluate)(x),
  )
}

///|
priv struct OptimizerWeightedQuadratic {
  center : Array[Double]
  weights : Array[Double]
}

///|
impl @optimization.CostFunction for OptimizerWeightedQuadratic with fn value(
  self,
  x,
) {
  let mut result = 0.0
  for i in 0..<x.length() {
    let difference = x[i] - self.center[i]
    result += self.weights[i] * (difference * difference)
  }
  result
}

///|
impl @optimization.CostFunction for OptimizerWeightedQuadratic with fn values(
  self,
  x,
) {
  @linear_algebra.QlArray::new(
    1,
    fill=@optimization.CostFunction::value(self, x),
  )
}

///|
impl @optimization.CostFunction for OptimizerWeightedQuadratic with fn gradient(
  self,
  gradient,
  x,
) {
  for i in 0..<x.length() {
    gradient[i] = 2.0 * self.weights[i] * (x[i] - self.center[i])
  }
}

///|
impl @optimization.CostFunction for OptimizerWeightedQuadratic with fn value_and_gradient(
  self,
  gradient,
  x,
) {
  @optimization.CostFunction::gradient(self, gradient, x)
  @optimization.CostFunction::value(self, x)
}

///|
priv struct OptimizerRosenbrock {}

///|
impl @optimization.CostFunction for OptimizerRosenbrock with fn value(_self, x) {
  let mut value = 0.0
  for i in 0..<(x.length() - 1) {
    let difference = x[i + 1] - x[i] * x[i]
    let offset = 1.0 - x[i]
    value += 100.0 * (difference * difference) + offset * offset
  }
  value
}

///|
impl @optimization.CostFunction for OptimizerRosenbrock with fn values(self, x) {
  @linear_algebra.QlArray::new(
    1,
    fill=@optimization.CostFunction::value(self, x),
  )
}

///|
impl @optimization.CostFunction for OptimizerRosenbrock with fn gradient(
  _self,
  gradient,
  x,
) {
  for i in 0..<x.length() {
    gradient[i] = 0.0
  }
  for i in 0..<(x.length() - 1) {
    let difference = x[i + 1] - x[i] * x[i]
    gradient[i] = gradient[i] - 400.0 * x[i] * difference - 2.0 * (1.0 - x[i])
    gradient[i + 1] = gradient[i + 1] + 200.0 * difference
  }
}

///|
impl @optimization.CostFunction for OptimizerRosenbrock with fn value_and_gradient(
  self,
  gradient,
  x,
) {
  @optimization.CostFunction::gradient(self, gradient, x)
  @optimization.CostFunction::value(self, x)
}

///|
fn optimizer_array(values : ArrayView[Double]) -> @linear_algebra.QlArray {
  @linear_algebra.QlArray::from_iter(values.iter())
}

///|
fn optimizer_max_difference(
  actual : @linear_algebra.QlArray,
  expected : @linear_algebra.QlArray,
) -> Double {
  let mut difference = 0.0
  for i in 0..<actual.length() {
    difference = difference.max((actual[i] - expected[i]).abs())
  }
  difference
}

///|
test "optimizers.cpp::test" {
  let cost = OptimizerObjective::{
    evaluate: x => {
      @base.ql_require(
        x.length() == 1,
        "independent variable must be 1 dimensional",
      )
      1.0 + x[0] + x[0] * x[0]
    },
    repeated_values: false,
  }
  let criteria = @optimization.EndCriteria::new(
    10000, 100, 1.0e-8, 1.0e-8, 1.0e-8,
  )
  let methods : Array[(String, &@optimization.OptimizationMethod)] = [
    ("Simplex", @optimization.Simplex::new(0.1)),
    (
      "Levenberg-Marquardt",
      @optimization.LevenbergMarquardt::new(
        epsfcn=1.0e-8,
        xtol=1.0e-8,
        gtol=1.0e-8,
      ),
    ),
    (
      "Levenberg-Marquardt with Jacobian",
      @optimization.LevenbergMarquardt::new(
        epsfcn=1.0e-8,
        xtol=1.0e-8,
        gtol=1.0e-8,
        use_cost_functions_jacobian=true,
      ),
    ),
    ("Conjugate Gradient", @optimization.ConjugateGradient::new()),
    ("BFGS", @optimization.BFGS::new()),
    ("L-BFGS-B", @optimization.LBFGSB::new()),
  ]
  let initial = optimizer_array([-100.0])
  let problem = @optimization.Problem::new(
    cost,
    @optimization.NoConstraint::new(),
    initial_value=initial,
  )
  for entry in methods {
    let (name, optimizer) = entry
    problem.set_current_value(initial)
    let result = @optimization.OptimizationMethod::minimize(
      optimizer, problem, criteria,
    )
    let x = problem.current_value()
    let y = problem.values(x)
    let completed = match result {
      @optimization.None
      | @optimization.MaxIterations
      | @optimization.Unknown => false
      _ => true
    }
    let x_error = (x[0] + 0.5).abs()
    let y_error = (y[0] - 0.75).abs()
    assert_true(completed, msg=name)
    assert_true(
      x_error <= criteria.root_epsilon() ||
      y_error <= criteria.function_epsilon(),
      msg="\{name}, x error \{x_error}, y error \{y_error}",
    )
  }
}

///|
fn optimizer_projected_gradient_norm(
  objective : &@optimization.CostFunction,
  x : @linear_algebra.QlArray,
  lower : @linear_algebra.QlArray,
  upper : @linear_algebra.QlArray,
) -> Double raise {
  let gradient = @linear_algebra.QlArray::new(x.length())
  @optimization.CostFunction::gradient(objective, gradient, x)
  let mut norm = 0.0
  for i in 0..<x.length() {
    let projected = (x[i] - gradient[i]).max(lower[i]).min(upper[i])
    norm = norm.max((projected - x[i]).abs())
  }
  norm
}

///|
fn run_lbfgsb_rosenbrock(
  dimension : Int32,
  memory : Int32,
  pg_tol : Double,
  criteria : @optimization.EndCriteria,
) -> Unit raise {
  let problem = @optimization.Problem::new(
    OptimizerRosenbrock::{ },
    @optimization.NoConstraint::new(),
    initial_value=@linear_algebra.QlArray::new(dimension, fill=-1.0),
  )
  let optimizer = @optimization.LBFGSB::new(
    memory~,
    pg_tol~,
    f_tol=10.0 * @base.QL_EPSILON,
  )
  ignore(optimizer.minimize(problem, criteria))
  assert_true(
    optimizer_max_difference(
      problem.current_value(),
      @linear_algebra.QlArray::new(dimension, fill=1.0),
    ) <=
    1.0e-4,
    msg="Rosenbrock dimension \{dimension}",
  )
  assert_true(
    problem.function_value() <= 1.0e-8,
    msg="Rosenbrock dimension \{dimension}",
  )
}

///|
test "optimizers.cpp::testLBFGSB" {
  let criteria = @optimization.EndCriteria::new(
    1000, 100, 1.0e-12, 1.0e-12, 1.0e-10,
  )
  for dimension in [2, 10] {
    run_lbfgsb_rosenbrock(dimension, 10, 1.0e-10, criteria)
  }
  let objective = OptimizerWeightedQuadratic::{
    center: [3.0, -2.0, 0.5],
    weights: [1.0, 4.0, 0.25],
  }
  let optimizer = @optimization.LBFGSB::new(
    memory=10,
    pg_tol=1.0e-10,
    f_tol=10.0 * @base.QL_EPSILON,
  )
  let interior = @optimization.Problem::new(
    objective,
    @optimization.NonhomogeneousBoundaryConstraint::new(
      optimizer_array([-10.0, -10.0, -10.0]),
      optimizer_array([10.0, 10.0, 10.0]),
    ),
    initial_value=@linear_algebra.QlArray::new(3),
  )
  ignore(optimizer.minimize(interior, criteria))
  assert_true(
    optimizer_max_difference(
      interior.current_value(),
      optimizer_array([3.0, -2.0, 0.5]),
    ) <=
    1.0e-6,
  )
  let lower = @linear_algebra.QlArray::new(3)
  let upper = @linear_algebra.QlArray::new(3, fill=1.0)
  let active = @optimization.Problem::new(
    objective,
    @optimization.NonhomogeneousBoundaryConstraint::new(lower, upper),
    initial_value=@linear_algebra.QlArray::new(3, fill=0.5),
  )
  let result = @optimization.LBFGSB::new().minimize(active, criteria)
  assert_true(result is @optimization.ZeroGradientNorm)
  let x = active.current_value()
  assert_true(
    optimizer_max_difference(x, optimizer_array([1.0, 0.0, 0.5])) <= 1.0e-7,
  )
  assert_true(
    optimizer_projected_gradient_norm(objective, x, lower, upper) <= 1.0e-6,
  )
  let rosenbrock = OptimizerRosenbrock::{ }
  let lower = optimizer_array([-2.0, -2.0])
  let upper = optimizer_array([0.5, 0.5])
  let bounded = @optimization.Problem::new(
    rosenbrock,
    @optimization.NonhomogeneousBoundaryConstraint::new(lower, upper),
    initial_value=optimizer_array([-1.0, -1.0]),
  )
  ignore(optimizer.minimize(bounded, criteria))
  let x = bounded.current_value()
  assert_true(
    optimizer_max_difference(x, optimizer_array([0.5, 0.25])) <= 1.0e-5,
  )
  assert_true(
    optimizer_projected_gradient_norm(rosenbrock, x, lower, upper) <= 1.0e-6,
  )
}

///|
test "optimizers.cpp::testLBFGSBActiveBounds" {
  let criteria = @optimization.EndCriteria::new(
    1000, 100, 1.0e-12, 1.0e-12, 1.0e-10,
  )
  for
    (center, weights, initial) in [
      ([5.0, 5.0, 5.0], [1.0, 1.0, 1.0], [0.5, 0.5, 0.5]),
      ([10.0, 10.0], [1.0, 100.0], [0.9, 0.1]),
      ([5.0], [1.0], [0.5]),
    ] {
    let dimension = center.length()
    let objective = OptimizerWeightedQuadratic::{ center, weights, }
    let lower = @linear_algebra.QlArray::new(dimension)
    let upper = @linear_algebra.QlArray::new(dimension, fill=1.0)
    let problem = @optimization.Problem::new(
      objective,
      @optimization.NonhomogeneousBoundaryConstraint::new(lower, upper),
      initial_value=optimizer_array(initial[:]),
    )
    let optimizer = @optimization.LBFGSB::new(
      memory=10,
      pg_tol=1.0e-10,
      f_tol=10.0 * @base.QL_EPSILON,
    )
    ignore(optimizer.minimize(problem, criteria))
    let x = problem.current_value()
    assert_true(optimizer_max_difference(x, upper) <= 1.0e-8)
    assert_true(
      optimizer_projected_gradient_norm(objective, x, lower, upper) <= 1.0e-8,
    )
  }
  let pinned = @optimization.Problem::new(
    OptimizerWeightedQuadratic::{
      center: [3.0, -2.0, 0.5],
      weights: [1.0, 4.0, 0.25],
    },
    @optimization.NonhomogeneousBoundaryConstraint::new(
      optimizer_array([-10.0, -10.0, 0.25]),
      optimizer_array([10.0, 10.0, 0.25]),
    ),
    initial_value=@linear_algebra.QlArray::new(3),
  )
  let optimizer = @optimization.LBFGSB::new(
    memory=10,
    pg_tol=1.0e-10,
    f_tol=10.0 * @base.QL_EPSILON,
  )
  ignore(optimizer.minimize(pinned, criteria))
  assert_true(
    optimizer_max_difference(
      pinned.current_value(),
      optimizer_array([3.0, -2.0, 0.25]),
    ) <=
    1.0e-6,
  )
}

///|
test "optimizers.cpp::testLBFGSBCoverage" {
  let criteria = @optimization.EndCriteria::new(
    1000, 100, 1.0e-12, 1.0e-12, 1.0e-10,
  )
  run_lbfgsb_rosenbrock(20, 3, 1.0e-8, criteria)
  let constraint = @optimization.NonhomogeneousBoundaryConstraint::new(
    @linear_algebra.QlArray::new(3),
    @linear_algebra.QlArray::new(3, fill=1.0),
  )
  let infeasible = @optimization.Problem::new(
    OptimizerWeightedQuadratic::{
      center: [3.0, -2.0, 0.5],
      weights: [1.0, 4.0, 0.25],
    },
    constraint,
    initial_value=@linear_algebra.QlArray::new(3, fill=5.0),
  )
  let optimizer = @optimization.LBFGSB::new(
    memory=10,
    pg_tol=1.0e-10,
    f_tol=10.0 * @base.QL_EPSILON,
  )
  ignore(optimizer.minimize(infeasible, criteria))
  assert_true(
    optimizer_max_difference(
      infeasible.current_value(),
      optimizer_array([1.0, 0.0, 0.5]),
    ) <=
    1.0e-7,
  )
  let quadratic = OptimizerWeightedQuadratic::{
    center: [3.0, -2.0, 0.7],
    weights: [1.0, 4.0, 0.25],
  }
  let finite_difference = @optimization.Problem::new(
    OptimizerObjective::{
      evaluate: x => @optimization.CostFunction::value(quadratic, x),
      repeated_values: false,
    },
    constraint,
    initial_value=@linear_algebra.QlArray::new(3, fill=0.5),
  )
  let optimizer = @optimization.LBFGSB::new(
    memory=10,
    pg_tol=1.0e-6,
    f_tol=1.0e7 * @base.QL_EPSILON,
  )
  ignore(optimizer.minimize(finite_difference, criteria))
  assert_true(
    optimizer_max_difference(
      finite_difference.current_value(),
      optimizer_array([1.0, 0.0, 0.7]),
    ) <=
    1.0e-5,
  )
}

///|
test "optimizers.cpp::testDifferentialEvolution" {
  let regular = @optimization.Configuration::new()
    .with_stepsize_weight(0.4)
    .with_bounds()
    .with_crossover_probability(0.35)
    .with_population_members(500)
    .with_strategy(@optimization.BestMemberWithJitter)
    .with_crossover_type(@optimization.Normal)
    .with_adaptive_crossover()
    .with_seed(3242)
  let adaptive = @optimization.Configuration::new()
    .with_stepsize_weight(1.8)
    .with_bounds()
    .with_crossover_probability(0.9)
    .with_population_members(1000)
    .with_strategy(@optimization.Rand1SelfadaptiveWithRotation)
    .with_crossover_type(@optimization.Normal)
    .with_adaptive_crossover()
    .with_seed(3242)
  let noise = @randomnumbers.MersenneTwisterUniformRng::new(seed=4711)
  let objectives : Array[(@linear_algebra.QlArray) -> Double raise] = [
    x => x.dot_product(x),
    x => {
      let d = x[0] * x[0] - x[1]
      let y = 1.0 - x[0]
      100.0 * d * d + y * y
    },
    x => {
      let mut value = 0.0
      for i in 0..<x.length() {
        let xi = @core_math.floor(x[i])
        value += xi * xi
      }
      value
    },
    x => {
      let mut value = 0.0
      for i in 0..<x.length() {
        value += (i.to_double() + 1.0) * @core_math.pow(x[i], 4.0) +
          noise.nextReal()
      }
      value
    },
    x => {
      let mut sum = 0.0
      let mut product = 1.0
      for i in 0..<x.length() {
        sum += x[i] * x[i] / 4000.0
        product *= @core_math.cos(x[i] / (i.to_double() + 1.0).sqrt())
      }
      sum - product + 1.0
    },
  ]
  let grid = [
    (3, 5.0, 10.0, 100, 10, 1.0e-10, 1.0e-8, 0.0),
    (2, 5.0, 10.0, 100, 10, 1.0e-10, 1.0e-8, 0.0),
    (5, 5.0, 10.0, 100, 10, 1.0e-10, 1.0e-8, 0.0),
    (30, 5.0, 10.0, 500, 100, 1.0e-10, 1.0e-8, 10.9639796558),
    (10, 100.0, 600.0, 1000, 800, 1.0e-12, 1.0e-10, 0.0),
  ]
  for index, row in grid {
    let (
      dimension,
      start,
      bound,
      iterations,
      stationary,
      root_epsilon,
      function_epsilon,
      minimum,
    ) = row
    let configuration = if index == 4 { adaptive } else { regular }
    let optimizer = @optimization.DifferentialEvolution::new(configuration~)
    let criteria = @optimization.EndCriteria::new(
      iterations,
      stationary,
      root_epsilon,
      function_epsilon,
      @base.null(),
    )
    let problem = @optimization.Problem::new(
      OptimizerObjective::{
        evaluate: objectives[index],
        repeated_values: true,
      },
      @optimization.BoundaryConstraint::new(-bound, bound),
      initial_value=@linear_algebra.QlArray::new(dimension, fill=start),
    )
    ignore(optimizer.minimize(problem, criteria))
    let actual = problem.function_value()
    if index == 3 {
      assert_true(actual <= 15.0, msg="noisy De Jong objective \{actual}")
    } else {
      assert_true(
        (actual - minimum).abs() <= 1.0e-8,
        msg="row \{index}, objective \{actual}",
      )
    }
  }
}

///|
fn optimizer_cmaes(
  objective : &@optimization.CostFunction,
  constraint : @optimization.Constraint,
  initial : @linear_algebra.QlArray,
  criteria : @optimization.EndCriteria,
  configuration : @optimization.CmaesConfiguration,
) -> (@optimization.Problem, @optimization.Type) raise {
  let problem = @optimization.Problem::new(
    objective,
    constraint,
    initial_value=initial,
  )
  let optimizer = @optimization.Cmaes::new(configuration~)
  let result = @optimization.OptimizationMethod::minimize(
    optimizer, problem, criteria,
  )
  (problem, result)
}

///|
fn optimizer_identity(
  dimension : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  let matrix = @linear_algebra.Matrix::new(dimension, dimension)
  for index in 0..<dimension {
    matrix[(index, index)] = 1.0
  }
  matrix
}

///|
fn optimizer_rotation(
  dimension : Int32,
  p : Int32,
  q : Int32,
  angle : Double,
) -> @linear_algebra.Matrix raise @base.QlError {
  let matrix = optimizer_identity(dimension)
  let cosine = @core_math.cos(angle)
  let sine = @core_math.sin(angle)
  matrix[(p, p)] = cosine
  matrix[(p, q)] = -sine
  matrix[(q, p)] = sine
  matrix[(q, q)] = cosine
  matrix
}

///|
fn optimizer_quadratic_form(
  matrix : @linear_algebra.Matrix,
) -> OptimizerObjective {
  { evaluate: x => x.dot_product(matrix.mul_vector(x)), repeated_values: true, }
}

///|
test "optimizers.cpp::testCMAES" {
  let unconstrained = @optimization.NoConstraint::new()
  let convex_criteria = @optimization.EndCriteria::new(
    5000,
    100,
    1.0e-14,
    1.0e-14,
    @base.null(),
  )
  for dimension in [2, 10] {
    let center = Array::makei(dimension, i => 1.0 + 0.5 * i.to_double())
    let weights = Array::makei(dimension, i => {
      @core_math.pow(10.0, 2.0 * i.to_double() / dimension.to_double())
    })
    let objective = OptimizerWeightedQuadratic::{ center, weights, }
    let configuration = @optimization.CmaesConfiguration::new()
      .with_sigma(1.0)
      .with_seed(42)
    let (problem, _) = optimizer_cmaes(
      objective,
      unconstrained,
      @linear_algebra.QlArray::new(dimension),
      convex_criteria,
      configuration,
    )
    assert_true(
      problem.function_value() <= 1.0e-8,
      msg="convex quadratic dimension \{dimension}",
    )
  }

  let rosenbrock_criteria = @optimization.EndCriteria::new(
    20000,
    300,
    1.0e-14,
    1.0e-14,
    @base.null(),
  )
  for dimension in [2, 10] {
    let configuration = @optimization.CmaesConfiguration::new()
      .with_sigma(0.5)
      .with_seed(123)
    let configuration = if dimension >= 10 {
      configuration.with_population_size(20)
    } else {
      configuration
    }
    let (problem, _) = optimizer_cmaes(
      OptimizerRosenbrock::{ },
      unconstrained,
      @linear_algebra.QlArray::new(dimension),
      rosenbrock_criteria,
      configuration,
    )
    assert_true(
      problem.function_value() <= 1.0e-8,
      msg="Rosenbrock dimension \{dimension}",
    )
    assert_true(
      optimizer_max_difference(
        problem.current_value(),
        @linear_algebra.QlArray::new(dimension, fill=1.0),
      ) <=
      1.0e-4,
      msg="Rosenbrock dimension \{dimension}",
    )
  }

  let rastrigin = OptimizerObjective::{
    repeated_values: true,
    evaluate: x => {
      let mut value = 10.0 * x.length().to_double()
      for i in 0..<x.length() {
        value += x[i] * x[i] - 10.0 * @core_math.cos(@base.M_TWOPI * x[i])
      }
      value
    },
  }
  let configuration = @optimization.CmaesConfiguration::new()
    .with_sigma(4.0)
    .with_population_size(150)
    .with_seed(1)
  let criteria = @optimization.EndCriteria::new(
    2000,
    200,
    1.0e-12,
    1.0e-12,
    @base.null(),
  )
  let (rastrigin_problem, _) = optimizer_cmaes(
    rastrigin,
    @optimization.BoundaryConstraint::new(-5.12, 5.12),
    @linear_algebra.QlArray::new(5, fill=3.0),
    criteria,
    configuration,
  )
  assert_true(rastrigin_problem.function_value() <= 1.0e-4, msg="Rastrigin 5D")

  let a = @linear_algebra.Matrix::new(2, 2)
  a[(0, 0)] = 1.0
  a[(1, 1)] = 30.0
  let q = optimizer_rotation(2, 0, 1, 0.7)
  let transpose = @linear_algebra.transpose(q)
  let rotated = transpose.mul_checked(a).mul_checked(q)
  let initial = optimizer_array([2.0, 2.0])
  let configuration = @optimization.CmaesConfiguration::new()
    .with_sigma(1.0)
    .with_seed(99)
  let (p_a, _) = optimizer_cmaes(
    optimizer_quadratic_form(a),
    unconstrained,
    initial,
    convex_criteria,
    configuration,
  )
  let (p_rot, _) = optimizer_cmaes(
    optimizer_quadratic_form(rotated),
    unconstrained,
    transpose.mul_vector(initial),
    convex_criteria,
    configuration,
  )
  assert_true(
    p_a.function_value() <= 1.0e-8 && p_rot.function_value() <= 1.0e-8,
    msg="rotational invariance",
  )
  let evals_a = p_a.function_evaluation().to_double()
  let evals_rot = p_rot.function_evaluation().to_double()
  assert_true(evals_a.max(evals_rot) / evals_a.min(evals_rot) <= 2.0)

  let objective = OptimizerWeightedQuadratic::{
    center: [1.0, -2.0, 0.5],
    weights: [1.0, 3.0, 7.0],
  }
  let initial = @linear_algebra.QlArray::new(3)
  let criteria = @optimization.EndCriteria::new(
    500,
    50,
    1.0e-12,
    1.0e-12,
    @base.null(),
  )
  let configuration = @optimization.CmaesConfiguration::new()
    .with_sigma(1.0)
    .with_seed(2024)
  let (first, _) = optimizer_cmaes(
    objective, unconstrained, initial, criteria, configuration,
  )
  let (second, _) = optimizer_cmaes(
    objective, unconstrained, initial, criteria, configuration,
  )
  assert_eq(first.function_value(), second.function_value())

  let objective = OptimizerWeightedQuadratic::{
    center: [3.0, -2.0],
    weights: [1.0, 1.0],
  }
  let constraint = @optimization.BoundaryConstraint::new(0.0, 1.0)
  let criteria = @optimization.EndCriteria::new(
    3000,
    100,
    1.0e-14,
    1.0e-14,
    @base.null(),
  )
  let configuration = @optimization.CmaesConfiguration::new()
    .with_sigma(0.3)
    .with_seed(5)
  let (bounded, _) = optimizer_cmaes(
    objective,
    constraint,
    @linear_algebra.QlArray::new(2, fill=0.5),
    criteria,
    configuration,
  )
  let x = bounded.current_value()
  assert_true(constraint.test_parameters(x))
  assert_true(
    optimizer_max_difference(x, optimizer_array([1.0, 0.0])) <= 1.0e-5,
  )

  let criteria = @optimization.EndCriteria::new(
    5000,
    200,
    1.0e-16,
    1.0e-16,
    @base.null(),
  )
  let objective = OptimizerWeightedQuadratic::{
    center: Array::make(6, 0.0),
    weights: Array::makei(6, i => {
      @core_math.pow(10.0, 12.0 * i.to_double() / 5.0)
    }),
  }
  let configuration = @optimization.CmaesConfiguration::new()
    .with_sigma(1.0)
    .with_seed(11)
  let (ill_conditioned, _) = optimizer_cmaes(
    objective,
    unconstrained,
    @linear_algebra.QlArray::new(6, fill=1.0),
    criteria,
    configuration,
  )
  assert_true(ill_conditioned.function_value() <= 1.0e-8, msg="condition 1e12")

  let objective = OptimizerWeightedQuadratic::{
    center: Array::make(5, 0.0),
    weights: [1.0, 1.0, 1.0, 1.0, 0.0],
  }
  let configuration = @optimization.CmaesConfiguration::new()
    .with_sigma(0.5)
    .with_seed(13)
  let (rank_deficient, result) = optimizer_cmaes(
    objective,
    unconstrained,
    @linear_algebra.QlArray::new(5, fill=1.0),
    criteria,
    configuration,
  )
  assert_true(rank_deficient.function_value() <= 1.0e-8)
  assert_false(result is @optimization.None)

  let mut q = optimizer_identity(4)
  for (i, j, angle) in [(0, 1, 0.7), (1, 2, 1.1), (2, 3, 0.4), (0, 3, 0.9)] {
    q = optimizer_rotation(4, i, j, angle).mul_checked(q)
  }
  let d = @linear_algebra.Matrix::new(4, 4)
  for i in 0..<4 {
    d[(i, i)] = @core_math.pow(1.0e12, i.to_double() / 3.0)
  }
  let objective = optimizer_quadratic_form(
    @linear_algebra.transpose(q).mul_checked(d).mul_checked(q),
  )
  let criteria = @optimization.EndCriteria::new(
    3000,
    500,
    1.0e-18,
    1.0e-18,
    @base.null(),
  )
  let configuration = @optimization.CmaesConfiguration::new()
    .with_sigma(0.5)
    .with_seed(17)
  let (rotated_ill_conditioned, _) = optimizer_cmaes(
    objective,
    unconstrained,
    @linear_algebra.QlArray::new(4, fill=1.0),
    criteria,
    configuration,
  )
  assert_true(
    rotated_ill_conditioned.function_value() <= 1.0e-8,
    msg="rotated ill-conditioned quadratic \{rotated_ill_conditioned.function_value()}",
  )
}
