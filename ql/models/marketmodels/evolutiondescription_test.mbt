///|
test "EvolutionDescription derives taus, first alive rates, and measures" {
  let evolution = EvolutionDescription::new([0.5, 1.0, 1.5, 2.0], evolution_times=[
    0.5, 1.0, 1.5,
  ])
  assert_eq(evolution.number_of_rates(), 3)
  assert_eq(evolution.number_of_steps(), 3)
  assert_eq(evolution.rate_taus(), [0.5, 0.5, 0.5])
  assert_eq(evolution.first_alive_rate(), [0, 1, 2])
  assert_eq(moneyMarketMeasure(evolution), [0, 1, 2])
  assert_true(isInTerminalMeasure(evolution, [3, 3, 3]))
  checkCompatibility(evolution, [0, 1, 2])
}

///|
test "EvolutionDescription defaults evolution times and relevance ranges" {
  let evolution = EvolutionDescription::new([0.25, 0.5, 0.75])
  assert_eq(evolution.evolution_times(), [0.25, 0.5])
  assert_eq(evolution.relevance_rates(), [(0, 2), (0, 2)])
}
