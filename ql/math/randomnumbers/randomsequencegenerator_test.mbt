///|
priv struct SequenceTestUniformRng {
  mut index : Int32
}

///|
impl @randomnumbers.UniformRng for SequenceTestUniformRng with fn next(self) {
  self.index += 1
  @randomnumbers.Sample::new(self.index.to_double(), 0.5)
}

///|
impl @randomnumbers.UniformInt32Rng for SequenceTestUniformRng with fn next_int32(
  self,
) {
  self.index += 1
  self.index.to_uint64()
}

///|
test "RandomSequenceGenerator uses RNG traits and multiplies weights" {
  let rsg = @randomnumbers.RandomSequenceGenerator::new(2, SequenceTestUniformRng::{
    index: 0,
  })
  let sample = rsg.next_sequence()
  assert_eq(sample.value, [1.0, 2.0])
  assert_eq(sample.weight, 0.25)
  assert_eq(rsg.dimension(), 2)
  assert_eq(rsg.next_int32_sequence(), [3UL, 4UL])
}

///|
test "RandomSequenceGenerator seed overload accepts zero dimension" {
  let rsg = @randomnumbers.RandomSequenceGenerator::from_seed(0, seed=17UL)
  let sample = rsg.next_sequence()
  assert_eq(sample.value, [])
  assert_eq(sample.weight, 1.0)
}

///|
test "RandomSequenceGenerator takes ownership of an independent RNG copy" {
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=314159UL)
  let first = @randomnumbers.RandomSequenceGenerator::new(1, rng)
  let second = @randomnumbers.RandomSequenceGenerator::new(1, rng.copy())
  for _ in 0..<5 {
    assert_eq(first.next_sequence().value, second.next_sequence().value)
  }
}

///|
test "RandomSequenceGenerator adapters share a directly supplied RNG" {
  let shared_rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=271828UL)
  let first = @randomnumbers.RandomSequenceGenerator::new(1, shared_rng)
  let second = @randomnumbers.RandomSequenceGenerator::new(1, shared_rng)
  let reference = @randomnumbers.MersenneTwisterUniformRng::new(seed=271828UL)
  assert_eq(first.next_sequence().value, [reference.nextReal()])
  assert_eq(second.next_sequence().value, [reference.nextReal()])
}
