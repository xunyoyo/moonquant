///|
test "single and multi variate policies generate a seeded first sample" {
  let single = @montecarlo.SingleVariate::pseudo_random().make_sequence_generator(
    1, 42UL,
  )
  let multi = @montecarlo.MultiVariate::pseudo_random().make_sequence_generator(
    1, 42UL,
  )
  let single_sample = @montecarlo.MonteCarloSequenceGenerator::next_sequence(
    single,
  )
  let multi_sample = @montecarlo.MonteCarloSequenceGenerator::next_sequence(
    multi,
  )
  assert_eq(single_sample.value.length(), 1)
  assert_eq(multi_sample.value.length(), 1)
  assert_eq(single_sample.weight, 1.0)
  assert_eq(multi_sample.weight, 1.0)
  assert_eq(single_sample.value[0], multi_sample.value[0])
}
