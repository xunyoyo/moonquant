///|
test "RandomizedLDS resets to an independent initial LDS copy" {
  let generator = @randomnumbers.RandomizedLDS::from_dimension(
    2,
    lds_seed=0UL,
    prs_seed=31UL,
  )
  let first = generator.nextSequence()
  let second = generator.nextSequence()
  assert_true(first.value != second.value)
  assert_eq(first.value.length(), 2)
  assert_eq(second.value.length(), 2)
  generator.nextRandomizer()
  let restarted = generator.nextSequence()

  let expected = @randomnumbers.RandomizedLDS::from_dimension(
    2,
    lds_seed=0UL,
    prs_seed=31UL,
  )
  expected.nextRandomizer()
  let expected_first = expected.nextSequence()
  assert_eq(restarted.value, expected_first.value)
  assert_eq(restarted.weight, expected_first.weight)
  assert_eq(generator.lastSequence().value, restarted.value)
  assert_eq(generator.dimension(), 2)
}
