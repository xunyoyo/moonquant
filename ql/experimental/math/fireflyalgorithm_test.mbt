// Ported from QuantLib v1.44 ql/experimental/math/fireflyalgorithm.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/fireflyalgorithm.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Andres Hernandez

///|
priv struct FireflyTestCost {
  evaluate : (@linear_algebra.QlArray) -> Double raise
}

///|
impl @optimization.CostFunction for FireflyTestCost with fn value(self, point) {
  (self.evaluate)(point)
}

///|
impl @optimization.CostFunction for FireflyTestCost with fn values(self, point) {
  let value = (self.evaluate)(point)
  @linear_algebra.QlArray::new(1, fill=value)
}

///|
fn firefly_test_problem(
  evaluate : (@linear_algebra.QlArray) -> Double raise,
  dimension~ : Int32 = 1,
) -> @optimization.Problem raise {
  @optimization.Problem::new(
    FireflyTestCost::{ evaluate, },
    @optimization.BoundaryConstraint::new(0.0, 1.0),
    initial_value=@linear_algebra.QlArray::new(dimension),
  )
}

///|
fn firefly_test_criteria() -> @optimization.EndCriteria raise @base.QlError {
  @optimization.EndCriteria::new(4, 2, 1.0e-8, 1.0e-8, 1.0e-8)
}

///|
priv struct FireflyTestIntensity {
  base : @math.IntensityBase
  calls : Array[(Double, Double, Double)]
}

///|
impl @math.Intensity for FireflyTestIntensity with fn base(self) {
  self.base
}

///|
impl @math.Intensity for FireflyTestIntensity with fn intensity_impl(
  self,
  x,
  y,
  d,
) {
  self.calls.push((x, y, d))
  0.5
}

///|
fn FireflyTestIntensity::find_brightest(_self : FireflyTestIntensity) -> Unit {
  ()
}

///|
priv struct FireflyTestWalk {
  base : @math.RandomWalkBase
  mut calls : Int32
  step_size : Double
}

///|
impl @math.RandomWalk for FireflyTestWalk with fn base(self) {
  self.base
}

///|
impl @math.RandomWalk for FireflyTestWalk with fn init(self, algorithm) {
  self.base.init(algorithm)
  self.calls = 0
}

///|
impl @math.RandomWalk for FireflyTestWalk with fn walk_impl(self, step) {
  self.calls += 1
  step[0] = self.step_size
}

///|
fn FireflyTestWalk::walk(_self : FireflyTestWalk) -> Unit {
  ()
}

///|
test "firefly strategy hooks use Sobol positions and preserve the brightest-rank cutoff" {
  let intensity = FireflyTestIntensity::{
    base: @math.IntensityBase::new(),
    calls: [],
  }
  let walk = FireflyTestWalk::{
    base: @math.RandomWalkBase::new(),
    calls: 0,
    step_size: 0.75,
  }
  let algorithm = @math.FireflyAlgorithm::new(4, intensity, walk, seed=42)
  let mut samples = 0
  let problem = firefly_test_problem(_ => {
    let cost = samples.to_double()
    samples += 1
    cost
  })
  algorithm.start_state(problem, firefly_test_criteria())
  assert_eq(problem.function_evaluation(), 4)
  assert_eq(intensity.base.dimension(), 1)
  assert_eq(walk.base.firefly_count(), 4)
  assert_eq(walk.base.lower_bound()[0], 0.0)
  assert_eq(walk.base.upper_bound()[0], 1.0)
  assert_eq([0, 1, 2, 3].map(i => intensity.base.position(i)[0]), [
    0.5, 0.75, 0.25, 0.375,
  ])
  @math.find_brightest(intensity)
  assert_eq(intensity.calls, [
    (2.0, 0.0, 0.0625),
    (3.0, 0.0, 0.015625),
    (3.0, 1.0, 0.140625),
  ])
  assert_eq([0, 1, 2, 3].map(i => intensity.base.intensity_step(i)[0]), [
    0.0, 0.0, 0.125, 0.25,
  ])
  @math.walk(walk)
  assert_eq(walk.calls, 4)
  for i in 0..<4 {
    assert_eq(walk.base.random_step(i)[0], 0.75)
  }

  algorithm.start_state(problem, firefly_test_criteria())
  assert_eq(problem.function_evaluation(), 8)
  assert_eq(walk.calls, 0)
  assert_eq(intensity.base.ranked_value(0), (0.0, 0))
  assert_eq(intensity.base.ranked_value(4), (4.0, 0))
}

///|
test "firefly clips proposals and rejects NaN objective values" {
  let intensity = FireflyTestIntensity::{
    base: @math.IntensityBase::new(),
    calls: [],
  }
  let walk = FireflyTestWalk::{
    base: @math.RandomWalkBase::new(),
    calls: 0,
    step_size: 0.75,
  }
  let algorithm = @math.FireflyAlgorithm::new(4, intensity, walk, seed=42)
  let samples : Array[Double] = []
  let problem = firefly_test_problem(point => {
    samples.push(point[0])
    if point[0] == 1.0 {
      0.0 / 0.0
    } else {
      point[0]
    }
  })
  let result = @optimization.OptimizationMethod::minimize(
    algorithm,
    problem,
    firefly_test_criteria(),
  )
  assert_true(result is @optimization.StationaryPoint)
  assert_eq(walk.calls, 8)
  assert_eq(problem.function_evaluation(), 12)
  assert_eq(samples[4:].to_owned(), Array::make(8, 1.0))
  assert_eq(problem.current_value()[0], 0.25)
  assert_eq(problem.function_value(), 0.25)
}

///|
test "firefly uses the base walk even when a strategy defines a walk method" {
  let intensity = @math.ExponentialIntensity::new(1.0, 0.0, 1.0)
  let walk = FireflyTestWalk::{
    base: @math.RandomWalkBase::new(),
    calls: 0,
    step_size: -0.5,
  }
  walk.walk()
  assert_eq(walk.calls, 0)
  let algorithm = @math.FireflyAlgorithm::new(1, intensity, walk, seed=42)
  let samples : Array[Double] = []
  let problem = firefly_test_problem(point => {
    samples.push(point[0])
    point[0]
  })
  ignore(algorithm.minimize(problem, firefly_test_criteria()))
  assert_eq(samples, [0.5, 0.0, 0.0, 0.0])
  assert_eq(walk.calls, 3)
  assert_eq(problem.function_value(), 0.0)
}

///|
test "firefly uses the base attraction even when a strategy defines find_brightest" {
  let intensity = FireflyTestIntensity::{
    base: @math.IntensityBase::new(),
    calls: [],
  }
  intensity.find_brightest()
  assert_true(intensity.calls.is_empty())
  let walk = @math.DistributionRandomWalk::new(_ => 0.0, seed=42)
  let algorithm = @math.FireflyAlgorithm::new(3, intensity, walk, seed=42)
  let samples : Array[Double] = []
  let problem = firefly_test_problem(point => {
    samples.push(point[0])
    point[0]
  })
  ignore(algorithm.minimize(problem, firefly_test_criteria()))
  assert_eq(intensity.calls[0], (0.75, 0.25, 0.25))
  assert_eq(samples[3:6].to_owned(), [0.25, 0.5, 0.5])
}

///|
priv struct SeededFireflyOptimizer {
  algorithm : @math.FireflyAlgorithm
  seed_point : @linear_algebra.QlArray
}

///|
impl @optimization.OptimizationMethod for SeededFireflyOptimizer with fn minimize(
  self,
  problem,
  criteria,
) {
  problem.reset()
  self.algorithm.start_state(problem, criteria)
  let (_, index) = self.algorithm.ranked_value(0)
  self.algorithm.set_position(index, self.seed_point)
  let cost = problem.value(self.algorithm.position(index))
  self.algorithm.set_ranked_cost(0, cost)
  self.algorithm.minimize_from_state(problem, criteria)
}

///|
test "a downstream optimizer can replace a Sobol point and continue the search" {
  let intensity = @math.ExponentialIntensity::new(1.0, 0.0, 1.0)
  let walk = FireflyTestWalk::{
    base: @math.RandomWalkBase::new(),
    calls: 0,
    step_size: 0.75,
  }
  let algorithm = @math.FireflyAlgorithm::new(1, intensity, walk, seed=42)
  let optimizer = SeededFireflyOptimizer::{
    algorithm,
    seed_point: @linear_algebra.QlArray::new(1, fill=0.125),
  }
  let samples : Array[Double] = []
  let problem = firefly_test_problem(point => {
    samples.push(point[0])
    point[0]
  })
  let criteria = firefly_test_criteria()
  let before_start = Ok(algorithm.minimize_from_state(problem, criteria)) catch {
    error => Err(error)
  }
  assert_true(
    before_start
    is Err(@base.QlError::Requirement("Firefly Algorithm is uninitialized")),
  )
  let result = @optimization.OptimizationMethod::minimize(
    optimizer, problem, criteria,
  )
  assert_true(result is @optimization.StationaryPoint)
  assert_eq(samples, [0.5, 0.125, 0.875, 1.0])
  assert_eq(problem.function_evaluation(), 4)
  assert_eq(problem.current_value()[0], 0.125)
  assert_eq(problem.function_value(), 0.125)
  assert_eq(optimizer.seed_point[0], 0.125)
}

///|
test "a shared walk keeps the population from the latest start_state" {
  let walk = FireflyTestWalk::{
    base: @math.RandomWalkBase::new(),
    calls: 0,
    step_size: -0.25,
  }
  let first = @math.FireflyAlgorithm::new(
    1,
    @math.ExponentialIntensity::new(1.0, 0.0, 1.0),
    walk,
    seed=42,
  )
  let second = @math.FireflyAlgorithm::new(
    1,
    @math.ExponentialIntensity::new(1.0, 0.0, 1.0),
    walk,
    seed=42,
  )
  let criteria = firefly_test_criteria()
  let second_problem = firefly_test_problem(point => point[0])
  let samples : Array[Double] = []
  let first_problem = firefly_test_problem(point => {
    samples.push(point[0])
    if samples.length() == 2 {
      second.start_state(second_problem, criteria)
      second.set_position(0, @linear_algebra.QlArray::new(1, fill=0.875))
    }
    point[0]
  })
  first.start_state(first_problem, criteria)
  second.start_state(second_problem, criteria)
  ignore(first.minimize_from_state(first_problem, criteria))
  assert_eq(samples, [0.5, 0.5, 0.5])
  assert_eq(second.position(0)[0], 0.875)
  assert_eq(second_problem.function_evaluation(), 2)
  assert_eq(walk.base.position(0)[0], 0.875)
  assert_eq(walk.base.random_step(0)[0], -0.25)
  assert_eq(walk.calls, 1)
}

///|
test "a shared intensity computes steps for the most recently initialized population" {
  let intensity = FireflyTestIntensity::{
    base: @math.IntensityBase::new(),
    calls: [],
  }
  let first = @math.FireflyAlgorithm::new(
    3,
    intensity,
    @math.DistributionRandomWalk::new(_ => 0.0, seed=42),
    seed=42,
  )
  let second = @math.FireflyAlgorithm::new(
    1,
    intensity,
    @math.DistributionRandomWalk::new(_ => 0.0, seed=42),
    seed=42,
  )
  let samples : Array[Double] = []
  let first_problem = firefly_test_problem(point => {
    samples.push(point[0])
    point[0]
  })
  let second_problem = firefly_test_problem(point => point[0])
  let criteria = firefly_test_criteria()
  first.start_state(first_problem, criteria)
  second.start_state(second_problem, criteria)
  assert_eq(intensity.base.firefly_count(), 1)
  ignore(first.minimize_from_state(first_problem, criteria))
  assert_eq(intensity.base.firefly_count(), 1)
  assert_true(intensity.calls.is_empty())
  assert_eq(samples[3:6].to_owned(), [0.25, 0.5, 0.75])
  assert_eq(second_problem.function_evaluation(), 1)
}

///|
priv struct LimitedFireflyWalk {
  base : @math.RandomWalkBase
  mut calls : Int32
}

///|
test "strategy counts and distance can be used before binding a population" {
  let intensity = @math.IntensityBase::new()
  intensity.set_firefly_count(3)
  intensity.set_dimension(1)
  let x = @linear_algebra.QlArray::from_buffer([2.0, 9.0])
  let y = @linear_algebra.QlArray::from_buffer([5.0, 1.0])
  assert_eq(intensity.firefly_count(), 3)
  assert_eq(intensity.distance(x, y), 9.0)
  let walk = LimitedFireflyWalk::{
    base: @math.RandomWalkBase::new(),
    calls: 0,
  }
  walk.base.set_firefly_count(2)
  assert_eq(walk.base.firefly_count(), 2)
  walk.base.set_firefly_count(0)
  @math.walk(walk)
  assert_eq(walk.calls, 0)
}

///|
priv struct PureDeTestWalk {
  base : @math.RandomWalkBase
  mut initializations : Int32
  mut draws : Int32
}

///|
impl @math.RandomWalk for PureDeTestWalk with fn base(self) {
  self.base
}

///|
impl @math.RandomWalk for PureDeTestWalk with fn init(self, _) {
  self.initializations += 1
}

///|
impl @math.RandomWalk for PureDeTestWalk with fn walk_impl(self, _) {
  self.draws += 1
}

///|
test "pure differential evolution evaluates proposals after a single nonbinding walk init" {
  let walk = PureDeTestWalk::{
    base: @math.RandomWalkBase::new(),
    initializations: 0,
    draws: 0,
  }
  let algorithm = @math.FireflyAlgorithm::new(
    3,
    @math.ExponentialIntensity::new(1.0, 0.0, 1.0),
    walk,
    mde=3,
    seed=5489,
  )
  let samples : Array[Double] = []
  let problem = firefly_test_problem(point => {
    samples.push(point[0])
    point[0]
  })
  ignore(
    @optimization.OptimizationMethod::minimize(
      algorithm,
      problem,
      firefly_test_criteria(),
    ),
  )
  assert_eq(walk.initializations, 1)
  assert_eq(walk.draws, 0)
  assert_eq(samples[:6].to_owned(), [0.5, 0.75, 0.25, 0.25, 0.75, 0.5])
}

///|
impl @math.RandomWalk for LimitedFireflyWalk with fn base(self) {
  self.base
}

///|
impl @math.RandomWalk for LimitedFireflyWalk with fn init(self, algorithm) {
  self.base.init(algorithm)
  self.base.set_firefly_count(2)
  self.base.set_dimension(1)
}

///|
impl @math.RandomWalk for LimitedFireflyWalk with fn walk_impl(self, step) {
  self.calls += 1
  for j in 0..<self.base.dimension() {
    step[j] = 0.0625
  }
}

///|
test "a downstream walk can limit its draws while the optimizer evaluates every particle" {
  let intensity = @math.ExponentialIntensity::new(0.0, 0.0, 1.0)
  let walk = LimitedFireflyWalk::{
    base: @math.RandomWalkBase::new(),
    calls: 0,
  }
  let algorithm = @math.FireflyAlgorithm::new(4, intensity, walk, seed=42)
  let problem = firefly_test_problem(_ => 0.0, dimension=2)
  let result = algorithm.minimize(problem, firefly_test_criteria())
  assert_true(result is @optimization.StationaryPoint)
  assert_eq(walk.base.firefly_count(), 2)
  assert_eq(walk.base.dimension(), 1)
  assert_eq(walk.calls, 4)
  assert_eq(problem.function_evaluation(), 12)
  assert_eq(walk.base.random_step(0)[0], 0.0625)
  assert_eq(walk.base.random_step(1)[0], 0.0625)
  assert_eq(walk.base.random_step(2)[0], 0.0)
  assert_eq(walk.base.random_step(3)[0], 0.0)
  assert_eq(walk.base.random_step(0)[1], 0.0)
}

///|
test "downstream intensity can limit the base traversal and distance dimensions" {
  let intensity = FireflyTestIntensity::{
    base: @math.IntensityBase::new(),
    calls: [],
  }
  let walk = @math.DistributionRandomWalk::new(_ => 0.0, seed=42)
  let algorithm = @math.FireflyAlgorithm::new(4, intensity, walk, seed=42)
  let problem = firefly_test_problem(_ => 0.0, dimension=2)
  let criteria = firefly_test_criteria()
  algorithm.start_state(problem, criteria)
  intensity.base.set_firefly_count(3)
  intensity.base.set_dimension(1)
  for index in 0..<4 {
    let step = intensity.base.intensity_step(index)
    step[0] = 4.0
    step[1] = 5.0
  }
  @math.find_brightest(intensity)
  assert_eq(intensity.calls, [(0.0, 0.0, 0.0625)])
  assert_eq([0, 1, 2, 3].map(i => intensity.base.intensity_step(i)[0]), [
    0.0, 0.0, 0.125, 4.0,
  ])
  assert_eq([0, 1, 2, 3].map(i => intensity.base.intensity_step(i)[1]), [
    5.0, 5.0, 4.875, 5.0,
  ])
  // Resuming with the same binding preserves the subclass's edited counts.
  ignore(algorithm.minimize_from_state(problem, criteria))
  assert_eq(intensity.base.firefly_count(), 3)
  assert_eq(intensity.base.dimension(), 1)
  assert_eq(intensity.calls.length(), 3)
  assert_eq(problem.function_evaluation(), 12)
  algorithm.start_state(problem, criteria)
  assert_eq(intensity.base.firefly_count(), 4)
  assert_eq(intensity.base.dimension(), 2)
}

///|
test "firefly keeps improving until the iteration limit" {
  let intensity = @math.InverseLawSquareIntensity::new(0.0, 0.0)
  let walk = @math.DistributionRandomWalk::new(_ => 0.0, seed=42)
  let algorithm = @math.FireflyAlgorithm::new(1, intensity, walk, seed=42)
  let mut evaluations = 0
  let problem = firefly_test_problem(_ => {
    evaluations += 1
    -evaluations.to_double()
  })
  let result = algorithm.minimize(problem, firefly_test_criteria())
  assert_true(result is @optimization.MaxIterations)
  assert_eq(problem.function_evaluation(), 5)
  assert_eq(problem.current_value()[0], 0.5)
  assert_eq(problem.function_value(), -5.0)
}

///|
test "hybrid firefly runs bounded differential evolution before its walk" {
  let intensity = @math.ExponentialIntensity::new(1.0, 0.0, 1.0)
  let walk = @math.DistributionRandomWalk::new(_ => 0.0, seed=42)
  let algorithm = @math.FireflyAlgorithm::new(
    4,
    intensity,
    walk,
    mde=3,
    mutation_factor=2.0,
    seed=5489,
  )
  let samples : Array[Double] = []
  let problem = firefly_test_problem(point => {
    samples.push(point[0])
    point[0]
  })
  let result = algorithm.minimize(problem, firefly_test_criteria())
  assert_true(result is @optimization.StationaryPoint)
  assert_eq(samples[4:8].to_owned(), [1.0, 0.0, 0.0, 0.25])
  assert_eq(problem.current_value()[0], 0.0)
  assert_eq(problem.function_value(), 0.0)
}

///|
test "firefly Gaussian and Levy walks use independent radius and direction streams" {
  let intensity = @math.ExponentialIntensity::new(1.0, 0.0, 1.0)
  let gaussian = @math.GaussianWalk::new(1.0, delta=1.0, seed=5489)
  let levy = @math.LevyFlightWalk::new(1.0, delta=1.0, seed=5489)
  let problem = firefly_test_problem(point => point[0])
  let criteria = firefly_test_criteria()
  @math.FireflyAlgorithm::new(2, intensity, gaussian, seed=42).start_state(
    problem, criteria,
  )
  @math.FireflyAlgorithm::new(1, intensity, levy, seed=42).start_state(
    problem, criteria,
  )
  gaussian.walk()
  levy.walk()
  let normal_state = @math.RandomWalk::base(gaussian)
  let levy_state = @math.RandomWalk::base(levy)
  // The second Gaussian variate is cached, while its direction draw is negative.
  @testkit.assert_golden(
    normal_state.random_step(0)[0],
    -0.14638178118972267,
    atol=1.0e-15,
    rtol=0.0,
  )
  @testkit.assert_golden(
    normal_state.random_step(1)[0],
    -0.13452965847232812,
    atol=1.0e-15,
    rtol=0.0,
  )
  @testkit.assert_golden(
    levy_state.random_step(0)[0],
    3.6906632427794395,
    atol=1.0e-15,
    rtol=0.0,
  )
}

///|
test "decreasing Gaussian walk squares delta after the extra particle and resets on init" {
  let intensity = @math.ExponentialIntensity::new(1.0, 0.0, 1.0)
  let walk = @math.DecreasingGaussianWalk::new(1.0, delta=0.5, seed=42)
  let distribution = walk.gaussian_walk.distribution_walk
  let algorithm = @math.FireflyAlgorithm::new(2, intensity, walk, seed=42)
  let problem = firefly_test_problem(point => point[0])
  let criteria = firefly_test_criteria()
  algorithm.start_state(problem, criteria)
  walk.walk()
  assert_eq(distribution.delta(), 0.5)
  walk.walk()
  assert_eq(distribution.delta(), 0.25)
  walk.walk()
  assert_eq(distribution.delta(), 0.0625)
  algorithm.start_state(problem, criteria)
  walk.walk()
  assert_eq(distribution.delta(), 0.5)
}

///|
test "firefly reports an undersized differential evolution population" {
  let intensity = @math.ExponentialIntensity::new(1.0, 0.0, 1.0)
  let walk = @math.DistributionRandomWalk::new(_ => 0.0, seed=42)
  let algorithm = @math.FireflyAlgorithm::new(
    2,
    intensity,
    walk,
    mde=2,
    seed=42,
  )
  let problem = firefly_test_problem(point => point[0])
  let result = Ok(algorithm.minimize(problem, firefly_test_criteria())) catch {
    error => Err(error)
  }
  assert_true(
    result
    is Err(
      @base.QlError::Requirement(
        "Firefly Algorithm differential evolution has too few distinct candidates",
      ),
    ),
  )
}
