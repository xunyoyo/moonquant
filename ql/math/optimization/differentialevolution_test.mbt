///|
test "DifferentialEvolution supports every strategy and crossover type" {
  let strategies = [
    Strategy::Rand1Standard,
    Strategy::BestMemberWithJitter,
    Strategy::CurrentToBest2Diffs,
    Strategy::Rand1DiffWithPerVectorDither,
    Strategy::Rand1DiffWithDither,
    Strategy::EitherOrWithOptimalRecombination,
    Strategy::Rand1SelfadaptiveWithRotation,
  ]
  let crossover_types = [
    CrossoverType::Normal,
    CrossoverType::Binomial,
    CrossoverType::Exponential,
  ]
  for strategy in strategies {
    for crossover_type in crossover_types {
      let initial = @linear_algebra.QlArray::new(2, fill=1.5)
      initial.set(1, -1.25)
      let problem = Problem::new(
        SimpleCostFunction::new(x => x.copy()),
        BoundaryConstraint::new(-2.0, 2.0),
        initial_value=initial,
      )
      let initial_cost = problem.value(initial)
      let configuration = Configuration::new()
        .with_population_members(8)
        .with_stepsize_weight(0.7)
        .with_crossover_probability(0.8)
        .with_seed(19)
        .with_adaptive_crossover(enabled=true)
        .with_strategy(strategy)
        .with_crossover_type(crossover_type)
      let optimizer = DifferentialEvolution::new(configuration~)
      let criteria = EndCriteria::new(30, 5, 1.0e-8, 1.0e-8, 1.0e-8)
      ignore(optimizer.minimize(problem, criteria))
      let result = problem.current_value()
      assert_true(problem.function_value() <= initial_cost)
      assert_true(result[0] >= -2.0 && result[0] <= 2.0)
      assert_true(result[1] >= -2.0 && result[1] <= 2.0)
    }
  }
}

///|
test "DifferentialEvolution validates configuration ranges" {
  let probability = Ok(Configuration::new().with_crossover_probability(-0.1)) catch {
    error => Err(error)
  }
  assert_true(probability is Err(@base.QlError::Requirement(_)))
  let weight = Ok(Configuration::new().with_stepsize_weight(2.1)) catch {
    error => Err(error)
  }
  assert_true(weight is Err(@base.QlError::Requirement(_)))
}
