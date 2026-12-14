// Ported from QuantLib v1.44 ql/experimental/math/particleswarmoptimization.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/particleswarmoptimization.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Andres Hernandez

///|
priv struct SwarmTestCost {
  evaluate : (@linear_algebra.QlArray) -> Double raise
}

///|
impl @optimization.CostFunction for SwarmTestCost with fn value(self, point) {
  (self.evaluate)(point)
}

///|
impl @optimization.CostFunction for SwarmTestCost with fn values(self, point) {
  @linear_algebra.QlArray::new(1, fill=(self.evaluate)(point))
}

///|
fn swarm_test_problem(
  evaluate : (@linear_algebra.QlArray) -> Double raise,
) -> @optimization.Problem raise {
  @optimization.Problem::new(
    SwarmTestCost::{ evaluate, },
    @optimization.BoundaryConstraint::new(0.0, 1.0),
    initial_value=@linear_algebra.QlArray::new(1),
  )
}

///|
fn swarm_test_criteria() -> @optimization.EndCriteria raise @base.QlError {
  @optimization.EndCriteria::new(5, 2, 1.0e-8, 1.0e-8, 1.0e-8)
}

///|
priv struct SwarmTestInertia {
  base : @math.ParticleSwarmStrategyBase
  mut count : Int32
  mut calls : Int32
}

///|
impl @math.ParticleSwarmInertia for SwarmTestInertia with fn base(self) {
  self.base
}

///|
impl @math.ParticleSwarmInertia for SwarmTestInertia with fn set_size(
  self,
  count,
  dimension,
  omega,
  _criteria,
) {
  @base.ql_assert(
    dimension == 1 && omega == 0.25,
    "unexpected swarm configuration",
  )
  self.count = count
  self.calls = 0
}

///|
impl @math.ParticleSwarmInertia for SwarmTestInertia with fn init(
  self,
  optimizer,
) {
  self.base.init(optimizer)
  let state = self.base.state()
  @base.ql_assert(
    state.position(0)[0] == 0.5 &&
    state.velocity(0)[0] == 0.0 &&
    state.lower_bound()[0] == 0.0 &&
    state.upper_bound()[0] == 1.0,
    "inertia init must see the initialized swarm",
  )
}

///|
impl @math.ParticleSwarmInertia for SwarmTestInertia with fn set_values(self) {
  self.calls += 1
  if self.calls == 1 {
    for i in 0..<self.count {
      self.base.state().velocity(i)[0] = 2.0
    }
  }
}

///|
test "particle swarm dispatches inertia, clamps positions and resets the stationary count" {
  let topology = @math.GlobalTopology::new()
  let inertia = SwarmTestInertia::{
    base: @math.ParticleSwarmStrategyBase::new(),
    count: 0,
    calls: 0,
  }
  let swarm = @math.ParticleSwarmOptimization::with_omega(
    3,
    Some(topology),
    Some(inertia),
    0.25,
    0.0,
    0.0,
    seed=5489,
  )
  let points : Array[Double] = []
  let problem = swarm_test_problem(point => {
    points.push(point[0])
    1.0 - point[0]
  })
  let termination = @optimization.OptimizationMethod::minimize(
    swarm,
    problem,
    swarm_test_criteria(),
  )
  assert_true(termination is @optimization.StationaryPoint)
  assert_eq(points, [
    0.5, 0.75, 0.25, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0,
  ])
  assert_eq(inertia.calls, 3)
  assert_eq(inertia.base.state().velocity(0)[0], 0.0)
  assert_eq(problem.function_evaluation(), points.length())
  assert_eq(problem.current_value()[0], 1.0)
  assert_eq(problem.function_value(), 0.0)
}

///|
test "particle swarm stops at max iterations even when every evaluation improves" {
  let swarm = @math.ParticleSwarmOptimization::new(
    3,
    Some(@math.KNeighbors::new()),
    Some(@math.TrivialInertia::new()),
    seed=5489,
  )
  let mut evaluations = 0
  let problem = swarm_test_problem(_ => {
    evaluations += 1
    -evaluations.to_double()
  })
  let termination = swarm.minimize(problem, swarm_test_criteria())
  assert_true(termination is @optimization.MaxIterations)
  assert_eq(problem.function_evaluation(), 18)
  assert_eq(problem.function_value(), -18.0)
}

///|
test "particle swarm preserves Sobol order and v1.44 restart behavior" {
  let swarm = @math.ParticleSwarmOptimization::new(
    3,
    Some(@math.GlobalTopology::new()),
    Some(@math.TrivialInertia::new()),
    seed=5489,
  )
  let problem = swarm_test_problem(point => point[0])
  let criteria = swarm_test_criteria()
  swarm.start_state(problem, criteria)
  let state = swarm.state()
  assert_eq([0, 1, 2].map(i => state.position(i)[0]), [0.5, 0.75, 0.25])
  assert_eq([0, 1, 2].map(i => state.velocity(i)[0]), [0.0, -0.5, 0.5])
  state.position(0)[0] = 0.125
  assert_eq(state.personal_best_position(0)[0], 0.5)
  swarm.start_state(problem, criteria)
  assert_eq(state.position(0)[0], 0.125)
  assert_eq(state.position(3)[0], 0.5)
  assert_eq(state.personal_best_value(0), 0.5)
  assert_eq(problem.function_evaluation(), 6)
}

///|
test "particle swarm can clear positions alone before restarting" {
  let swarm = @math.ParticleSwarmOptimization::new(
    1,
    Some(CallbackSwarmTopology::new()),
    Some(CallbackSwarmInertia::new()),
    seed=5489,
  )
  let state = swarm.state()
  let positions = state.positions()
  let velocities = state.velocities()
  let personal_values = state.personal_best_values()
  let social_values = state.social_best_values()
  let criteria = swarm_test_criteria()
  swarm.start_state(swarm_test_problem(point => point[0]), criteria)
  velocities[0][0] = 0.125
  positions.clear()

  let problem = @optimization.Problem::new(
    SwarmTestCost::{ evaluate: point => point[0], },
    @optimization.BoundaryConstraint::new(0.0, 2.0),
    initial_value=@linear_algebra.QlArray::new(1),
  )
  swarm.start_state(problem, criteria)

  assert_eq(positions.length(), 1)
  assert_eq(positions[0][0], 1.0)
  assert_eq(velocities.length(), 2)
  assert_eq(velocities[0][0], 0.125)
  assert_eq(velocities[1][0], 0.0)
  assert_eq(personal_values[0], 1.0)
  assert_true(physical_equal(social_values, state.social_best_values()))
}

///|
test "particle swarm can seed only the social-best position vector before starting" {
  let swarm = @math.ParticleSwarmOptimization::new(
    1,
    Some(CallbackSwarmTopology::new()),
    Some(CallbackSwarmInertia::new()),
    seed=5489,
  )
  let state = swarm.state()
  let social_positions = state.social_best_positions()
  social_positions.push(@linear_algebra.QlArray::new(1, fill=0.875))
  let points : Array[Double] = []
  let problem = swarm_test_problem(point => {
    points.push(point[0])
    point[0]
  })
  swarm.start_state(problem, swarm_test_criteria())

  assert_eq(points, [0.5])
  assert_eq(state.positions().length(), 1)
  assert_eq(state.positions()[0][0], 0.5)
  assert_eq(state.velocities().length(), 1)
  assert_eq(state.velocities()[0][0], 0.0)
  assert_eq(state.personal_best_positions().length(), 1)
  assert_eq(state.personal_best_positions()[0][0], 0.5)
  assert_eq(social_positions.length(), 2)
  assert_eq(social_positions[0][0], 0.875)
  assert_eq(social_positions[1][0], 0.0)
}

///|
test "particle swarm preserves v1.44 global and ring social best selection" {
  let global = @math.GlobalTopology::new()
  let ring = @math.KNeighbors::new()
  let swarm = @math.ParticleSwarmOptimization::new(
    3,
    Some(global),
    Some(@math.TrivialInertia::new()),
    seed=5489,
  )
  swarm.start_state(
    swarm_test_problem(point => point[0]),
    swarm_test_criteria(),
  )
  let state = swarm.state()
  global.find_social_best()
  assert_eq(state.social_best_position(0)[0], 0.75)
  assert_eq(state.social_best_value(0), 0.75)
  assert_eq(state.social_best_position(1)[0], 0.0)
  assert_true(
    (Ok(state.social_best_value(1)) catch { e => Err(e) })
    is Err(@base.Failure(_)),
  )
  ring.set_size(3)
  @math.ParticleSwarmTopology::base(ring).init(swarm)
  ring.find_social_best()
  assert_eq(state.social_best_value(2), 0.25)
  assert_eq(state.social_best_position(2)[0], 0.5)
}

///|
test "clubs topology preserves v1.44 membership and index rules" {
  let clubs = @math.ClubsTopology::new(2, 2, 2, 2, 5, seed=1)
  let swarm = @math.ParticleSwarmOptimization::new(
    3,
    Some(clubs),
    Some(@math.TrivialInertia::new()),
    seed=5489,
  )
  swarm.start_state(
    swarm_test_problem(point => point[0]),
    swarm_test_criteria(),
  )
  clubs.find_social_best()
  let state = swarm.state()
  assert_eq(state.social_best_value(2), 0.25)
  assert_eq(state.social_best_position(2)[0], 0.5)
  clubs.find_social_best()
  assert_eq(state.social_best_value(2), @base.QL_MAX_REAL)
  assert_true(
    (Ok(clubs.find_social_best()) catch { e => Err(e) })
    is Err(@base.Requirement(_)),
  )
  let random_clubs = @math.ClubsTopology::new(1, 2, 2, 0, 5, seed=1)
  assert_true(
    (Ok(random_clubs.set_size(1)) catch { e => Err(e) })
    is Err(@base.Requirement(_)),
  )
}

///|
test "adaptive and decreasing inertia preserve v1.44 edge behavior" {
  let adaptive = @math.AdaptiveInertia::new(0.1, 2.0)
  let swarm = @math.ParticleSwarmOptimization::with_omega(
    3,
    Some(@math.GlobalTopology::new()),
    Some(adaptive),
    1.0,
    0.0,
    0.0,
    seed=5489,
  )
  let criteria = swarm_test_criteria()
  let problem = swarm_test_problem(point => point[0])
  swarm.start_state(problem, criteria)
  let state = swarm.state()
  adaptive.set_values()
  assert_eq(state.velocity(2)[0], 0.5)
  state.set_personal_best_value(2, 0.0)
  adaptive.set_values()
  assert_eq(state.velocity(2)[0], 0.25)
  let decreasing = @math.DecreasingInertia::new()
  decreasing.set_size(3, 1, 1.0, criteria)
  assert_true(
    (Ok(decreasing.set_values()) catch { e => Err(e) }) is Err(@base.Failure(_)),
  )
}

///|
test "random inertia and Levy flight use their respective MT19937 streams" {
  let random = @math.SimpleRandomInertia::new(seed=5489)
  let swarm = @math.ParticleSwarmOptimization::with_omega(
    3,
    Some(@math.GlobalTopology::new()),
    Some(random),
    1.0,
    0.0,
    0.0,
    seed=5489,
  )
  let criteria = swarm_test_criteria()
  let problem = swarm_test_problem(point => point[0])
  swarm.start_state(problem, criteria)
  random.set_values()
  let third_draw = (3890346734.0 + 0.5) / 4294967296.0
  @testkit.assert_close_fraction(
    swarm.state().velocity(2)[0],
    0.5 * (0.5 + 0.5 * third_draw),
    1.0e-14,
  )
  let levy = @math.LevyFlightInertia::new(1.0, 0, seed=5489)
  let swarm = @math.ParticleSwarmOptimization::with_omega(
    3,
    Some(@math.GlobalTopology::new()),
    Some(levy),
    1.0,
    0.0,
    0.0,
    seed=5489,
  )
  swarm.start_state(problem, criteria)
  levy.set_values()
  let first_radius_draw = (3499211612.0 + 581869302.0 * 4294967296.0) /
    18446744073709551616.0
  @testkit.assert_close_fraction(
    swarm.state().velocity(0)[0],
    1.0 / first_radius_draw,
    1.0e-14,
  )
}

///|
test "particle swarm preserves constructor and initialization error categories" {
  let invalid_phi = Ok(
    @math.ParticleSwarmOptimization::new(3, None, None, c1=2.0, c2=2.0, seed=1),
  ) catch {
    e => Err(e)
  }
  assert_true(invalid_phi is Err(@base.Postcondition("Invalid phi")))
  let swarm = @math.ParticleSwarmOptimization::new(3, None, None, seed=1)
  let invalid_topology = Ok(
    swarm.start_state(
      swarm_test_problem(point => point[0]),
      swarm_test_criteria(),
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(invalid_topology is Err(@base.Requirement("Invalid topology")))
  let swarm = @math.ParticleSwarmOptimization::new(
    3,
    Some(@math.GlobalTopology::new()),
    None,
    seed=1,
  )
  let invalid_inertia = Ok(
    swarm.start_state(
      swarm_test_problem(point => point[0]),
      swarm_test_criteria(),
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(invalid_inertia is Err(@base.Requirement("Invalid inertia")))
}

///|
suberror StopSearch {
  StopSearch(String)
}

///|
priv struct SwarmReviewTopology {
  base : @math.ParticleSwarmStrategyBase
  stop_at : String
  sizes : Array[Int32]
  owners : Array[@math.ParticleSwarmOptimization]
}

///|
fn SwarmReviewTopology::new(stop_at : String) -> SwarmReviewTopology {
  {
    base: @math.ParticleSwarmStrategyBase::new(),
    stop_at,
    sizes: [],
    owners: [],
  }
}

///|
impl @math.ParticleSwarmTopology for SwarmReviewTopology with fn base(self) {
  self.base
}

///|
impl @math.ParticleSwarmTopology for SwarmReviewTopology with fn set_size(
  self,
  count,
) {
  if self.stop_at == "topology set_size" {
    raise StopSearch(self.stop_at)
  }
  self.sizes.push(count)
}

///|
impl @math.ParticleSwarmTopology for SwarmReviewTopology with fn find_social_best(
  self,
) {
  if self.stop_at == "topology find_social_best" {
    raise StopSearch(self.stop_at)
  }
  let owner = self.base.optimizer()
  self.owners.push(owner)
  for i in 0..<owner.particle_count() {
    self.base.state().social_best_position(i)[0] = 0.75
  }
}

///|
priv struct SwarmReviewInertia {
  base : @math.ParticleSwarmStrategyBase
  stop_at : String
  sizes : Array[(Int32, Double)]
}

///|
fn SwarmReviewInertia::new(stop_at : String) -> SwarmReviewInertia {
  { base: @math.ParticleSwarmStrategyBase::new(), stop_at, sizes: [], }
}

///|
impl @math.ParticleSwarmInertia for SwarmReviewInertia with fn base(self) {
  self.base
}

///|
impl @math.ParticleSwarmInertia for SwarmReviewInertia with fn set_size(
  self,
  count,
  _dimension,
  omega,
  _criteria,
) {
  if self.stop_at == "inertia set_size" {
    raise StopSearch(self.stop_at)
  }
  self.sizes.push((count, omega))
}

///|
impl @math.ParticleSwarmInertia for SwarmReviewInertia with fn init(self, owner) {
  self.base.init(owner)
  if self.stop_at == "inertia init" {
    raise StopSearch(self.stop_at)
  }
}

///|
impl @math.ParticleSwarmInertia for SwarmReviewInertia with fn set_values(self) {
  if self.stop_at == "inertia set_values" {
    raise StopSearch(self.stop_at)
  }
  let owner = self.base.optimizer()
  let (omega, _, _) = owner.coefficients()
  let state = self.base.state()
  for i in 0..<owner.particle_count() {
    state.position(i)[0] = 0.25
    state.personal_best_position(i)[0] = 0.5
    state.velocity(i)[0] = omega
  }
}

///|
test "particle swarm propagates downstream errors from all five strategy callbacks" {
  let criteria = swarm_test_criteria()
  let problem = swarm_test_problem(point => point[0])
  for
    stage in [
      "topology set_size", "topology find_social_best", "inertia set_size", "inertia init",
      "inertia set_values",
    ] {
    let swarm = @math.ParticleSwarmOptimization::new(
      3,
      Some(SwarmReviewTopology::new(stage)),
      Some(SwarmReviewInertia::new(stage)),
      seed=5489,
    )
    let result = Ok(
      ignore(
        @optimization.OptimizationMethod::minimize(swarm, problem, criteria),
      ),
    ) catch {
      StopSearch(actual) => Err(actual)
      error => raise error
    }
    assert_eq(result, Err(stage))
  }
}

///|
test "particle swarm reuses state and takes updated protected configuration on the next search" {
  let initial_topology = SwarmReviewTopology::new("")
  let initial_inertia = SwarmReviewInertia::new("")
  let swarm = @math.ParticleSwarmOptimization::with_omega(
    2,
    Some(initial_topology),
    Some(initial_inertia),
    0.25,
    0.0,
    0.0,
    seed=1,
  )
  let points : Array[Double] = []
  let problem = swarm_test_problem(point => {
    points.push(point[0])
    0.0
  })
  let criteria = swarm_test_criteria()
  ignore(swarm.minimize(problem, criteria))
  assert_eq(initial_topology.sizes, [2])
  assert_eq(initial_inertia.sizes, [(2, 0.25)])
  let state = swarm.state()
  let first_position = state.position(0)
  let initial_rng = swarm.rng()

  let topology = SwarmReviewTopology::new("")
  let inertia = SwarmReviewInertia::new("")
  swarm.set_particle_count(3)
  swarm.set_coefficients(0.125, 0.5, 0.25)
  swarm.set_topology(Some(topology))
  swarm.set_inertia(Some(inertia))
  assert_true(physical_equal(initial_rng, swarm.rng()))
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=5489)
  let reference = rng.copy()
  let expected = 0.375 +
    0.125 * reference.nextReal() +
    0.125 * reference.nextReal()
  swarm.set_rng(rng)
  points.clear()
  ignore(swarm.minimize(problem, criteria))
  assert_eq(topology.sizes, [3])
  assert_eq(inertia.sizes, [(3, 0.125)])
  assert_eq(initial_topology.owners.length(), 2)
  assert_eq(topology.owners.length(), 2)
  assert_eq(problem.function_evaluation(), 9)
  @testkit.assert_close_fraction(points[3], expected, 1.0e-14)
  assert_true(physical_equal(state, swarm.state()))
  assert_true(physical_equal(first_position, state.position(0)))
  assert_true(physical_equal(initial_rng, swarm.rng()))
  assert_eq(
    rng.nextReal(),
    @randomnumbers.MersenneTwisterUniformRng::new(seed=5489).nextReal(),
  )
  for _ in 0..<10 {
    ignore(reference.nextReal())
  }
  assert_eq(swarm.rng().nextReal(), reference.nextReal())
}

///|
priv struct SwarmBoundInertia {
  base : @math.ParticleSwarmStrategyBase
  mut bounds : (@linear_algebra.QlArray, @linear_algebra.QlArray)?
  mut calls : Int32
}

///|
impl @math.ParticleSwarmInertia for SwarmBoundInertia with fn base(self) {
  self.base
}

///|
impl @math.ParticleSwarmInertia for SwarmBoundInertia with fn set_size(
  self,
  _count,
  _dimension,
  _omega,
  _criteria,
) {
  if self.bounds is None {
    self.calls = 0
  }
}

///|
impl @math.ParticleSwarmInertia for SwarmBoundInertia with fn set_values(self) {
  let state = self.base.state()
  self.calls += 1
  match self.bounds {
    None => self.bounds = Some((state.lower_bound(), state.upper_bound()))
    Some((lower, upper)) => {
      @base.ql_assert(
        physical_equal(lower, state.lower_bound()) &&
        physical_equal(upper, state.upper_bound()),
        "swarm bound members must retain their identity",
      )
      if self.calls == 3 {
        @base.ql_assert(
          lower[0] == -2.0 && upper[0] == 2.0,
          "saved bounds must see the new constraint",
        )
        lower[0] = -0.5
        upper[0] = 0.5
      }
    }
  }
  state.velocity(0)[0] = -10.0
  state.velocity(1)[0] = 10.0
}

///|
test "particle swarm kept bounds stay writable after reinitialization and affect clipping" {
  let inertia = SwarmBoundInertia::{
    base: @math.ParticleSwarmStrategyBase::new(),
    bounds: None,
    calls: 0,
  }
  let swarm = @math.ParticleSwarmOptimization::with_omega(
    2,
    Some(@math.GlobalTopology::new()),
    Some(inertia),
    1.0,
    0.0,
    0.0,
    seed=5489,
  )
  let criteria = swarm_test_criteria()
  ignore(swarm.minimize(swarm_test_problem(_ => 0.0), criteria))
  let points : Array[Double] = []
  let cost = SwarmTestCost::{
    evaluate: point => {
      points.push(point[0])
      0.0
    },
  }
  let wider_problem = @optimization.Problem::new(
    cost,
    @optimization.BoundaryConstraint::new(-2.0, 2.0),
    initial_value=@linear_algebra.QlArray::new(1),
  )
  ignore(swarm.minimize(wider_problem, criteria))
  assert_eq(points, [0.0, 1.0, -0.5, 0.5, -0.5, 0.5])
  assert_true(physical_equal(inertia.base.optimizer(), swarm))
}

///|
test "particle swarm rebinds shared topology and default inertia to the current optimizer" {
  let topology = SwarmReviewTopology::new("")
  let inertia = @math.TrivialInertia::new()
  let inertia_base = @math.ParticleSwarmInertia::base(inertia)
  let first = @math.ParticleSwarmOptimization::new(
    2,
    Some(topology),
    Some(inertia),
    seed=1,
  )
  let second = @math.ParticleSwarmOptimization::new(
    3,
    Some(topology),
    Some(inertia),
    seed=2,
  )
  let criteria = swarm_test_criteria()
  let problem = swarm_test_problem(_ => 0.0)
  ignore(first.minimize(problem, criteria))
  assert_true(physical_equal(inertia_base.optimizer(), first))
  ignore(second.minimize(problem, criteria))
  assert_true(physical_equal(inertia_base.optimizer(), second))
  assert_true(physical_equal(inertia_base.state(), second.state()))
  assert_eq(topology.sizes, [2, 3])
  assert_eq(topology.owners.length(), 4)
  assert_true(physical_equal(topology.owners[0], first))
  assert_true(physical_equal(topology.owners[2], second))
  assert_true(physical_equal(topology.base.optimizer(), second))
}

///|
priv struct CallbackSwarmTopology {
  base : @math.ParticleSwarmStrategyBase
  on_size : (Int32) -> Unit raise
  on_search : (@math.ParticleSwarmOptimization) -> Unit raise
}

///|
fn CallbackSwarmTopology::new(
  on_size~ : (Int32) -> Unit raise = _ => (),
  on_search~ : (@math.ParticleSwarmOptimization) -> Unit raise = _ => (),
) -> CallbackSwarmTopology {
  { base: @math.ParticleSwarmStrategyBase::new(), on_size, on_search, }
}

///|
impl @math.ParticleSwarmTopology for CallbackSwarmTopology with fn base(self) {
  self.base
}

///|
impl @math.ParticleSwarmTopology for CallbackSwarmTopology with fn set_size(
  self,
  count,
) {
  (self.on_size)(count)
}

///|
impl @math.ParticleSwarmTopology for CallbackSwarmTopology with fn find_social_best(
  self,
) {
  (self.on_search)(self.base.optimizer())
}

///|
priv struct CallbackSwarmInertia {
  base : @math.ParticleSwarmStrategyBase
  on_init : (@math.ParticleSwarmOptimization) -> Unit raise
  on_size : (Int32, Int32) -> Unit raise
  on_update : (@math.ParticleSwarmOptimization) -> Unit raise
}

///|
fn CallbackSwarmInertia::new(
  on_init~ : (@math.ParticleSwarmOptimization) -> Unit raise = _ => (),
  on_size~ : (Int32, Int32) -> Unit raise = (_, _) => (),
  on_update~ : (@math.ParticleSwarmOptimization) -> Unit raise = _ => (),
) -> CallbackSwarmInertia {
  { base: @math.ParticleSwarmStrategyBase::new(), on_init, on_size, on_update, }
}

///|
impl @math.ParticleSwarmInertia for CallbackSwarmInertia with fn base(self) {
  self.base
}

///|
impl @math.ParticleSwarmInertia for CallbackSwarmInertia with fn init(
  self,
  owner,
) {
  self.base.init(owner)
  (self.on_init)(owner)
}

///|
impl @math.ParticleSwarmInertia for CallbackSwarmInertia with fn set_size(
  self,
  count,
  dimension,
  _omega,
  _criteria,
) {
  (self.on_size)(count, dimension)
}

///|
impl @math.ParticleSwarmInertia for CallbackSwarmInertia with fn set_values(
  self,
) {
  (self.on_update)(self.base.optimizer())
}

///|
test "particle swarm initializes and binds the strategies selected by sizing callbacks" {
  let swarm = @math.ParticleSwarmOptimization::with_omega(
    3,
    None,
    None,
    1.0,
    0.0,
    0.0,
    seed=1,
  )
  let final_topology = CallbackSwarmTopology::new()
  let chosen = CallbackSwarmInertia::new(on_size=(count, dimension) => {
    assert_eq((count, dimension), (2, 1))
    swarm.set_particle_count(1)
    swarm.set_topology(Some(final_topology))
  })
  let initial = CallbackSwarmInertia::new(on_size=(_, _) => {
    fail("unexpected original inertia")
  })
  let topology = CallbackSwarmTopology::new(on_size=count => {
    assert_eq(count, 3)
    swarm.set_particle_count(2)
    swarm.set_inertia(Some(chosen))
  })
  swarm.set_inertia(Some(initial))
  swarm.set_topology(Some(topology))
  let problem = swarm_test_problem(_ => 0.0)
  swarm.start_state(problem, swarm_test_criteria())
  assert_eq(problem.function_evaluation(), 1)
  assert_true(physical_equal(chosen.base.optimizer(), swarm))
  assert_true(physical_equal(final_topology.base.optimizer(), swarm))
  assert_true((Ok(swarm.state().position(1)) catch { e => Err(e) }) is Err(_))
  assert_true(
    (Ok(swarm.state().personal_best_value(1)) catch { e => Err(e) }) is Err(_),
  )
  let social = Ok(swarm.state().social_best_value(1)) catch { e => Err(e) }
  assert_true(
    social is Err(@base.Failure("Particle swarm index out of bounds")),
  )
}

///|
priv struct SwarmCallbackConstraint {
  on_bound : (Bool) -> Unit raise @base.QlError
}

///|
impl @optimization.ConstraintImpl for SwarmCallbackConstraint with fn is_satisfied(
  _self,
  _point,
) {
  true
}

///|
impl @optimization.ConstraintImpl for SwarmCallbackConstraint with fn lower_bound(
  self,
  point,
) {
  (self.on_bound)(false)
  @linear_algebra.QlArray::new(point.length())
}

///|
impl @optimization.ConstraintImpl for SwarmCallbackConstraint with fn upper_bound(
  self,
  point,
) {
  (self.on_bound)(true)
  @linear_algebra.QlArray::new(point.length(), fill=1.0)
}

///|
test "particle swarm reads the active count after bounds and each initial evaluation" {
  for change_at_bound in [true, false] {
    let swarm = @math.ParticleSwarmOptimization::with_omega(
      3,
      Some(CallbackSwarmTopology::new()),
      Some(CallbackSwarmInertia::new()),
      1.0,
      0.0,
      0.0,
      seed=1,
    )
    let topology = CallbackSwarmTopology::new()
    let inertia = CallbackSwarmInertia::new()
    let constraint = @optimization.Constraint::new(implementation=SwarmCallbackConstraint::{
      on_bound: upper => {
        if !upper && change_at_bound {
          swarm.set_particle_count(2)
        }
      },
    })
    let cost = SwarmTestCost::{
      evaluate: _ => {
        if !change_at_bound {
          swarm.set_particle_count(2)
        }
        swarm.set_topology(Some(topology))
        swarm.set_inertia(Some(inertia))
        0.0
      },
    }
    let problem = @optimization.Problem::new(
      cost,
      constraint,
      initial_value=@linear_algebra.QlArray::new(1),
    )
    swarm.start_state(problem, swarm_test_criteria())
    assert_eq(problem.function_evaluation(), 2)
    assert_true(physical_equal(topology.base.optimizer(), swarm))
    assert_true(physical_equal(inertia.base.optimizer(), swarm))
    assert_true((Ok(swarm.state().position(2)) catch { e => Err(e) }) is Err(_))
  }
}

///|
test "particle swarm initializes added particles when a callback increases the count" {
  for
    grow_at in [
      "topology size", "inertia size", "upper bound", "lower bound", "objective",
    ] {
    let swarm = @math.ParticleSwarmOptimization::with_omega(
      2,
      None,
      None,
      1.0,
      0.0,
      0.0,
      seed=1,
    )
    let state = swarm.state()
    let resize = fn() raise @base.QlError {
      state.personal_best_values().resize(3)
      state.social_best_values().resize(3)
      state.social_best_values()[2] = 9.0
      swarm.set_particle_count(3)
    }
    swarm.set_topology(
      Some(
        CallbackSwarmTopology::new(on_size=_ => {
          if grow_at == "topology size" {
            swarm.set_particle_count(3)
          }
        }),
      ),
    )
    swarm.set_inertia(
      Some(
        CallbackSwarmInertia::new(on_size=(_, _) => {
          if grow_at == "inertia size" {
            swarm.set_particle_count(3)
          }
        }),
      ),
    )
    let constraint = @optimization.Constraint::new(implementation=SwarmCallbackConstraint::{
      on_bound: upper => {
        if (upper && grow_at == "upper bound") ||
          (!upper && grow_at == "lower bound") {
          resize()
        }
      },
    })
    let points : Array[Double] = []
    let cost = SwarmTestCost::{
      evaluate: point => {
        points.push(point[0])
        if grow_at == "objective" && points.length() == 2 {
          resize()
          assert_eq(state.personal_best_value(0), 1.0)
        }
        points.length().to_double()
      },
    }
    let problem = @optimization.Problem::new(
      cost,
      constraint,
      initial_value=@linear_algebra.QlArray::new(1),
    )
    swarm.start_state(problem, swarm_test_criteria())
    assert_eq(points, [0.5, 0.75, 0.25])
    assert_eq(state.position(2)[0], 0.25)
    assert_eq(state.personal_best_position(2)[0], 0.25)
    assert_eq(state.personal_best_value(2), 3.0)
    if grow_at == "topology size" || grow_at == "inertia size" {
      let social = Ok(state.social_best_value(2)) catch { e => Err(e) }
      assert_true(
        social
        is Err(
          @base.Failure("Particle swarm social-best value is uninitialized"),
        ),
      )
    } else {
      assert_eq(state.social_best_value(2), 9.0)
    }
  }
}

///|
test "particle swarm moves and evaluates a particle appended by a callback" {
  for grow_at in ["inertia init", "topology", "inertia", "objective"] {
    let append = fn(owner : @math.ParticleSwarmOptimization) raise {
      if owner.particle_count() == 2 {
        let state = owner.state()
        let position = @linear_algebra.QlArray::new(1, fill=0.125)
        state.positions().push(position.copy())
        state.velocities().push(position.copy())
        state.personal_best_positions().push(position.copy())
        state.social_best_positions().push(position.copy())
        position[0] = 1.0
        state.personal_best_values().resize(3)
        state.personal_best_values()[2] = 0.0
        state.social_best_values().resize(3)
        state.social_best_values()[2] = 9.0
        owner.set_particle_count(3)
      }
    }
    let swarm = @math.ParticleSwarmOptimization::with_omega(
      2,
      Some(
        CallbackSwarmTopology::new(on_search=owner => {
          if grow_at == "topology" {
            append(owner)
          }
        }),
      ),
      Some(
        CallbackSwarmInertia::new(
          on_init=owner => if grow_at == "inertia init" { append(owner) },
          on_update=owner => if grow_at == "inertia" { append(owner) },
        ),
      ),
      1.0,
      0.0,
      0.0,
      seed=1,
    )
    let points : Array[Double] = []
    let problem = swarm_test_problem(point => {
      points.push(point[0])
      if grow_at == "objective" && points.length() == 3 {
        append(swarm)
      }
      0.0
    })
    ignore(swarm.minimize(problem, swarm_test_criteria()))
    assert_eq(points.length(), 8)
    assert_eq((points[4], points[7]), (0.25, 0.375))
    let state = swarm.state()
    assert_eq(state.personal_best_position(2)[0], 0.125)
    assert_eq(state.social_best_position(2)[0], 0.125)
    assert_eq(state.personal_best_value(2), 0.0)
    assert_eq(state.social_best_value(2), 9.0)
  }
}

///|
test "particle swarm dispatches live strategies and rechecks the active count during iteration" {
  for shrink_at in ["topology", "inertia", "objective"] {
    let calls : Array[String] = []
    let final_topology = CallbackSwarmTopology::new(on_search=_ => {
      calls.push("objective topology")
    })
    let final_inertia = CallbackSwarmInertia::new(on_update=_ => {
      calls.push("objective inertia")
    })
    let other_topology = CallbackSwarmTopology::new(on_search=_ => {
      calls.push("replacement topology")
    })
    let chosen_inertia = CallbackSwarmInertia::new(on_update=owner => {
      calls.push("replacement inertia")
      owner.set_topology(Some(other_topology))
      if shrink_at == "inertia" {
        owner.set_particle_count(2)
      }
    })
    let topology = CallbackSwarmTopology::new(on_search=owner => {
      calls.push("initial topology")
      owner.set_inertia(Some(chosen_inertia))
      if shrink_at == "topology" {
        owner.set_particle_count(2)
      }
    })
    let original_inertia = CallbackSwarmInertia::new(on_update=_ => {
      fail("unexpected original inertia")
    })
    let swarm = @math.ParticleSwarmOptimization::with_omega(
      3,
      Some(topology),
      Some(original_inertia),
      1.0,
      0.0,
      0.0,
      seed=1,
    )
    other_topology.base.init(swarm)
    chosen_inertia.base.init(swarm)
    final_topology.base.init(swarm)
    final_inertia.base.init(swarm)
    let mut evaluations = 0
    let problem = swarm_test_problem(_ => {
      evaluations += 1
      if shrink_at == "objective" && evaluations == 4 {
        swarm.set_particle_count(2)
        swarm.set_topology(Some(final_topology))
        swarm.set_inertia(Some(final_inertia))
      }
      0.0
    })
    ignore(swarm.minimize(problem, swarm_test_criteria()))
    assert_eq(evaluations, 7)
    let expected = if shrink_at == "objective" {
      [
        "initial topology", "replacement inertia", "objective topology", "objective inertia",
      ]
    } else {
      [
        "initial topology", "replacement inertia", "replacement topology", "replacement inertia",
      ]
    }
    assert_eq(calls, expected)
  }
}

///|
test "particle swarm supports reducing active dimensions and rebuilding the particle vectors" {
  let inertia = CallbackSwarmInertia::new(on_update=owner => {
    let state = owner.state()
    state.set_dimension(1)
    state.velocity(0)[0] = 0.125
    state.velocity(0)[1] = 0.125
  })
  let swarm = @math.ParticleSwarmOptimization::with_omega(
    1,
    Some(CallbackSwarmTopology::new()),
    Some(inertia),
    1.0,
    0.0,
    0.0,
    seed=1,
  )
  let points : Array[(Double, Double)] = []
  let cost = SwarmTestCost::{
    evaluate: point => {
      points.push((point[0], point[1]))
      0.0
    },
  }
  let problem = @optimization.Problem::new(
    cost,
    @optimization.BoundaryConstraint::new(0.0, 1.0),
    initial_value=@linear_algebra.QlArray::new(2),
  )
  let criteria = swarm_test_criteria()
  ignore(swarm.minimize(problem, criteria))
  assert_eq(points, [(0.5, 0.5), (0.625, 0.5), (0.75, 0.5)])
  let state = swarm.state()
  state.positions().clear()
  state.velocities().clear()
  state.personal_best_positions().clear()
  state.social_best_positions().clear()
  swarm.start_state(problem, criteria)
  assert_eq(state.dimension(), 2)
  assert_eq(state.position(0)[0], 0.5)
  assert_eq(state.velocity(0)[0], 0.0)
  assert_eq(state.personal_best_position(0)[0], 0.5)
  assert_eq(state.social_best_position(0)[0], 0.0)
  assert_true((Ok(state.position(1)) catch { e => Err(e) }) is Err(_))
}

///|
test "particle swarm assignments copy an advanced generator state independently" {
  let source = @randomnumbers.MersenneTwisterUniformRng::new(seed=5489)
  ignore(source.nextReal())
  let reference = source.copy()
  let trajectories : Array[Array[Double]] = []
  for _ in 0..<2 {
    let swarm = @math.ParticleSwarmOptimization::with_omega(
      2,
      Some(@math.GlobalTopology::new()),
      Some(@math.TrivialInertia::new()),
      0.5,
      0.5,
      0.5,
      seed=1,
    )
    let retained = swarm.rng()
    swarm.set_rng(source)
    assert_true(physical_equal(retained, swarm.rng()))
    let next = reference.copy()
    assert_eq(retained.nextInt32(), next.nextInt32())
    assert_eq(retained.next().value, next.nextReal())
    let points : Array[Double] = []
    let problem = swarm_test_problem(point => {
      points.push(point[0])
      0.0
    })
    ignore(swarm.minimize(problem, swarm_test_criteria()))
    trajectories.push(points)
    for _ in 0..<8 {
      ignore(next.nextReal())
    }
    assert_eq(retained.nextReal(), next.nextReal())
  }
  assert_eq(trajectories[0], trajectories[1])
  assert_eq(source.nextReal(), reference.nextReal())
}
