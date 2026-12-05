// Ported from QuantLib v1.44 ql/math/randomnumbers/randomizedlds.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano

///|
pub struct SeededTestLds {
  dimension : Int32
  seed : UInt64
  initial_value : Double
  mut next_value : Double
}

///|
pub impl UniformRsg for SeededTestLds with fn dimension(self) {
  self.dimension
}

///|
pub impl UniformRsg for SeededTestLds with fn next_sequence(self) {
  let value = Array::make(self.dimension, self.next_value)
  self.next_value += 1.0
  Sample::new(value, 1.0)
}

///|
fn SeededTestLds::copy(self : SeededTestLds) -> SeededTestLds {
  {
    dimension: self.dimension,
    seed: self.seed,
    initial_value: self.initial_value,
    next_value: self.next_value,
  }
}

///|
fn seeded_test_lds(dimension : Int32, seed : UInt64) -> SeededTestLds {
  let initial_value = seed.to_double()
  { dimension, seed, initial_value, next_value: initial_value, }
}

///|
test "RandomizedLDS keeps working and pristine Faure states independent" {
  let randomized = RandomizedLDS::new(
    FaureRsg::new(2),
    RandomSequenceGenerator::from_seed(2, seed=17UL),
    copy_lds=FaureRsg::copy,
  )
  ignore(randomized.nextSequence())
  ignore(randomized.nextSequence())
  assert_eq(randomized.ldsg.progress.val.bary[0], 0L)
  assert_eq(randomized.ldsg.progress.val.bary[1], 1L)
  assert_eq(randomized.pristine_ldsg.progress.val.bary[0], 0L)
  assert_eq(randomized.pristine_ldsg.progress.val.bary[1], 0L)

  // A change to the pristine state is isolated from the working generator.
  randomized.pristine_ldsg.progress.val.bary[1] = 3L
  assert_eq(randomized.ldsg.progress.val.bary[1], 1L)

  // A change to the working state is isolated from the pristine generator.
  randomized.ldsg.progress.val.bary[1] = 4L
  assert_eq(randomized.pristine_ldsg.progress.val.bary[1], 3L)
}

///|
test "RandomizedLDS passes the LDS seed to its concrete constructor" {
  let randomized = RandomizedLDS::from_seeded_dimension(
    2,
    1UL,
    prs_seed=31UL,
    make_lds=seeded_test_lds,
    copy_lds=SeededTestLds::copy,
  )
  assert_eq(randomized.ldsg.seed, 1UL)
  assert_eq(randomized.pristine_ldsg.seed, 1UL)
  assert_eq(randomized.ldsg.initial_value, 1.0)
  assert_eq(randomized.pristine_ldsg.initial_value, 1.0)
  ignore(randomized.nextSequence())
  randomized.nextRandomizer()
  assert_eq(randomized.ldsg.next_value, 1.0)
  ignore(randomized.nextSequence())
  assert_eq(randomized.ldsg.next_value, 2.0)
  assert_eq(randomized.pristine_ldsg.next_value, 1.0)
}
