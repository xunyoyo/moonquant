// Ported from QuantLib v1.44 ql/experimental/math/fireflyalgorithm.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Andres Hernandez

///|
test "pure firefly differential evolution copies the random base into the original best slot" {
  let walk = DistributionRandomWalk::new(_ => 0.0, seed=42)
  let algorithm = FireflyAlgorithm::new(
    3,
    ExponentialIntensity::new(1.0, 0.0, 1.0),
    walk,
    mde=3,
    seed=5489,
  )
  let evaluations : Array[Double] = []
  let cost = @optimization.SimpleCostFunction::new(point => {
    evaluations.push(point[0])
    point.copy()
  })
  let problem = @optimization.Problem::new(
    cost,
    @optimization.BoundaryConstraint::new(0.0, 1.0),
    initial_value=@linear_algebra.QlArray::new(1),
  )
  let criteria = @optimization.EndCriteria::new(4, 2, 1.0e-8, 1.0e-8, 1.0e-8)
  algorithm.start_state(problem, criteria)
  let state = algorithm.population
  state.values.sort_by((a, b) => a.0.compare(b.0))
  let proposal = @linear_algebra.QlArray::new(1)
  let best : FireflyBest = { value: 0.25, point: state.positions[2].copy(), }
  algorithm.differential_evolution_step(problem, proposal, best)
  assert_eq(evaluations, [0.5, 0.75, 0.25, 0.25, 0.75, 0.5])
  assert_eq(state.positions[2][0], 0.75)
  assert_eq(state.values[2], (0.25, 1))
  assert_eq(best.point[0], 0.25)
}
