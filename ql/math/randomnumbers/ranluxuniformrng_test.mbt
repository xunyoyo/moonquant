///|
test "Ranlux64UniformRng is repeatable and returns unit interval values" {
  let expected = @randomnumbers.Ranlux64UniformRng::new(223, 24, seed=17UL)
  assert_eq(expected.next().value, 0.9893515918064111)
  let first = @randomnumbers.Ranlux64UniformRng::new(223, 24, seed=17UL)
  let second = @randomnumbers.Ranlux64UniformRng::new(223, 24, seed=17UL)
  for _ in 0..<30 {
    let a = first.next()
    let b = second.next()
    assert_eq(a.value, b.value)
    assert_eq(a.weight, 1.0)
    assert_true(a.value >= 0.0 && a.value < 1.0)
  }
}

///|
test "Ranlux64UniformRng works as a scalar source for RandomSequenceGenerator" {
  let rsg = @randomnumbers.RandomSequenceGenerator::new(
    2,
    @randomnumbers.Ranlux64UniformRng::new(223, 24, seed=17UL),
  )
  let sample = rsg.next_sequence()
  assert_eq(sample.value.length(), 2)
  assert_eq(sample.weight, 1.0)
  assert_true(sample.value[0] >= 0.0 && sample.value[0] < 1.0)
  assert_true(sample.value[1] >= 0.0 && sample.value[1] < 1.0)
}
