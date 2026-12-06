// Ported from QuantLib v1.44 ql/math/optimization/differentialevolution.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/differentialevolution.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Ralph Schreyer
// Copyright (C) 2012 Mateusz Kapturski

///|
#derive(Eq)
pub(all) enum Strategy {
  Rand1Standard
  BestMemberWithJitter
  CurrentToBest2Diffs
  Rand1DiffWithPerVectorDither
  Rand1DiffWithDither
  EitherOrWithOptimalRecombination
  Rand1SelfadaptiveWithRotation
}

///|
#derive(Eq)
pub(all) enum CrossoverType {
  Normal
  Binomial
  Exponential
}

///|
pub struct Candidate {
  pub mut values : @linear_algebra.QlArray
  pub mut cost : Double
}

///|
pub fn Candidate::new(size~ : Int32 = 0) -> Candidate raise {
  { values: @linear_algebra.QlArray::new(size), cost: 0.0, }
}

///|
pub struct Configuration {
  pub mut strategy : Strategy
  pub mut crossover_type : CrossoverType
  pub mut population_members : Int32
  pub mut stepsize_weight : Double
  pub mut crossover_probability : Double
  pub mut seed : UInt64
  pub mut apply_bounds : Bool
  pub mut crossover_is_adaptive : Bool
  pub mut initial_population : Array[@linear_algebra.QlArray]
  pub mut upper_bound : @linear_algebra.QlArray
  pub mut lower_bound : @linear_algebra.QlArray
}

///|
pub fn Configuration::new() -> Configuration raise {
  {
    strategy: Strategy::BestMemberWithJitter,
    crossover_type: CrossoverType::Normal,
    population_members: 100,
    stepsize_weight: 0.2,
    crossover_probability: 0.9,
    seed: 0,
    apply_bounds: true,
    crossover_is_adaptive: false,
    initial_population: [],
    upper_bound: @linear_algebra.QlArray::new(0),
    lower_bound: @linear_algebra.QlArray::new(0),
  }
}

///|
pub fn Configuration::with_bounds(
  self : Configuration,
  enabled~ : Bool = true,
) -> Configuration {
  self.apply_bounds = enabled
  self
}

///|
pub fn Configuration::with_crossover_probability(
  self : Configuration,
  probability : Double,
) -> Configuration raise @base.QlError {
  @base.ql_require(
    probability >= 0.0 && probability <= 1.0,
    "Crossover probability must be in [0,1] range",
  )
  self.crossover_probability = probability
  self
}

///|
pub fn Configuration::with_population_members(
  self : Configuration,
  count : Int32,
) -> Configuration raise @base.QlError {
  @base.ql_require(count > 0, "Positive number of population members required")
  self.population_members = count
  self.initial_population = []
  self
}

///|
pub fn Configuration::with_initial_population(
  self : Configuration,
  population : ArrayView[@linear_algebra.QlArray],
) -> Configuration {
  self.initial_population = population.map(fn(x) { x.copy() })
  self.population_members = population.length()
  self
}

///|
pub fn Configuration::with_upper_bound(
  self : Configuration,
  bound : @linear_algebra.QlArray,
) -> Configuration {
  self.upper_bound = bound.copy()
  self
}

///|
pub fn Configuration::with_lower_bound(
  self : Configuration,
  bound : @linear_algebra.QlArray,
) -> Configuration {
  self.lower_bound = bound.copy()
  self
}

///|
pub fn Configuration::with_seed(
  self : Configuration,
  seed : UInt64,
) -> Configuration {
  self.seed = seed
  self
}

///|
pub fn Configuration::with_adaptive_crossover(
  self : Configuration,
  enabled~ : Bool = true,
) -> Configuration {
  self.crossover_is_adaptive = enabled
  self
}

///|
pub fn Configuration::with_stepsize_weight(
  self : Configuration,
  weight : Double,
) -> Configuration raise @base.QlError {
  @base.ql_require(
    weight >= 0.0 && weight <= 2.0,
    "Step size weight must be in [0,2]",
  )
  self.stepsize_weight = weight
  self
}

///|
pub fn Configuration::with_crossover_type(
  self : Configuration,
  crossover_type : CrossoverType,
) -> Configuration {
  self.crossover_type = crossover_type
  self
}

///|
pub fn Configuration::with_strategy(
  self : Configuration,
  strategy : Strategy,
) -> Configuration {
  self.strategy = strategy
  self
}

///|
pub struct DifferentialEvolution {
  configuration_ : Configuration
  rng : @randomnumbers.MersenneTwisterUniformRng
}

///|
pub fn DifferentialEvolution::new(
  configuration~ : Configuration = Configuration::new(),
) -> DifferentialEvolution raise {
  let owned_configuration = {
    strategy: configuration.strategy,
    crossover_type: configuration.crossover_type,
    population_members: configuration.population_members,
    stepsize_weight: configuration.stepsize_weight,
    crossover_probability: configuration.crossover_probability,
    seed: configuration.seed,
    apply_bounds: configuration.apply_bounds,
    crossover_is_adaptive: configuration.crossover_is_adaptive,
    initial_population: configuration.initial_population.map(fn(x) { x.copy() }),
    upper_bound: configuration.upper_bound.copy(),
    lower_bound: configuration.lower_bound.copy(),
  }
  {
    configuration_: owned_configuration,
    rng: @randomnumbers.MersenneTwisterUniformRng::new(
      seed=owned_configuration.seed,
    ),
  }
}

///|
pub fn DifferentialEvolution::configuration(
  self : DifferentialEvolution,
) -> Configuration {
  {
    strategy: self.configuration_.strategy,
    crossover_type: self.configuration_.crossover_type,
    population_members: self.configuration_.population_members,
    stepsize_weight: self.configuration_.stepsize_weight,
    crossover_probability: self.configuration_.crossover_probability,
    seed: self.configuration_.seed,
    apply_bounds: self.configuration_.apply_bounds,
    crossover_is_adaptive: self.configuration_.crossover_is_adaptive,
    initial_population: self.configuration_.initial_population.map(fn(x) {
      x.copy()
    }),
    upper_bound: self.configuration_.upper_bound.copy(),
    lower_bound: self.configuration_.lower_bound.copy(),
  }
}

///|
fn clone_candidates(candidates : Array[Candidate]) -> Array[Candidate] raise {
  let result = Array::make(candidates.length(), Candidate::new())
  for i in 0..<candidates.length() {
    result[i] = {
      values: candidates[i].values.copy(),
      cost: candidates[i].cost,
    }
  }
  result
}

///|
fn sort_best_to_front(candidates : Array[Candidate]) -> Unit {
  for i in 1..<candidates.length() {
    if candidates[i].cost < candidates[0].cost {
      let temporary = candidates[0]
      candidates[0] = candidates[i]
      candidates[i] = temporary
    }
  }
}

///|
fn randomize_candidates(
  candidates : Array[Candidate],
  rng : @randomnumbers.MersenneTwisterUniformRng,
) -> Unit {
  for i = candidates.length() - 1; i > 0; i = i - 1 {
    let j = (rng.nextInt32() % (i + 1).to_uint()).to_int()
    let temporary = candidates[i]
    candidates[i] = candidates[j]
    candidates[j] = temporary
  }
}

///|
fn rotate_values(
  values : @linear_algebra.QlArray,
  rng : @randomnumbers.MersenneTwisterUniformRng,
) -> @linear_algebra.QlArray raise {
  let result = values.copy()
  for i = result.length() - 1; i > 0; i = i - 1 {
    let j = (rng.nextInt32() % (i + 1).to_uint()).to_int()
    let temporary = result[i]
    result.set(i, result[j])
    result.set(j, temporary)
  }
  result
}

///|
fn differential_evolution_trial_cost(
  problem : Problem,
  trial : @linear_algebra.QlArray,
) -> Double raise {
  let evaluated = Ok(problem.value(trial)) catch { error => Err(error) }
  match evaluated {
    Ok(cost) => if cost.is_finite() { cost } else { @base.QL_MAX_REAL }
    Err(@base.QlError::Requirement(_))
    | Err(@base.QlError::Failure(_))
    | Err(@base.QlError::Postcondition(_))
    | Err(@base.QlError::Assertion(_)) => @base.QL_MAX_REAL
    Err(error) => raise error
  }
}

///|
pub fn DifferentialEvolution::minimize(
  self : DifferentialEvolution,
  problem : Problem,
  end_criteria : EndCriteria,
) -> Type raise {
  problem.reset()
  let dimension = problem.current_value().length()
  @base.ql_require(dimension > 0, "no variables given")
  let population_size = if self.configuration_.initial_population.length() > 0 {
    self.configuration_.initial_population.length()
  } else {
    self.configuration_.population_members
  }
  let mut lower = self.configuration_.lower_bound
  let mut upper = self.configuration_.upper_bound
  if lower.length() == 0 {
    lower = problem.constraint().lower_bound(problem.current_value())
  }
  if upper.length() == 0 {
    upper = problem.constraint().upper_bound(problem.current_value())
  }
  @base.ql_require(
    lower.length() == dimension && upper.length() == dimension,
    "bounds dimension mismatch",
  )
  let population = Array::make(population_size, Candidate::new(size=dimension))
  let cost_function = problem.cost_function()
  for i in 0..<population_size {
    let candidate = Candidate::new(size=dimension)
    if i < self.configuration_.initial_population.length() {
      candidate.values = self.configuration_.initial_population[i].copy()
      @base.ql_require(
        candidate.values.length() == dimension,
        "wrong values size in initial population",
      )
    } else if i == 0 {
      candidate.values = problem.current_value()
    } else {
      for j in 0..<dimension {
        candidate.values.set(
          j,
          lower[j] + (upper[j] - lower[j]) * self.rng.nextReal(),
        )
      }
    }
    candidate.cost = CostFunction::value(cost_function, candidate.values)
    if !candidate.cost.is_finite() {
      candidate.cost = @base.QL_MAX_REAL
    }
    population[i] = candidate
  }
  sort_best_to_front(population)
  let mut best_ever = {
    values: population[0].values.copy(),
    cost: population[0].cost,
  }
  let size_weights = Array::make(
    population_size,
    self.configuration_.stepsize_weight,
  )
  let crossover_probabilities = Array::make(
    population_size,
    self.configuration_.crossover_probability,
  )
  let mut previous_best = population[0].cost
  let stationary = @ref.Ref(0)
  let ec_type = @ref.Ref(Type::None)
  let mut iteration = 0
  let mut continue_optimization = !end_criteria.check_max_iterations(
    iteration, ec_type,
  )
  while continue_optimization {
    iteration += 1
    let old_population = clone_candidates(population)
    let shuffled_population = clone_candidates(population)
    let shuffled_population_1 = match self.configuration_.strategy {
      Strategy::Rand1Standard
      | Strategy::CurrentToBest2Diffs
      | Strategy::Rand1DiffWithPerVectorDither
      | Strategy::Rand1DiffWithDither
      | Strategy::EitherOrWithOptimalRecombination
      | Strategy::Rand1SelfadaptiveWithRotation => {
        randomize_candidates(shuffled_population, self.rng)
        clone_candidates(shuffled_population)
      }
      Strategy::BestMemberWithJitter => {
        randomize_candidates(shuffled_population, self.rng)
        clone_candidates(shuffled_population)
      }
    }
    let shuffled_population_2 = match self.configuration_.strategy {
      Strategy::Rand1Standard
      | Strategy::Rand1DiffWithPerVectorDither
      | Strategy::Rand1DiffWithDither
      | Strategy::EitherOrWithOptimalRecombination
      | Strategy::Rand1SelfadaptiveWithRotation => {
        randomize_candidates(shuffled_population, self.rng)
        clone_candidates(shuffled_population)
      }
      Strategy::BestMemberWithJitter | Strategy::CurrentToBest2Diffs => {
        randomize_candidates(shuffled_population, self.rng)
        clone_candidates(shuffled_population)
      }
    }
    let mirror_population = if self.configuration_.strategy ==
      Strategy::BestMemberWithJitter {
      Array::make(population_size, best_ever)
    } else {
      clone_candidates(shuffled_population_1)
    }
    let per_dimension_weights = @linear_algebra.QlArray::new(dimension)
    if self.configuration_.strategy == Strategy::Rand1Standard ||
      self.configuration_.strategy == Strategy::Rand1DiffWithPerVectorDither ||
      self.configuration_.strategy == Strategy::Rand1DiffWithDither ||
      self.configuration_.strategy == Strategy::EitherOrWithOptimalRecombination ||
      self.configuration_.strategy == Strategy::Rand1SelfadaptiveWithRotation {
      randomize_candidates(shuffled_population, self.rng)
    }
    if self.configuration_.strategy == Strategy::Rand1DiffWithPerVectorDither {
      for j in 0..<dimension {
        per_dimension_weights.set(
          j,
          (1.0 - self.configuration_.stepsize_weight) * self.rng.nextReal() +
          self.configuration_.stepsize_weight,
        )
      }
    }
    let shared_weight = if self.configuration_.strategy ==
      Strategy::Rand1DiffWithDither {
      (1.0 - self.configuration_.stepsize_weight) * self.rng.nextReal() +
      self.configuration_.stepsize_weight
    } else {
      self.configuration_.stepsize_weight
    }
    let either_or_difference = if self.configuration_.strategy ==
      Strategy::EitherOrWithOptimalRecombination {
      self.rng.nextReal() < 0.5
    } else {
      false
    }
    if self.configuration_.strategy == Strategy::Rand1SelfadaptiveWithRotation {
      for i in 0..<population_size {
        if self.rng.nextReal() < 0.1 {
          size_weights[i] = 0.1 + self.rng.nextReal() * 0.9
        }
      }
    }
    for i in 0..<population_size {
      let rotated = self.configuration_.strategy ==
        Strategy::Rand1SelfadaptiveWithRotation &&
        self.rng.nextReal() < 0.1
      if rotated {
        population[i].values = rotate_values(best_ever.values, self.rng)
      }
      let base = shuffled_population[i].values
      for j in 0..<dimension {
        let weight = match self.configuration_.strategy {
          Strategy::Rand1DiffWithPerVectorDither => per_dimension_weights[j]
          Strategy::Rand1DiffWithDither => shared_weight
          Strategy::Rand1SelfadaptiveWithRotation => size_weights[i]
          _ => self.configuration_.stepsize_weight
        }
        let value = match self.configuration_.strategy {
          Strategy::Rand1Standard
          | Strategy::Rand1DiffWithPerVectorDither
          | Strategy::Rand1DiffWithDither =>
            base[j] +
            weight *
            (
              shuffled_population_1[i].values[j] -
              shuffled_population_2[i].values[j]
            )
          Strategy::BestMemberWithJitter =>
            best_ever.values[j] +
            (shuffled_population_1[i].values[j] - base[j]) *
            (0.0001 * self.rng.nextReal() + weight)
          Strategy::CurrentToBest2Diffs =>
            old_population[i].values[j] +
            weight * (best_ever.values[j] - old_population[i].values[j]) +
            weight * (base[j] - shuffled_population_1[i].values[j])
          Strategy::EitherOrWithOptimalRecombination =>
            if either_or_difference {
              old_population[i].values[j] +
              weight *
              (
                shuffled_population_1[i].values[j] -
                shuffled_population_2[i].values[j]
              )
            } else {
              let k = 0.5 * (self.configuration_.stepsize_weight + 1.0)
              old_population[i].values[j] +
              k *
              (
                shuffled_population_1[i].values[j] -
                shuffled_population_2[i].values[j] -
                2.0 * base[j]
              )
            }
          Strategy::Rand1SelfadaptiveWithRotation =>
            if rotated {
              population[i].values[j]
            } else {
              best_ever.values[j] +
              size_weights[i] *
              (
                shuffled_population_1[i].values[j] -
                shuffled_population_2[i].values[j]
              )
            }
        }
        population[i].values.set(j, value)
      }
    }
    if self.configuration_.crossover_is_adaptive {
      for i in 0..<population_size {
        if self.rng.nextReal() < 0.1 {
          crossover_probabilities[i] = self.rng.nextReal()
        }
      }
    }
    let probabilities = crossover_probabilities.copy()
    for i in 0..<population_size {
      probabilities[i] = match self.configuration_.crossover_type {
        CrossoverType::Normal => crossover_probabilities[i]
        CrossoverType::Binomial =>
          crossover_probabilities[i] * (1.0 - 1.0 / dimension.to_double()) +
          1.0 / dimension.to_double()
        CrossoverType::Exponential => {
          let mut power = 1.0
          for _ in 0..<dimension {
            power *= crossover_probabilities[i]
          }
          (1.0 - power) /
          (dimension.to_double() * (1.0 - crossover_probabilities[i]))
        }
      }
    }
    let new_population = clone_candidates(population)
    let trial_population = Array::make(
      population_size,
      @linear_algebra.QlArray::new(dimension),
    )
    for i in 0..<population_size {
      let trial = @linear_algebra.QlArray::new(dimension)
      for j in 0..<dimension {
        let mut old_weight = 1.0
        let mut mutant_weight = 1.0
        if self.rng.nextReal() < probabilities[i] {
          old_weight = 0.0
        } else {
          mutant_weight = 0.0
        }
        let value = old_population[i].values[j] * old_weight +
          new_population[i].values[j] * mutant_weight
        trial.set(j, value)
      }
      trial_population[i] = trial
    }
    for i in 0..<population_size {
      let trial = trial_population[i]
      if self.configuration_.apply_bounds {
        for j in 0..<dimension {
          if trial[j] > upper[j] {
            trial.set(
              j,
              upper[j] +
              self.rng.nextReal() * (mirror_population[i].values[j] - upper[j]),
            )
          }
          if trial[j] < lower[j] {
            trial.set(
              j,
              lower[j] +
              self.rng.nextReal() * (mirror_population[i].values[j] - lower[j]),
            )
          }
        }
      }
      let cost = differential_evolution_trial_cost(problem, trial)
      population[i] = { values: trial, cost, }
    }
    sort_best_to_front(population)
    if population[0].cost < best_ever.cost {
      best_ever = {
        values: population[0].values.copy(),
        cost: population[0].cost,
      }
    }
    if end_criteria.check_stationary_function_value(
        previous_best,
        population[0].cost,
        stationary,
        ec_type,
      ) {
      break
    }
    previous_best = population[0].cost
    continue_optimization = !end_criteria.check_max_iterations(
      iteration, ec_type,
    )
  }
  problem.set_current_value(best_ever.values)
  problem.set_function_value(best_ever.cost)
  ec_type.val
}

///|
pub impl OptimizationMethod for DifferentialEvolution with fn minimize(
  self,
  problem,
  end_criteria,
) {
  DifferentialEvolution::minimize(self, problem, end_criteria)
}
