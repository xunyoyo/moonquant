// Ported from QuantLib v1.44 ql/experimental/math/fireflyalgorithm.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/fireflyalgorithm.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Andres Hernandez

///|
priv struct FireflyPopulation {
  firefly_count : Int32
  positions : Array[@linear_algebra.QlArray]
  intensity_steps : Array[@linear_algebra.QlArray]
  random_steps : Array[@linear_algebra.QlArray]
  values : Array[(Double, Int32)]
  mut dimension : Int32
  mut lower : @linear_algebra.QlArray
  mut upper : @linear_algebra.QlArray
}

///|
// D0317: protected vector access in the original assumes valid indices.
fn[T] firefly_population_at(
  items : Array[T],
  index : Int32,
) -> T raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < items.length(),
    "Firefly population index out of bounds",
  )
  items[index]
}

///|
/// Firefly global optimizer with an optional differential evolution subpopulation.
pub struct FireflyAlgorithm {
  priv population_size : Int32
  priv population : FireflyPopulation
  priv mut initialized : Bool
  priv intensity : &Intensity
  priv random_walk : &RandomWalk
  priv mutation : Double
  priv crossover : Double
  priv generator : @randomnumbers.MersenneTwisterUniformRng
  priv rng : @randomnumbers.MersenneTwisterUniformRng
}

///|
pub fn FireflyAlgorithm::new(
  population_size : Int32,
  intensity : &Intensity,
  random_walk : &RandomWalk,
  mde~ : Int32 = 0,
  mutation_factor~ : Double = 1.0,
  crossover_factor~ : Double = 0.5,
  seed? : UInt64,
) -> FireflyAlgorithm raise @base.QlError {
  @base.ql_require(mde >= 0, "Negative Differential Evolution subpopulation")
  @base.ql_require(
    population_size >= mde,
    "Differential Evolution subpopulation cannot be larger than total population",
  )
  let seed = firefly_seed(seed)
  {
    population_size,
    population: {
      firefly_count: population_size - mde,
      positions: [],
      intensity_steps: [],
      random_steps: [],
      values: [],
      dimension: 0,
      lower: @linear_algebra.QlArray::new(0),
      upper: @linear_algebra.QlArray::new(0),
    },
    initialized: false,
    intensity,
    random_walk,
    mutation: mutation_factor,
    crossover: crossover_factor,
    generator: annealing_rng(Some(seed)),
    rng: @randomnumbers.MersenneTwisterUniformRng::new(seed~),
  }
}

///|
/// Samples the constraint bounds using Sobol points and initializes both strategies.
pub fn FireflyAlgorithm::start_state(
  self : FireflyAlgorithm,
  problem : @optimization.Problem,
  _end_criteria : @optimization.EndCriteria,
) -> Unit raise {
  self.initialized = false
  let state = self.population
  let dimension = problem.current_value().length()
  state.dimension = dimension
  let constraint = problem.constraint()
  state.upper = constraint.upper_bound(problem.current_value())
  state.lower = constraint.lower_bound(problem.current_value())
  let widths = state.upper.sub_checked(state.lower)
  let sobol = @randomnumbers.SobolRsg::new(dimension)
  // QuantLib v1.44 startState appends to the existing vectors on each call.
  for i in 0..<self.population_size {
    let sample = sobol.nextSequence().value
    let point = @linear_algebra.QlArray::new(dimension)
    state.positions.push(point)
    state.intensity_steps.push(@linear_algebra.QlArray::new(dimension))
    state.random_steps.push(@linear_algebra.QlArray::new(dimension))
    for j in 0..<dimension {
      point[j] = state.lower.get_checked(j) + widths.get_checked(j) * sample[j]
    }
    state.values.push((problem.value(point), i))
  }
  self.intensity.base().bind(state)
  self.random_walk.init(self)
  self.initialized = true
}

///|
/// Reads a particle position by index. The population is protected in QuantLib.
pub fn FireflyAlgorithm::position(
  self : FireflyAlgorithm,
  index : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  firefly_population_at(self.population.positions, index).copy()
}

///|
/// Replaces a particle position. Update the corresponding cost before searching.
pub fn FireflyAlgorithm::set_position(
  self : FireflyAlgorithm,
  index : Int32,
  position : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  let positions = self.population.positions
  ignore(firefly_population_at(positions, index))
  positions[index] = position.copy()
}

///|
/// Reads a cost and particle index from the protected values vector.
pub fn FireflyAlgorithm::ranked_value(
  self : FireflyAlgorithm,
  rank : Int32,
) -> (Double, Int32) raise @base.QlError {
  firefly_population_at(self.population.values, rank)
}

///|
/// Updates the cost for a values-vector entry, keeping its particle index.
pub fn FireflyAlgorithm::set_ranked_cost(
  self : FireflyAlgorithm,
  rank : Int32,
  cost : Double,
) -> Unit raise @base.QlError {
  let (_, particle) = self.ranked_value(rank)
  self.population.values[rank] = (cost, particle)
}

///|
fn FireflyPopulation::bound_coordinate(
  self : FireflyPopulation,
  coordinate : Int32,
  value : Double,
) -> Double raise @base.QlError {
  let lower = self.lower.get_checked(coordinate)
  if value < lower {
    lower
  } else {
    let upper = self.upper.get_checked(coordinate)
    if value > upper {
      upper
    } else {
      value
    }
  }
}

///|
// libc++ uniform_int_distribution uses low bits with rejection on MT19937.
fn firefly_uniform_index(
  rng : @randomnumbers.MersenneTwisterUniformRng,
  lower : Int32,
  upper : Int32,
) -> Int32 {
  let maximum_offset = (upper - lower).reinterpret_as_uint()
  if maximum_offset == 0U {
    return lower
  }
  let mut mask = maximum_offset
  mask = mask | (mask >> 1)
  mask = mask | (mask >> 2)
  mask = mask | (mask >> 4)
  mask = mask | (mask >> 8)
  mask = mask | (mask >> 16)
  for ;; {
    let offset = rng.nextInt32() & mask
    if offset <= maximum_offset {
      return lower + offset.reinterpret_as_int()
    }
  }
}

///|
priv struct FireflyBest {
  mut value : Double
  mut point : @linear_algebra.QlArray
}

///|
fn FireflyBest::consider(
  self : FireflyBest,
  value : Double,
  point : @linear_algebra.QlArray,
) -> Unit {
  if value < self.value {
    self.value = value
    self.point = point.copy()
  }
}

///|
fn FireflyAlgorithm::differential_evolution_step(
  self : FireflyAlgorithm,
  problem : @optimization.Problem,
  proposal : @linear_algebra.QlArray,
  best : FireflyBest,
) -> Unit raise {
  let state = self.population
  let first = state.firefly_count
  let last = self.population_size - 1
  let best_slot = state.values[0].1
  let pure_de = first == 0
  let excluded = if pure_de || best_slot >= first { 1 } else { 0 }
  // The original rejection loops need two distinct indices besides the base.
  @base.ql_require(
    self.population_size - first - excluded >= 2,
    "Firefly Algorithm differential evolution has too few distinct candidates",
  )
  for rank in first..<self.population_size {
    let mut base_index = best_slot
    if pure_de {
      base_index = firefly_uniform_index(self.generator, first, last)
      // In v1.44 xBest remains bound to the original best slot. Assignment
      // copies the random base into that slot, including for later donor draws.
      state.positions[best_slot] = state.positions[base_index].copy()
    }
    let first_donor = for ;; {
      let donor = firefly_uniform_index(self.generator, first, last)
      if donor != base_index {
        break donor
      }
    }
    let second_donor = for ;; {
      let donor = firefly_uniform_index(self.generator, first, last)
      if donor != base_index && donor != first_donor {
        break donor
      }
    }
    let index = state.values[rank].1
    let current = state.positions[index]
    let base = state.positions[best_slot]
    let left = state.positions[first_donor]
    let right = state.positions[second_donor]
    let forced_coordinate = firefly_uniform_index(
      self.generator,
      0,
      state.dimension - 1,
    )
    // D0317: retained positions can have fewer coordinates after startState.
    for j in 0..<state.dimension {
      let value = if j == forced_coordinate ||
        self.rng.nextReal() <= self.crossover {
        base.get_checked(j) +
        self.mutation * (left.get_checked(j) - right.get_checked(j))
      } else {
        current.get_checked(j)
      }
      proposal[j] = state.bound_coordinate(j, value)
    }
    let value = problem.value(proposal)
    // QuantLib v1.44 accesses the sorted values vector by particle index here.
    let (previous, particle) = state.values[index]
    if value < previous {
      let accepted = proposal.copy()
      state.positions[index] = accepted
      state.values[index] = (value, particle)
      best.consider(value, accepted)
    }
  }
}

///|
fn FireflyAlgorithm::firefly_step(
  self : FireflyAlgorithm,
  problem : @optimization.Problem,
  proposal : @linear_algebra.QlArray,
  best : FireflyBest,
) -> Unit raise {
  find_brightest(self.intensity)
  walk(self.random_walk)
  let state = self.population
  for rank in 0..<state.firefly_count {
    let index = state.values[rank].1
    let current = state.positions[index]
    let attraction = state.intensity_steps[index]
    let random_step = state.random_steps[index]
    // D0317: positions and strategy buffers must cover the active dimension.
    for j in 0..<state.dimension {
      let value = current.get_checked(j) +
        attraction.get_checked(j) +
        random_step.get_checked(j)
      proposal[j] = state.bound_coordinate(j, value)
    }
    let value = problem.value(proposal)
    if !value.is_nan() {
      let accepted = proposal.copy()
      state.positions[index] = accepted
      // As in the DE step, v1.44 updates the value at the particle index.
      state.values[index] = (value, state.values[index].1)
      best.consider(value, accepted)
    }
  }
}

///|
pub fn FireflyAlgorithm::minimize(
  self : FireflyAlgorithm,
  problem : @optimization.Problem,
  end_criteria : @optimization.EndCriteria,
) -> @optimization.Type raise {
  @base.ql_require(
    !problem.constraint().empty(),
    "Firefly Algorithm is a constrained optimizer",
  )
  problem.reset()
  self.start_state(problem, end_criteria)
  self.minimize_from_state(problem, end_criteria)
}

///|
/// Searches the population prepared by start_state, including any edits to its
/// positions and costs. Uses the same problem and preserves its evaluation count.
pub fn FireflyAlgorithm::minimize_from_state(
  self : FireflyAlgorithm,
  problem : @optimization.Problem,
  end_criteria : @optimization.EndCriteria,
) -> @optimization.Type raise {
  @base.ql_require(self.initialized, "Firefly Algorithm is uninitialized")
  let state = self.population
  // D0317: the original reads the first element of an empty population.
  @base.ql_require(
    self.population_size > 0,
    "Firefly Algorithm has an empty population",
  )
  let proposal = @linear_algebra.QlArray::new(state.dimension)
  let mut best_position = 0
  let mut best_value = state.values[0].0
  for i in 1..<self.population_size {
    if state.values[i].0 < best_value {
      best_position = i
      best_value = state.values[i].0
    }
  }
  let best = {
    value: best_value,
    point: state.positions[best_position].copy(),
  }
  let max_iterations = end_criteria.max_iterations().to_int64()
  let max_stationary = end_criteria.max_stationary_state_iterations().to_int64()
  let mut iteration = 0L
  let mut stationary = 0L
  let result : @optimization.Type = for ;; {
    iteration += 1L
    stationary += 1L
    if iteration > max_iterations {
      break MaxIterations
    }
    if stationary > max_stationary {
      break StationaryPoint
    }
    state.values.sort_by((a, b) => {
      if a.0 < b.0 {
        -1
      } else if b.0 < a.0 {
        1
      } else {
        a.1.compare(b.1)
      }
    })
    let previous_best = best.value
    if state.firefly_count < self.population_size {
      self.differential_evolution_step(problem, proposal, best)
    }
    if state.firefly_count > 0 {
      self.firefly_step(problem, proposal, best)
    }
    if best.value < previous_best {
      stationary = 0L
    }
  }
  problem.set_current_value(best.point)
  problem.set_function_value(best.value)
  result
}

///|
pub impl @optimization.OptimizationMethod for FireflyAlgorithm with fn minimize(
  self,
  problem,
  end_criteria,
) {
  self.minimize(problem, end_criteria)
}

///|
/// Protected population state for QuantLib's Intensity subclasses.
pub struct IntensityBase {
  priv mut population : FireflyPopulation?
  priv mut firefly_count : Int32
  priv mut dimension : Int32
}

///|
pub fn IntensityBase::new() -> IntensityBase {
  { population: None, firefly_count: 0, dimension: 0, }
}

///|
fn IntensityBase::bind(
  self : IntensityBase,
  population : FireflyPopulation,
) -> Unit {
  self.population = Some(population)
  self.firefly_count = population.firefly_count
  self.dimension = population.dimension
}

///|
fn IntensityBase::state(
  self : IntensityBase,
) -> FireflyPopulation raise @base.QlError {
  guard self.population is Some(state) else {
    // D0317: the original needs startState to bind the population pointers.
    return @base.ql_fail("Firefly intensity is uninitialized")
  }
  state
}

///|
pub fn IntensityBase::dimension(self : IntensityBase) -> Int32 {
  self.dimension
}

///|
/// Sets the protected coordinate count used for distance and step clearing.
pub fn IntensityBase::set_dimension(
  self : IntensityBase,
  dimension : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(
    dimension >= 0,
    "Firefly intensity dimension must be nonnegative",
  )
  self.dimension = dimension
}

///|
pub fn IntensityBase::firefly_count(self : IntensityBase) -> Int32 {
  self.firefly_count
}

///|
/// Sets the protected particle count used by the intensity traversal.
pub fn IntensityBase::set_firefly_count(
  self : IntensityBase,
  count : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(count >= 0, "Firefly intensity count must be nonnegative")
  self.firefly_count = count
}

///|
pub fn IntensityBase::position(
  self : IntensityBase,
  index : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  firefly_population_at(self.state().positions, index).copy()
}

///|
pub fn IntensityBase::ranked_value(
  self : IntensityBase,
  rank : Int32,
) -> (Double, Int32) raise @base.QlError {
  firefly_population_at(self.state().values, rank)
}

///|
/// Returns the mutable step buffer for this particle.
pub fn IntensityBase::intensity_step(
  self : IntensityBase,
  index : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  firefly_population_at(self.state().intensity_steps, index)
}

///|
/// Protected in QuantLib. Computes the squared distance over the strategy's dimension.
pub fn IntensityBase::distance(
  self : IntensityBase,
  x : @linear_algebra.QlArray,
  y : @linear_algebra.QlArray,
) -> Double raise @base.QlError {
  @base.ql_require(
    x.length() >= self.dimension && y.length() >= self.dimension,
    "Firefly intensity position is shorter than the problem dimension",
  )
  let mut distance = 0.0
  for j in 0..<self.dimension {
    let difference = x[j] - y[j]
    distance += difference * difference
  }
  distance
}

///|
pub(open) trait Intensity {
  fn base(Self) -> IntensityBase
  /// Protected in QuantLib. Evaluates attraction at the squared distance.
  fn intensity_impl(Self, Double, Double, Double) -> Double raise
}

///|
/// Computes attraction for the ranked population using the strategy's intensity hook.
pub fn find_brightest(strategy : &Intensity) -> Unit raise {
  let base = strategy.base()
  let state = base.state()
  // D0317: the original unconditionally accesses the first ranked entry.
  @base.ql_require(
    !state.values.is_empty(),
    "Firefly intensity has no population",
  )
  let brightest = firefly_population_at(
    state.intensity_steps,
    state.values[0].1,
  )
  @base.ql_require(
    brightest.length() >= base.dimension,
    "Firefly intensity step is shorter than the problem dimension",
  )
  for j in 0..<base.dimension {
    brightest[j] = 0.0
  }
  for i = 1; i < base.firefly_count; i = i + 1 {
    let state = base.state()
    let (value_x, index) = firefly_population_at(state.values, i)
    let x = firefly_population_at(state.positions, index)
    let step = firefly_population_at(state.intensity_steps, index)
    @base.ql_require(
      step.length() >= base.dimension,
      "Firefly intensity step is shorter than the problem dimension",
    )
    for j in 0..<base.dimension {
      step[j] = 0.0
    }
    // QuantLib v1.44 excludes the immediately preceding rank (k < i - 1).
    for k in 0..<(i - 1) {
      // An intensity hook may initialize another optimizer sharing this strategy.
      let state = base.state()
      let (value_y, other) = firefly_population_at(state.values, k)
      let y = firefly_population_at(state.positions, other)
      let intensity = strategy.intensity_impl(
        value_x,
        value_y,
        base.distance(x, y),
      )
      step.add_assign(y.sub_checked(x).scalar_mul(intensity))
    }
  }
}

///|
pub struct ExponentialIntensity {
  priv base : IntensityBase
  beta0 : Double
  beta_min : Double
  gamma : Double
}

///|
pub fn ExponentialIntensity::new(
  beta0 : Double,
  beta_min : Double,
  gamma : Double,
) -> ExponentialIntensity {
  { base: IntensityBase::new(), beta0, beta_min, gamma, }
}

///|
pub impl Intensity for ExponentialIntensity with fn base(self) {
  self.base
}

///|
pub impl Intensity for ExponentialIntensity with fn intensity_impl(
  self,
  _,
  _,
  d,
) {
  (self.beta0 - self.beta_min) * @core_math.exp(-self.gamma * d) + self.beta_min
}

///|
pub fn ExponentialIntensity::find_brightest(
  self : ExponentialIntensity,
) -> Unit raise {
  find_brightest(self)
}

///|
pub struct InverseLawSquareIntensity {
  priv base : IntensityBase
  beta0 : Double
  beta_min : Double
}

///|
pub fn InverseLawSquareIntensity::new(
  beta0 : Double,
  beta_min : Double,
) -> InverseLawSquareIntensity {
  { base: IntensityBase::new(), beta0, beta_min, }
}

///|
pub impl Intensity for InverseLawSquareIntensity with fn base(self) {
  self.base
}

///|
pub impl Intensity for InverseLawSquareIntensity with fn intensity_impl(
  self,
  _,
  _,
  d,
) {
  (self.beta0 - self.beta_min) / (d + @base.QL_EPSILON) + self.beta_min
}

///|
pub fn InverseLawSquareIntensity::find_brightest(
  self : InverseLawSquareIntensity,
) -> Unit raise {
  find_brightest(self)
}

///|
/// Protected population state for QuantLib's RandomWalk subclasses.
pub struct RandomWalkBase {
  priv mut population : FireflyPopulation?
  priv mut firefly_count : Int32
  priv mut dimension : Int32
}

///|
pub fn RandomWalkBase::new() -> RandomWalkBase {
  { population: None, firefly_count: 0, dimension: 0, }
}

///|
fn RandomWalkBase::state(
  self : RandomWalkBase,
) -> FireflyPopulation raise @base.QlError {
  guard self.population is Some(state) else {
    // D0317: the original needs startState to bind the population pointers.
    return @base.ql_fail("Firefly random walk is uninitialized")
  }
  state
}

///|
/// Protected in QuantLib. Binds the walk to the optimizer's population.
pub fn RandomWalkBase::init(
  self : RandomWalkBase,
  algorithm : FireflyAlgorithm,
) -> Unit {
  self.population = Some(algorithm.population)
  self.firefly_count = algorithm.population.firefly_count
  self.dimension = algorithm.population.dimension
}

///|
pub fn RandomWalkBase::dimension(self : RandomWalkBase) -> Int32 {
  self.dimension
}

///|
/// Sets the protected coordinate count available to walk implementations.
pub fn RandomWalkBase::set_dimension(
  self : RandomWalkBase,
  dimension : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(
    dimension >= 0,
    "Firefly random walk dimension must be nonnegative",
  )
  self.dimension = dimension
}

///|
pub fn RandomWalkBase::firefly_count(self : RandomWalkBase) -> Int32 {
  self.firefly_count
}

///|
/// Sets the protected particle count used by the walk traversal.
pub fn RandomWalkBase::set_firefly_count(
  self : RandomWalkBase,
  count : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(count >= 0, "Firefly random walk count must be nonnegative")
  self.firefly_count = count
}

///|
pub fn RandomWalkBase::position(
  self : RandomWalkBase,
  index : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  firefly_population_at(self.state().positions, index).copy()
}

///|
pub fn RandomWalkBase::ranked_value(
  self : RandomWalkBase,
  rank : Int32,
) -> (Double, Int32) raise @base.QlError {
  firefly_population_at(self.state().values, rank)
}

///|
/// Returns the mutable step buffer for this particle.
pub fn RandomWalkBase::random_step(
  self : RandomWalkBase,
  index : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  firefly_population_at(self.state().random_steps, index)
}

///|
pub fn RandomWalkBase::lower_bound(
  self : RandomWalkBase,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.state().lower
}

///|
pub fn RandomWalkBase::upper_bound(
  self : RandomWalkBase,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.state().upper
}

///|
pub(open) trait RandomWalk {
  fn base(Self) -> RandomWalkBase
  /// Protected in QuantLib. Writes the step for a single particle.
  fn walk_impl(Self, @linear_algebra.QlArray) -> Unit raise
  /// Protected in QuantLib. Overrides can bind population-dependent parameters.
  fn init(Self, FireflyAlgorithm) -> Unit raise = _
}

///|
impl RandomWalk with fn init(self, algorithm) {
  self.base().init(algorithm)
}

///|
/// Walks the ranked population using the strategy's per-particle hook.
pub fn walk(strategy : &RandomWalk) -> Unit raise {
  let base = strategy.base()
  for rank = 0; rank < base.firefly_count; rank = rank + 1 {
    let state = base.state()
    let (_, index) = firefly_population_at(state.values, rank)
    strategy.walk_impl(firefly_population_at(state.random_steps, index))
  }
}

///|
pub struct DistributionRandomWalk {
  priv base : RandomWalkBase
  priv walk_random : IsotropicRandomWalk[
    @randomnumbers.MersenneTwisterUniformRng,
  ]
  priv mut delta : Double
}

///|
fn firefly_seed(seed : UInt64?) -> UInt64 {
  match seed {
    Some(seed) => seed
    None => @randomnumbers.SeedGenerator::instance().get()
  }
}

///|
/// The distribution draws a radius using the supplied MT19937 engine.
/// A closure can capture any additional distribution state.
pub fn DistributionRandomWalk::new(
  distribution : (@randomnumbers.MersenneTwisterUniformRng) -> Double raise,
  delta~ : Double = 0.9,
  seed? : UInt64,
) -> DistributionRandomWalk raise @base.QlError {
  let seed = firefly_seed(seed)
  DistributionRandomWalk::with_engine(
    annealing_rng(Some(seed)),
    distribution,
    delta,
    seed,
  )
}

///|
fn DistributionRandomWalk::with_engine(
  engine : @randomnumbers.MersenneTwisterUniformRng,
  distribution : (@randomnumbers.MersenneTwisterUniformRng) -> Double raise,
  delta : Double,
  seed : UInt64,
) -> DistributionRandomWalk raise @base.QlError {
  {
    base: RandomWalkBase::new(),
    walk_random: IsotropicRandomWalk::new(engine, distribution, 1, seed~),
    delta,
  }
}

///|
pub fn DistributionRandomWalk::delta(self : DistributionRandomWalk) -> Double {
  self.delta
}

///|
pub fn DistributionRandomWalk::set_delta(
  self : DistributionRandomWalk,
  delta : Double,
) -> Unit {
  self.delta = delta
}

///|
pub fn DistributionRandomWalk::walk_random(
  self : DistributionRandomWalk,
) -> IsotropicRandomWalk[@randomnumbers.MersenneTwisterUniformRng] {
  self.walk_random
}

///|
pub impl RandomWalk for DistributionRandomWalk with fn base(self) {
  self.base
}

///|
pub impl RandomWalk for DistributionRandomWalk with fn init(self, algorithm) {
  self.base.init(algorithm)
  let state = self.base.state()
  self.walk_random.set_dimension_with_bounds(
    self.base.dimension,
    state.lower,
    state.upper,
  )
}

///|
pub impl RandomWalk for DistributionRandomWalk with fn walk_impl(self, step) {
  // D0317: QuantLib takes the address of the first coordinate before drawing.
  @base.ql_require(
    !step.is_empty(),
    "Firefly distribution walk has an empty step",
  )
  self.walk_random.next_real(step)
  step.mul_scalar_assign(self.delta)
}

///|
pub fn DistributionRandomWalk::walk(
  self : DistributionRandomWalk,
) -> Unit raise {
  walk(self)
}

///|
pub struct GaussianWalk {
  distribution_walk : DistributionRandomWalk
}

///|
pub fn GaussianWalk::new(
  sigma : Double,
  delta~ : Double = 0.9,
  seed? : UInt64,
) -> GaussianWalk raise @base.QlError {
  // D0317: std::normal_distribution requires a positive standard deviation.
  @base.ql_require(sigma > 0.0, "Gaussian walk sigma must be positive")
  let seed = firefly_seed(seed)
  let rng = annealing_rng(Some(seed))
  let normal : AnnealingNormal = { rng, cached: None, }
  {
    distribution_walk: DistributionRandomWalk::with_engine(
      rng,
      _ => normal.next() * sigma + 0.0,
      delta,
      seed,
    ),
  }
}

///|
pub impl RandomWalk for GaussianWalk with fn base(self) {
  RandomWalk::base(self.distribution_walk)
}

///|
pub impl RandomWalk for GaussianWalk with fn init(self, algorithm) {
  RandomWalk::init(self.distribution_walk, algorithm)
}

///|
pub impl RandomWalk for GaussianWalk with fn walk_impl(self, step) {
  RandomWalk::walk_impl(self.distribution_walk, step)
}

///|
pub fn GaussianWalk::walk(self : GaussianWalk) -> Unit raise {
  walk(self)
}

///|
priv struct FireflyLevyUniform(@randomnumbers.MersenneTwisterUniformRng)

///|
impl @randomnumbers.UniformRng for FireflyLevyUniform with fn next(self) {
  @randomnumbers.Sample::new(annealing_uniform(self.0), 1.0)
}

///|
pub struct LevyFlightWalk {
  distribution_walk : DistributionRandomWalk
}

///|
pub fn LevyFlightWalk::new(
  alpha : Double,
  xm~ : Double = 0.5,
  delta~ : Double = 0.9,
  seed? : UInt64,
) -> LevyFlightWalk raise @base.QlError {
  let distribution = LevyFlightDistribution::new(xm~, alpha~)
  {
    distribution_walk: DistributionRandomWalk::new(
      rng => distribution.sample(FireflyLevyUniform(rng)),
      delta~,
      seed?,
    ),
  }
}

///|
pub impl RandomWalk for LevyFlightWalk with fn base(self) {
  RandomWalk::base(self.distribution_walk)
}

///|
pub impl RandomWalk for LevyFlightWalk with fn init(self, algorithm) {
  RandomWalk::init(self.distribution_walk, algorithm)
}

///|
pub impl RandomWalk for LevyFlightWalk with fn walk_impl(self, step) {
  RandomWalk::walk_impl(self.distribution_walk, step)
}

///|
pub fn LevyFlightWalk::walk(self : LevyFlightWalk) -> Unit raise {
  walk(self)
}

///|
pub struct DecreasingGaussianWalk {
  gaussian_walk : GaussianWalk
  priv starting_delta : Double
  priv mut iteration : Int32
}

///|
pub fn DecreasingGaussianWalk::new(
  sigma : Double,
  delta~ : Double = 0.9,
  seed? : UInt64,
) -> DecreasingGaussianWalk raise @base.QlError {
  {
    gaussian_walk: GaussianWalk::new(sigma, delta~, seed?),
    starting_delta: delta,
    iteration: 0,
  }
}

///|
pub impl RandomWalk for DecreasingGaussianWalk with fn base(self) {
  RandomWalk::base(self.gaussian_walk)
}

///|
pub impl RandomWalk for DecreasingGaussianWalk with fn init(self, algorithm) {
  RandomWalk::init(self.gaussian_walk, algorithm)
  self.iteration = 0
  self.gaussian_walk.distribution_walk.set_delta(self.starting_delta)
}

///|
pub impl RandomWalk for DecreasingGaussianWalk with fn walk_impl(self, step) {
  let firefly_count = RandomWalk::base(self).firefly_count()
  // The original pre-increments the counter and resets it to zero after Mfa + 1.
  if self.iteration >= firefly_count {
    self.iteration = 0
    let walk = self.gaussian_walk.distribution_walk
    walk.set_delta(walk.delta() * walk.delta())
  } else {
    self.iteration += 1
  }
  RandomWalk::walk_impl(self.gaussian_walk, step)
}

///|
pub fn DecreasingGaussianWalk::walk(
  self : DecreasingGaussianWalk,
) -> Unit raise {
  walk(self)
}
