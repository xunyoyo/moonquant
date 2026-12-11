// Ported from QuantLib v1.44 ql/experimental/math/polarstudenttrng.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
test "Polar Student-t generator returns unit-weight finite samples" {
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=42)
  let student = PolarStudentTRng::new(5.0, rng)
  for _ in 0..<100 {
    let sample = student.next()
    assert_true(sample.value.is_finite())
    assert_eq(sample.weight, 1.0)
  }
}

///|
test "Polar Student-t seed constructor reproduces the supplied generator" {
  let from_seed = @math.PolarStudentTRng::from_seed(
    5.0,
    seed => @randomnumbers.MersenneTwisterUniformRng::new(seed~),
    seed=42,
  )
  let from_generator = @math.PolarStudentTRng::new(
    5.0,
    @randomnumbers.MersenneTwisterUniformRng::new(seed=42),
  )
  for _ in 0..<100 {
    assert_eq(from_seed.next().value, from_generator.next().value)
  }
}
