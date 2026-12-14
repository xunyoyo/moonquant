// Ported from QuantLib v1.44 ql/experimental/math/particleswarmoptimization.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/particleswarmoptimization.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Andres Hernandez

///|
/// The protected particle vectors, objective values and bounds of the optimizer.
pub struct ParticleSwarmState {
  priv positions : Array[@linear_algebra.QlArray]
  priv velocities : Array[@linear_algebra.QlArray]
  priv personal_best_positions : Array[@linear_algebra.QlArray]
  priv social_best_positions : Array[@linear_algebra.QlArray]
  priv personal_best_values : @linear_algebra.QlArray
  priv social_best_values : @linear_algebra.QlArray
  priv lower : @linear_algebra.QlArray
  priv upper : @linear_algebra.QlArray
  priv mut dimension : Int32
}

///|
fn ParticleSwarmState::new() -> ParticleSwarmState {
  {
    positions: [],
    velocities: [],
    personal_best_positions: [],
    social_best_positions: [],
    personal_best_values: @linear_algebra.QlArray::from_iter(Iter::empty()),
    social_best_values: @linear_algebra.QlArray::from_iter(Iter::empty()),
    lower: @linear_algebra.QlArray::from_iter(Iter::empty()),
    upper: @linear_algebra.QlArray::from_iter(Iter::empty()),
    dimension: 0,
  }
}

///|
/// The protected X_ vector. Changes are visible to the optimizer and strategies.
pub fn ParticleSwarmState::positions(
  self : ParticleSwarmState,
) -> Array[@linear_algebra.QlArray] {
  self.positions
}

///|
/// The protected V_ vector.
pub fn ParticleSwarmState::velocities(
  self : ParticleSwarmState,
) -> Array[@linear_algebra.QlArray] {
  self.velocities
}

///|
/// The protected pBX_ vector.
pub fn ParticleSwarmState::personal_best_positions(
  self : ParticleSwarmState,
) -> Array[@linear_algebra.QlArray] {
  self.personal_best_positions
}

///|
/// The protected gBX_ vector.
pub fn ParticleSwarmState::social_best_positions(
  self : ParticleSwarmState,
) -> Array[@linear_algebra.QlArray] {
  self.social_best_positions
}

///|
/// The protected pBF_ array.
pub fn ParticleSwarmState::personal_best_values(
  self : ParticleSwarmState,
) -> @linear_algebra.QlArray {
  self.personal_best_values
}

///|
/// The protected gBF_ array. Entries start with a reserved quiet NaN until set.
pub fn ParticleSwarmState::social_best_values(
  self : ParticleSwarmState,
) -> @linear_algebra.QlArray {
  self.social_best_values
}

///|
/// D0317 / D0361: the protected vectors in QuantLib assume valid indices.
fn[T] swarm_at(items : Array[T], index : Int32) -> T raise @base.QlError {
  guard items.get(index) is Some(value) else {
    return @base.ql_fail("Particle swarm index out of bounds")
  }
  value
}

///|
/// Returns the mutable position buffer for a particle.
pub fn ParticleSwarmState::position(
  self : ParticleSwarmState,
  particle : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  swarm_at(self.positions, particle)
}

///|
/// Returns the mutable velocity buffer for a particle.
pub fn ParticleSwarmState::velocity(
  self : ParticleSwarmState,
  particle : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  swarm_at(self.velocities, particle)
}

///|
/// Returns the mutable personal-best position buffer for a particle.
pub fn ParticleSwarmState::personal_best_position(
  self : ParticleSwarmState,
  particle : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  swarm_at(self.personal_best_positions, particle)
}

///|
/// Returns the mutable social-best position buffer for a particle.
pub fn ParticleSwarmState::social_best_position(
  self : ParticleSwarmState,
  particle : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  swarm_at(self.social_best_positions, particle)
}

///|
pub fn ParticleSwarmState::personal_best_value(
  self : ParticleSwarmState,
  particle : Int32,
) -> Double raise @base.QlError {
  self.personal_best_values.get_checked(particle)
}

///|
pub fn ParticleSwarmState::set_personal_best_value(
  self : ParticleSwarmState,
  particle : Int32,
  value : Double,
) -> Unit raise @base.QlError {
  self.personal_best_values.set_checked(particle, value)
}

///|
// D0317: QuantLib allocates gBF_ without initializing its elements.
const SWARM_UNINITIALIZED_SOCIAL_BEST_BITS : UInt64 = 0x7ff8000000000001UL

///|
pub fn ParticleSwarmState::social_best_value(
  self : ParticleSwarmState,
  particle : Int32,
) -> Double raise @base.QlError {
  let values = self.social_best_values
  guard particle >= 0 && particle < values.length() else {
    return @base.ql_fail("Particle swarm index out of bounds")
  }
  let value = values[particle]
  guard value.reinterpret_as_uint64() != SWARM_UNINITIALIZED_SOCIAL_BEST_BITS else {
    return @base.ql_fail("Particle swarm social-best value is uninitialized")
  }
  value
}

///|
pub fn ParticleSwarmState::set_social_best_value(
  self : ParticleSwarmState,
  particle : Int32,
  value : Double,
) -> Unit raise @base.QlError {
  let values = self.social_best_values
  guard particle >= 0 && particle < values.length() else {
    return @base.ql_fail("Particle swarm index out of bounds")
  }
  values[particle] = value
}

///|
/// The protected lX_ array.
pub fn ParticleSwarmState::lower_bound(
  self : ParticleSwarmState,
) -> @linear_algebra.QlArray {
  self.lower
}

///|
/// The protected uX_ array.
pub fn ParticleSwarmState::upper_bound(
  self : ParticleSwarmState,
) -> @linear_algebra.QlArray {
  self.upper
}

///|
pub fn ParticleSwarmState::dimension(self : ParticleSwarmState) -> Int32 {
  self.dimension
}

///|
/// Sets the protected coordinate count without resizing existing particles.
pub fn ParticleSwarmState::set_dimension(
  self : ParticleSwarmState,
  dimension : Int32,
) -> Unit {
  self.dimension = dimension
}

///|
/// Protected state shared by QuantLib's Topology and Inertia subclasses.
pub struct ParticleSwarmStrategyBase {
  priv mut owner : ParticleSwarmOptimization?
}

///|
pub fn ParticleSwarmStrategyBase::new() -> ParticleSwarmStrategyBase {
  { owner: None, }
}

///|
/// Binds the strategy to the optimizer, as in the C++ base init hook.
pub fn ParticleSwarmStrategyBase::init(
  self : ParticleSwarmStrategyBase,
  optimizer : ParticleSwarmOptimization,
) -> Unit {
  self.owner = Some(optimizer)
}

///|
/// The currently bound optimizer, corresponding to the protected pso_ pointer.
pub fn ParticleSwarmStrategyBase::optimizer(
  self : ParticleSwarmStrategyBase,
) -> ParticleSwarmOptimization raise @base.QlError {
  guard self.owner is Some(optimizer) else {
    // D0317: the original pointers are valid only after init.
    return @base.ql_fail("Particle swarm strategy is uninitialized")
  }
  optimizer
}

///|
pub fn ParticleSwarmStrategyBase::state(
  self : ParticleSwarmStrategyBase,
) -> ParticleSwarmState raise @base.QlError {
  self.optimizer().state
}

///|
/// QuantLib's nested ParticleSwarmOptimization::Topology interface.
pub(open) trait ParticleSwarmTopology {
  fn base(Self) -> ParticleSwarmStrategyBase
  fn set_size(Self, Int32) -> Unit raise
  fn find_social_best(Self) -> Unit raise
}

///|
/// QuantLib's nested ParticleSwarmOptimization::Inertia interface.
pub(open) trait ParticleSwarmInertia {
  fn base(Self) -> ParticleSwarmStrategyBase
  fn set_size(Self, Int32, Int32, Double, @optimization.EndCriteria) -> Unit raise
  fn set_values(Self) -> Unit raise
  /// Protected virtual hook in QuantLib, called after initializing the population.
  fn init(Self, ParticleSwarmOptimization) -> Unit raise = _
}

///|
impl ParticleSwarmInertia with fn init(self, optimizer) {
  self.base().init(optimizer)
}

///|
/// A live reference to the optimizer's protected MT19937 member.
pub struct ParticleSwarmRng {
  priv mut generator : @randomnumbers.MersenneTwisterUniformRng
}

///|
pub fn ParticleSwarmRng::nextReal(self : ParticleSwarmRng) -> Double {
  self.generator.nextReal()
}

///|
pub fn ParticleSwarmRng::nextInt32(self : ParticleSwarmRng) -> UInt32 {
  self.generator.nextInt32()
}

///|
pub fn ParticleSwarmRng::next(
  self : ParticleSwarmRng,
) -> @randomnumbers.Sample[Double] {
  @randomnumbers.UniformRng::next(self.generator)
}

///|
pub impl @randomnumbers.UniformRng for ParticleSwarmRng with fn next(self) {
  self.next()
}

///|
pub impl @randomnumbers.UniformInt32Rng for ParticleSwarmRng with fn next_int32(
  self,
) {
  self.nextInt32().to_uint64()
}

///|
/// Takes an independent snapshot of the current generator state.
pub fn ParticleSwarmRng::copy(
  self : ParticleSwarmRng,
) -> @randomnumbers.MersenneTwisterUniformRng {
  self.generator.copy()
}

///|
pub struct ParticleSwarmOptimization {
  priv state : ParticleSwarmState
  priv mut particle_count : Int32
  priv mut omega : Double
  priv mut cognitive : Double
  priv mut social : Double
  priv rng : ParticleSwarmRng
  priv mut topology : &ParticleSwarmTopology?
  priv mut inertia : &ParticleSwarmInertia?
}

///|
/// Constructs a swarm using the Clerc–Kennedy constriction factor.
pub fn ParticleSwarmOptimization::new(
  particle_count : Int32,
  topology : &ParticleSwarmTopology?,
  inertia : &ParticleSwarmInertia?,
  c1~ : Double = 2.05,
  c2~ : Double = 2.05,
  seed? : UInt64,
) -> ParticleSwarmOptimization raise @base.QlError {
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(
    seed=firefly_seed(seed),
  )
  let phi = c1 + c2
  let discriminant = phi * phi - 4.0 * phi
  @base.ql_ensure(discriminant != 0.0, "Invalid phi")
  let omega = 2.0 / (2.0 - phi - discriminant.sqrt()).abs()
  {
    state: ParticleSwarmState::new(),
    particle_count,
    omega,
    cognitive: omega * c1,
    social: omega * c2,
    rng: { generator: rng, },
    topology,
    inertia,
  }
}

///|
/// Constructs a swarm using an explicit inertia coefficient.
pub fn ParticleSwarmOptimization::with_omega(
  particle_count : Int32,
  topology : &ParticleSwarmTopology?,
  inertia : &ParticleSwarmInertia?,
  omega : Double,
  c1 : Double,
  c2 : Double,
  seed? : UInt64,
) -> ParticleSwarmOptimization {
  {
    state: ParticleSwarmState::new(),
    particle_count,
    omega,
    cognitive: c1,
    social: c2,
    rng: {
      generator: @randomnumbers.MersenneTwisterUniformRng::new(
        seed=firefly_seed(seed),
      ),
    },
    topology,
    inertia,
  }
}

///|
/// Provides the optimizer's protected state to derived optimizers and strategies.
pub fn ParticleSwarmOptimization::state(
  self : ParticleSwarmOptimization,
) -> ParticleSwarmState {
  self.state
}

///|
pub fn ParticleSwarmOptimization::particle_count(
  self : ParticleSwarmOptimization,
) -> Int32 {
  self.particle_count
}

///|
/// Sets the number of active particles for subsequent operations.
pub fn ParticleSwarmOptimization::set_particle_count(
  self : ParticleSwarmOptimization,
  particle_count : Int32,
) -> Unit {
  self.particle_count = particle_count
}

///|
/// Returns the protected inertia, cognitive and social coefficients.
pub fn ParticleSwarmOptimization::coefficients(
  self : ParticleSwarmOptimization,
) -> (Double, Double, Double) {
  (self.omega, self.cognitive, self.social)
}

///|
/// Updates the protected inertia, cognitive and social coefficients.
pub fn ParticleSwarmOptimization::set_coefficients(
  self : ParticleSwarmOptimization,
  omega : Double,
  c1 : Double,
  c2 : Double,
) -> Unit {
  self.omega = omega
  self.cognitive = c1
  self.social = c2
}

///|
/// Returns the optimizer's protected random generator.
pub fn ParticleSwarmOptimization::rng(
  self : ParticleSwarmOptimization,
) -> ParticleSwarmRng {
  self.rng
}

///|
/// Copies the generator's state into the member seen by existing references.
pub fn ParticleSwarmOptimization::set_rng(
  self : ParticleSwarmOptimization,
  rng : @randomnumbers.MersenneTwisterUniformRng,
) -> Unit {
  self.rng.generator = rng.copy()
}

///|
pub fn ParticleSwarmOptimization::topology(
  self : ParticleSwarmOptimization,
) -> &ParticleSwarmTopology? {
  self.topology
}

///|
/// Selects the topology used at the next topology call.
pub fn ParticleSwarmOptimization::set_topology(
  self : ParticleSwarmOptimization,
  topology : &ParticleSwarmTopology?,
) -> Unit {
  self.topology = topology
}

///|
pub fn ParticleSwarmOptimization::inertia(
  self : ParticleSwarmOptimization,
) -> &ParticleSwarmInertia? {
  self.inertia
}

///|
/// Selects the inertia used at the next inertia call.
pub fn ParticleSwarmOptimization::set_inertia(
  self : ParticleSwarmOptimization,
  inertia : &ParticleSwarmInertia?,
) -> Unit {
  self.inertia = inertia
}

///|
fn ParticleSwarmOptimization::require_topology(
  self : ParticleSwarmOptimization,
) -> &ParticleSwarmTopology raise @base.QlError {
  guard self.topology is Some(topology) else {
    // D0317: a callback may clear the strategy after the initial checks.
    return @base.ql_fail("Invalid topology")
  }
  topology
}

///|
fn ParticleSwarmOptimization::require_inertia(
  self : ParticleSwarmOptimization,
) -> &ParticleSwarmInertia raise @base.QlError {
  guard self.inertia is Some(inertia) else {
    // D0317: a callback may clear the strategy after the initial checks.
    return @base.ql_fail("Invalid inertia")
  }
  inertia
}

///|
/// Uses alternating coordinates of each Sobol point for position and velocity.
pub fn ParticleSwarmOptimization::start_state(
  self : ParticleSwarmOptimization,
  problem : @optimization.Problem,
  end_criteria : @optimization.EndCriteria,
) -> Unit raise {
  guard self.topology is Some(topology) else {
    return @base.ql_require(false, "Invalid topology")
  }
  @base.ql_require(self.inertia is Some(_), "Invalid inertia")
  let state = self.state
  state.dimension = problem.current_value().length()
  topology.set_size(self.particle_count)
  self
  .require_inertia()
  .set_size(self.particle_count, state.dimension, self.omega, end_criteria)
  let count = self.particle_count
  state.personal_best_values.resize(count)
  state.social_best_values.resize(count)
  let uninitialized = SWARM_UNINITIALIZED_SOCIAL_BEST_BITS.reinterpret_as_double()
  for i in 0..<count {
    state.personal_best_values[i] = 0.0
    state.social_best_values[i] = uninitialized
  }
  let constraint = problem.constraint()
  // Strategies can retain references to the bound members across searches.
  swarm_assign(state.upper, constraint.upper_bound(problem.current_value()))
  swarm_assign(state.lower, constraint.lower_bound(problem.current_value()))
  let widths = state.upper.sub_checked(state.lower)
  let dimension = state.dimension
  @base.ql_require(
    dimension >= 0 && dimension <= 1073741823,
    "Invalid particle swarm dimension",
  )
  let sobol = @randomnumbers.SobolRsg::new(dimension * 2)
  // QuantLib v1.44 startState appends position and velocity vectors on each call.
  for i = 0; i < self.particle_count; i = i + 1 {
    // An earlier evaluation may have changed the active dimensions.
    let dimension = state.dimension
    @base.ql_require(
      dimension >= 0 && dimension <= sobol.dimension() / 2,
      "Particle swarm Sobol coordinate index out of bounds",
    )
    let sample = sobol.nextSequence().value
    let position = @linear_algebra.QlArray::new(dimension)
    let velocity = @linear_algebra.QlArray::new(dimension)
    state.positions.push(position)
    state.velocities.push(velocity)
    state.social_best_positions.push(@linear_algebra.QlArray::new(dimension))
    for j in 0..<dimension {
      position[j] = state.lower.get_checked(j) +
        widths.get_checked(j) * sample[2 * j]
      velocity[j] = widths[j] * (2.0 * sample[2 * j + 1] - 1.0)
    }
    state.personal_best_positions.push(position.copy())
    let value = problem.value(position.copy())
    state.personal_best_values.set_checked(i, value)
  }
  self.require_topology().base().init(self)
  self.require_inertia().init(self)
}

///|
fn swarm_assign(
  destination : @linear_algebra.QlArray,
  source : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  if !physical_equal(destination, source) {
    destination.resize(source.length())
    for i in 0..<source.length() {
      destination[i] = source[i]
    }
  }
}

///|
fn ParticleSwarmOptimization::move_particle(
  self : ParticleSwarmOptimization,
  position : @linear_algebra.QlArray,
  velocity : @linear_algebra.QlArray,
  personal_best : @linear_algebra.QlArray,
  social_best : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  let state = self.state
  let dimension = state.dimension
  // D0361: protected buffers may be shorter after a dimension change.
  @base.ql_require(
    dimension >= 0 &&
    position.length() >= dimension &&
    velocity.length() >= dimension &&
    personal_best.length() >= dimension &&
    social_best.length() >= dimension &&
    state.lower.length() >= dimension &&
    state.upper.length() >= dimension,
    "Particle swarm coordinate index out of bounds",
  )
  for j in 0..<dimension {
    velocity[j] += self.cognitive *
      self.rng.nextReal() *
      (personal_best[j] - position[j]) +
      self.social * self.rng.nextReal() * (social_best[j] - position[j])
    position[j] += velocity[j]
    if position[j] < state.lower[j] {
      position[j] = state.lower[j]
      velocity[j] = 0.0
    } else if position[j] > state.upper[j] {
      position[j] = state.upper[j]
      velocity[j] = 0.0
    }
  }
}

///|
pub fn ParticleSwarmOptimization::minimize(
  self : ParticleSwarmOptimization,
  problem : @optimization.Problem,
  end_criteria : @optimization.EndCriteria,
) -> @optimization.Type raise {
  @base.ql_require(
    !problem.constraint().empty(),
    "PSO is a constrained optimizer",
  )
  problem.reset()
  let max_iterations = end_criteria.max_iterations().to_int64()
  let max_stationary = end_criteria.max_stationary_state_iterations().to_int64()
  self.start_state(problem, end_criteria)
  let state = self.state
  let mut best_value = @base.QL_MAX_REAL
  let mut best_particle = 0
  for i in 0..<self.particle_count {
    let value = state.personal_best_values.get_checked(i)
    if value < best_value {
      best_value = value
      best_particle = i
    }
  }
  let termination = for iteration = 1L, stationary = 1L {
    if iteration > max_iterations {
      break @optimization.Type::MaxIterations
    }
    if stationary > max_stationary {
      break @optimization.Type::StationaryPoint
    }
    self.require_topology().find_social_best()
    self.require_inertia().set_values()
    let mut next_stationary = stationary + 1L
    for i = 0; i < self.particle_count; i = i + 1 {
      let position = swarm_at(state.positions, i)
      let personal_best = swarm_at(state.personal_best_positions, i)
      let social_best = swarm_at(state.social_best_positions, i)
      let velocity = swarm_at(state.velocities, i)
      self.move_particle(position, velocity, personal_best, social_best)
      let value = problem.value(position.copy())
      if value < state.personal_best_values.get_checked(i) {
        state.personal_best_values[i] = value
        swarm_assign(personal_best, position)
        if value < best_value {
          best_value = value
          best_particle = i
          next_stationary = 1L
        }
      }
    }
    continue iteration + 1L, next_stationary
  }
  problem.set_current_value(
    swarm_at(state.personal_best_positions, best_particle),
  )
  problem.set_function_value(best_value)
  termination
}

///|
pub impl @optimization.OptimizationMethod for ParticleSwarmOptimization with fn minimize(
  self,
  problem,
  end_criteria,
) {
  self.minimize(problem, end_criteria)
}

///|
pub struct TrivialInertia {
  priv base : ParticleSwarmStrategyBase
  priv mut particle_count : Int32?
  priv mut omega : Double
}

///|
pub fn TrivialInertia::new() -> TrivialInertia {
  { base: ParticleSwarmStrategyBase::new(), particle_count: None, omega: 0.0, }
}

///|
pub impl ParticleSwarmInertia for TrivialInertia with fn base(self) {
  self.base
}

///|
pub impl ParticleSwarmInertia for TrivialInertia with fn set_size(
  self,
  count,
  _dimension,
  omega,
  _end_criteria,
) {
  self.particle_count = Some(count)
  self.omega = omega
}

///|
pub impl ParticleSwarmInertia for TrivialInertia with fn set_values(self) {
  guard self.particle_count is Some(count) else {
    // D0317: v1.44 reads an uninitialized count before setSize.
    return @base.ql_fail(
      "TrivialInertia::set_values: particle count is uninitialized",
    )
  }
  for i in 0..<count {
    self.base.state().velocity(i).mul_scalar_assign(self.omega)
  }
}

///|
pub extend TrivialInertia with ParticleSwarmInertia::{set_size, set_values}

///|
pub struct SimpleRandomInertia {
  priv base : ParticleSwarmStrategyBase
  priv threshold : Double
  priv rng : @randomnumbers.MersenneTwisterUniformRng
  priv mut particle_count : Int32?
  priv mut omega : Double
}

///|
pub fn SimpleRandomInertia::new(
  threshold~ : Double = 0.5,
  seed? : UInt64,
) -> SimpleRandomInertia raise @base.QlError {
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(
    seed=firefly_seed(seed),
  )
  @base.ql_require(
    threshold >= 0.0 && threshold < 1.0,
    "Threshold must be a Real in [0, 1)",
  )
  {
    base: ParticleSwarmStrategyBase::new(),
    threshold,
    rng,
    particle_count: None,
    omega: 0.0,
  }
}

///|
pub impl ParticleSwarmInertia for SimpleRandomInertia with fn base(self) {
  self.base
}

///|
pub impl ParticleSwarmInertia for SimpleRandomInertia with fn set_size(
  self,
  count,
  _dimension,
  omega,
  _end_criteria,
) {
  self.particle_count = Some(count)
  self.omega = omega
}

///|
pub impl ParticleSwarmInertia for SimpleRandomInertia with fn set_values(self) {
  guard self.particle_count is Some(count) else {
    // D0317: v1.44 reads an uninitialized count before setSize.
    return @base.ql_fail(
      "SimpleRandomInertia::set_values: particle count is uninitialized",
    )
  }
  for i in 0..<count {
    let factor = self.omega *
      (self.threshold + (1.0 - self.threshold) * self.rng.nextReal())
    self.base.state().velocity(i).mul_scalar_assign(factor)
  }
}

///|
pub extend SimpleRandomInertia with ParticleSwarmInertia::{set_size, set_values}

///|
pub struct DecreasingInertia {
  priv base : ParticleSwarmStrategyBase
}

///|
pub fn DecreasingInertia::new(
  threshold~ : Double = 0.5,
) -> DecreasingInertia raise @base.QlError {
  @base.ql_require(
    threshold >= 0.0 && threshold < 1.0,
    "Threshold must be a Real in [0, 1)",
  )
  { base: ParticleSwarmStrategyBase::new(), }
}

///|
pub impl ParticleSwarmInertia for DecreasingInertia with fn base(self) {
  self.base
}

///|
pub impl ParticleSwarmInertia for DecreasingInertia with fn set_size(
  _self,
  _count,
  _dimension,
  _omega,
  _end_criteria,
) {
  // v1.44 setSize initializes private coefficients but leaves M_ indeterminate.
  // These coefficients have no defined observable use in setValues.
}

///|
pub impl ParticleSwarmInertia for DecreasingInertia with fn set_values(_self) {
  // D0317 / D0361: v1.44 setValues always reads the uninitialized M_.
  @base.ql_fail(
    "DecreasingInertia::set_values: particle count is uninitialized",
  )
}

///|
pub extend DecreasingInertia with ParticleSwarmInertia::{set_size, set_values}

///|
pub struct AdaptiveInertia {
  priv base : ParticleSwarmStrategyBase
  priv min_inertia : Double
  priv max_inertia : Double
  priv sh : UInt64
  priv sl : UInt64
  priv mut particle_count : Int32
  priv mut omega : Double
  priv mut best : Double?
  priv mut adaptive_counter : UInt64
}

///|
pub fn AdaptiveInertia::new(
  min_inertia : Double,
  max_inertia : Double,
  sh~ : Int32 = 5,
  sl~ : Int32 = 2,
) -> AdaptiveInertia {
  {
    base: ParticleSwarmStrategyBase::new(),
    min_inertia,
    max_inertia,
    sh: sh.to_int64().reinterpret_as_uint64(),
    sl: sl.to_int64().reinterpret_as_uint64(),
    particle_count: 0,
    omega: 0.0,
    best: None,
    adaptive_counter: 0UL,
  }
}

///|
pub impl ParticleSwarmInertia for AdaptiveInertia with fn base(self) {
  self.base
}

///|
pub impl ParticleSwarmInertia for AdaptiveInertia with fn set_size(
  self,
  count,
  _dimension,
  omega,
  _end_criteria,
) {
  self.particle_count = count
  self.omega = omega
  self.best = None
  self.adaptive_counter = 0UL
}

///|
fn AdaptiveInertia::clamp(self : AdaptiveInertia, candidate : Double) -> Double {
  // Preserve std::max/min argument order, including unordered comparisons.
  let upper = if candidate < self.max_inertia {
    candidate
  } else {
    self.max_inertia
  }
  if self.min_inertia < upper {
    upper
  } else {
    self.min_inertia
  }
}

///|
pub impl ParticleSwarmInertia for AdaptiveInertia with fn set_values(self) {
  let state = self.base.state()
  let mut current = state.personal_best_value(0)
  for i in 1..<self.particle_count {
    let value = state.personal_best_value(i)
    if current > value {
      current = value
    }
  }
  if self.best is Some(best) {
    if current < best {
      self.best = Some(current)
      // Preserve v1.44's unsigned underflow when the first update improves.
      self.adaptive_counter -= 1UL
    } else {
      self.adaptive_counter += 1UL
    }
    if self.adaptive_counter > self.sh {
      self.omega = self.clamp(self.omega * 0.5)
    } else if self.adaptive_counter < self.sl {
      self.omega = self.clamp(self.omega * 2.0)
    }
  } else {
    self.best = Some(current)
  }
  for i in 0..<self.particle_count {
    state.velocity(i).mul_scalar_assign(self.omega)
  }
}

///|
pub extend AdaptiveInertia with ParticleSwarmInertia::{set_size, set_values}

///|
pub struct LevyFlightInertia {
  priv base : ParticleSwarmStrategyBase
  priv rng : @randomnumbers.MersenneTwisterUniformRng
  priv flight : IsotropicRandomWalk[@randomnumbers.MersenneTwisterUniformRng]
  priv threshold : Int32
  priv mut dimension : Int32
  priv mut omega : Double
  priv mut counters : FixedArray[UInt64]
  priv mut personal_best_values : @linear_algebra.QlArray
}

///|
pub fn LevyFlightInertia::new(
  alpha : Double,
  threshold : Int32,
  seed? : UInt64,
) -> LevyFlightInertia raise @base.QlError {
  let seed = firefly_seed(seed)
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed~)
  let distribution = LevyFlightDistribution::new(alpha~)
  let flight = IsotropicRandomWalk::new(
    annealing_rng(Some(seed)),
    engine => distribution.sample(FireflyLevyUniform(engine)),
    1,
    seed~,
  )
  {
    base: ParticleSwarmStrategyBase::new(),
    rng,
    flight,
    threshold,
    dimension: 0,
    omega: 0.0,
    counters: [],
    personal_best_values: @linear_algebra.QlArray::from_iter(Iter::empty()),
  }
}

///|
pub impl ParticleSwarmInertia for LevyFlightInertia with fn base(self) {
  self.base
}

///|
pub impl ParticleSwarmInertia for LevyFlightInertia with fn set_size(
  self,
  count,
  dimension,
  omega,
  _end_criteria,
) {
  @base.ql_require(count >= 0, "Particle swarm size must be nonnegative")
  self.dimension = dimension
  self.omega = omega
  self.counters = FixedArray::make(count, 0UL)
}

///|
pub impl ParticleSwarmInertia for LevyFlightInertia with fn init(
  self,
  optimizer,
) {
  self.base.init(optimizer)
  let state = optimizer.state
  self.personal_best_values = state.personal_best_values.copy()
  self.flight.set_dimension_with_bounds(
    self.dimension,
    state.lower,
    state.upper,
  )
}

///|
pub impl ParticleSwarmInertia for LevyFlightInertia with fn set_values(self) {
  let threshold = self.threshold.to_int64().reinterpret_as_uint64()
  for i in 0..<self.counters.length() {
    let state = self.base.state()
    let value = state.personal_best_value(i)
    if value < self.personal_best_values.get_checked(i) {
      self.personal_best_values[i] = value
      self.counters[i] = 0UL
    } else {
      self.counters[i] += 1UL
    }
    let velocity = state.velocity(i)
    if self.counters[i] <= threshold {
      velocity.mul_scalar_assign(self.omega * (0.5 + 0.5 * self.rng.nextReal()))
    } else {
      self.flight.next_real(velocity)
    }
  }
}

///|
pub extend LevyFlightInertia with ParticleSwarmInertia::{set_size, set_values}

///|
pub struct GlobalTopology {
  priv base : ParticleSwarmStrategyBase
  priv mut particle_count : Int32
}

///|
pub fn GlobalTopology::new() -> GlobalTopology {
  { base: ParticleSwarmStrategyBase::new(), particle_count: 0, }
}

///|
pub impl ParticleSwarmTopology for GlobalTopology with fn base(self) {
  self.base
}

///|
pub impl ParticleSwarmTopology for GlobalTopology with fn set_size(self, count) {
  self.particle_count = count
}

///|
pub impl ParticleSwarmTopology for GlobalTopology with fn find_social_best(self) {
  let state = self.base.state()
  let mut best_value = state.personal_best_value(0)
  let mut best_particle = 0
  for i in 1..<self.particle_count {
    let value = state.personal_best_value(i)
    // v1.44 GlobalTopology selects the largest personal-best objective value.
    if best_value < value {
      best_value = value
      best_particle = i
    }
  }
  let point = state.personal_best_position(best_particle)
  for i in 0..<self.particle_count {
    // v1.44 leaves the selected particle's existing social best untouched.
    if i != best_particle {
      swarm_assign(state.social_best_position(i), point)
      state.set_social_best_value(i, best_value)
    }
  }
}

///|
pub extend GlobalTopology with ParticleSwarmTopology::{
  set_size,
  find_social_best,
}

///|
pub struct KNeighbors {
  priv base : ParticleSwarmStrategyBase
  priv neighbors : Int32
  priv mut particle_count : Int32?
}

///|
pub fn KNeighbors::new(
  neighbors~ : Int32 = 1,
) -> KNeighbors raise @base.QlError {
  @base.ql_require(neighbors > 0, "Neighbors need to be larger than 0")
  { base: ParticleSwarmStrategyBase::new(), neighbors, particle_count: None, }
}

///|
pub impl ParticleSwarmTopology for KNeighbors with fn base(self) {
  self.base
}

///|
pub impl ParticleSwarmTopology for KNeighbors with fn set_size(self, count) {
  self.particle_count = Some(count)
  @base.ql_ensure(
    self.neighbors < count,
    "Number of neighbors need to be smaller than total particles in swarm",
  )
}

///|
pub impl ParticleSwarmTopology for KNeighbors with fn find_social_best(self) {
  guard self.particle_count is Some(count) else {
    // D0317: v1.44 reads an uninitialized count before setSize.
    return @base.ql_fail(
      "KNeighbors::find_social_best: particle count is uninitialized",
    )
  }
  let neighbors = self.neighbors
  for i in 0..<count {
    let state = self.base.state()
    let mut best_value = state.personal_best_value(i)
    // v1.44 starts the coordinate index at zero and uses asymmetric bounds.
    let mut best_particle = 0
    let upper = i + neighbors.min(count - i)
    let lower = (i - neighbors - 1).max(0)
    for j in lower..<upper {
      let value = state.personal_best_value(j)
      if value < best_value {
        best_value = value
        best_particle = j
      }
    }
    let (wrap_start, wrap_end) = if neighbors >= count - i {
      (0, neighbors - (count - i))
    } else if i < neighbors {
      (count - (neighbors - i) - 1, count)
    } else {
      (0, 0)
    }
    for j in wrap_start..<wrap_end {
      let value = state.personal_best_value(j)
      if value < best_value {
        best_value = value
        best_particle = j
      }
    }
    swarm_assign(
      state.social_best_position(i),
      state.personal_best_position(best_particle),
    )
    state.set_social_best_value(i, best_value)
  }
}

///|
pub extend KNeighbors with ParticleSwarmTopology::{set_size, find_social_best}

///|
pub struct ClubsTopology {
  priv base : ParticleSwarmStrategyBase
  priv default_clubs : Int32
  priv total_clubs : Int32
  priv reset_iteration : UInt64
  priv rng : @randomnumbers.MersenneTwisterUniformRng
  priv best_by_club : FixedArray[Int32]
  priv worst_by_club : FixedArray[Int32]
  priv mut iteration : UInt64
  priv mut clubs_by_particle : Array[FixedArray[Bool]]
  priv mut particles_by_club : Array[FixedArray[Bool]]
}

///|
pub fn ClubsTopology::new(
  default_clubs : Int32,
  total_clubs : Int32,
  max_clubs : Int32,
  min_clubs : Int32,
  reset_iteration : Int32,
  seed? : UInt64,
) -> ClubsTopology raise @base.QlError {
  let rng = annealing_rng(seed)
  @base.ql_require(
    total_clubs >= default_clubs,
    "Total number of clubs must be larger or equal than default clubs",
  )
  @base.ql_require(
    default_clubs >= min_clubs,
    "Number of default clubs must be larger or equal than minimum clubs",
  )
  @base.ql_require(
    max_clubs >= default_clubs,
    "Number of maximum clubs must be larger or equal than default clubs",
  )
  @base.ql_require(
    total_clubs >= max_clubs,
    "Total number of clubs must be larger or equal than maximum clubs",
  )
  @base.ql_require(
    min_clubs >= 0,
    "Number of minimum clubs must be nonnegative",
  )
  {
    base: ParticleSwarmStrategyBase::new(),
    default_clubs,
    total_clubs,
    reset_iteration: reset_iteration.to_int64().reinterpret_as_uint64(),
    rng,
    best_by_club: FixedArray::make(total_clubs, 0),
    worst_by_club: FixedArray::make(total_clubs, 0),
    iteration: 0UL,
    clubs_by_particle: [],
    particles_by_club: [],
  }
}

///|
pub impl ParticleSwarmTopology for ClubsTopology with fn base(self) {
  self.base
}

///|
pub impl ParticleSwarmTopology for ClubsTopology with fn set_size(self, count) {
  @base.ql_require(count >= 0, "Particle swarm size must be nonnegative")
  let all_clubs = self.default_clubs == self.total_clubs
  self.clubs_by_particle = Array::makei(count, _ => {
    FixedArray::make(self.total_clubs, all_clubs)
  })
  self.particles_by_club = Array::makei(self.total_clubs, _ => {
    FixedArray::make(count, all_clubs)
  })
  if !all_clubs {
    for particle, clubs in self.clubs_by_particle {
      for _ in 0..<self.default_clubs {
        for ;; {
          let club = firefly_uniform_index(self.rng, 1, self.total_clubs)
          // D0361: v1.44 samples [1,totalClubs] and uses it as a zero-based index.
          @base.ql_require(
            club < self.total_clubs,
            "ClubsTopology::set_size: club index out of bounds",
          )
          if !clubs[club] {
            clubs[club] = true
            self.particles_by_club[club][particle] = true
            break
          }
        }
      }
    }
  }
}

///|
fn ClubsTopology::rank_clubs(
  self : ClubsTopology,
  state : ParticleSwarmState,
) -> Unit raise @base.QlError {
  for club, members in self.particles_by_club {
    let mut best_value = @base.QL_MAX_REAL
    let mut worst_value = @base.QL_MIN_REAL
    let mut best_particle = 0
    let mut worst_particle = 0
    for particle in 0..<members.length() {
      if members[particle] {
        let value = state.personal_best_value(particle)
        // v1.44 considers the worst only when the best was not updated.
        if best_value > value {
          best_value = value
          best_particle = particle
        } else if worst_value < value {
          worst_value = value
          worst_particle = particle
        }
      }
    }
    self.best_by_club[club] = best_particle
    self.worst_by_club[club] = worst_particle
  }
}

///|
fn ClubsTopology::change_membership(
  self : ClubsTopology,
  particle : Int32,
  available_clubs : Int32,
  joining : Bool,
) -> Unit raise @base.QlError {
  // v1.44 skips the draw when joining a full set. Leaving an empty set
  // would construct an invalid distribution parameter (D0361).
  if joining && available_clubs == 0 {
    return
  }
  @base.ql_require(
    available_clubs > 0,
    "ClubsTopology::find_social_best: cannot leave an empty club set",
  )
  let selected = firefly_uniform_index(self.rng, 1, available_clubs)
  let clubs = self.clubs_by_particle[particle]
  for club in 0..<self.total_clubs; candidate = 0 {
    let candidate = if clubs[club] != joining {
      candidate + 1
    } else {
      candidate
    }
    if candidate == selected {
      clubs[club] = joining
      self.particles_by_club[club][particle] = joining
      break
    }
    continue candidate
  }
}

///|
pub impl ParticleSwarmTopology for ClubsTopology with fn find_social_best(self) {
  self.iteration += 1UL
  let reset = self.iteration == self.reset_iteration
  if reset {
    self.iteration = 0UL
  }
  let state = self.base.state()
  self.rank_clubs(state)
  for particle, clubs in self.clubs_by_particle {
    let mut best = true
    let mut worst = true
    let mut current_clubs = 0
    for club in 0..<self.total_clubs {
      if clubs[club] {
        best = best && particle == self.best_by_club[club]
        worst = worst && particle == self.worst_by_club[club]
        current_clubs += 1
      }
    }
    // v1.44 checks min/max during construction and selects membership changes
    // here using only rank, reset status and current membership.
    if best {
      self.change_membership(particle, current_clubs, false)
    } else if worst {
      self.change_membership(particle, self.total_clubs - current_clubs, true)
    } else if reset && current_clubs != self.default_clubs {
      if current_clubs < self.default_clubs {
        self.change_membership(particle, self.total_clubs - current_clubs, true)
      } else {
        self.change_membership(particle, current_clubs, false)
      }
    }
    let mut best_value = @base.QL_MAX_REAL
    let mut best_index = 0
    for club in 0..<self.total_clubs {
      if clubs[club] {
        let value = state.personal_best_value(self.best_by_club[club])
        if best_value > value {
          best_value = value
          // v1.44 uses the club index to look up the particle position below.
          best_index = club
        }
      }
    }
    swarm_assign(
      state.social_best_position(particle),
      state.personal_best_position(best_index),
    )
    state.set_social_best_value(particle, best_value)
  }
}

///|
pub extend ClubsTopology with ParticleSwarmTopology::{
  set_size,
  find_social_best,
}
