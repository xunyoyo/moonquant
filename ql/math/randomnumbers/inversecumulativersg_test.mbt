///|
priv struct VectorTestUniformRsg {}

///|
impl @randomnumbers.UniformRsg for VectorTestUniformRsg with fn next_sequence(_) {
  @randomnumbers.Sample::new([0.25, 0.5], 0.75)
}

///|
impl @randomnumbers.UniformRsg for VectorTestUniformRsg with fn dimension(_) {
  2
}

///|
priv struct VectorTestInverseCumulative {}

///|
impl @randomnumbers.InverseCumulative for VectorTestInverseCumulative with fn call(
  _,
  value,
) {
  value * 2.0
}

///|
priv struct VectorSourceScalarRng {
  mut index : Int32
}

///|
impl @randomnumbers.UniformRng for VectorSourceScalarRng with fn next(self) {
  self.index += 1
  @randomnumbers.Sample::new(self.index.to_double() / 4.0, 0.5)
}

///|
test "InverseCumulativeRsg transforms components and preserves weight" {
  let rsg = @randomnumbers.InverseCumulativeRsg::with_inverse_cumulative(
    VectorTestUniformRsg::{ },
    VectorTestInverseCumulative::{ },
  )
  let sample = rsg.next_sequence()
  assert_eq(sample.value, [0.5, 1.0])
  assert_eq(sample.weight, 0.75)
  assert_eq(rsg.dimension(), 2)
  assert_eq(rsg.last_sequence().value, [0.5, 1.0])
}

///|
test "InverseCumulativeRsg accepts RandomSequenceGenerator" {
  let uniform = @randomnumbers.RandomSequenceGenerator::new(2, VectorSourceScalarRng::{
    index: 0,
  })
  let rsg = @randomnumbers.InverseCumulativeRsg::with_inverse_cumulative(
    uniform,
    VectorTestInverseCumulative::{ },
  )
  assert_eq(rsg.next_sequence().value, [0.5, 1.0])
}

///|
test "InverseCumulativeRsg adapters share a directly supplied generator" {
  let source = @randomnumbers.RandomSequenceGenerator::from_seed(2, seed=42UL)
  let first = @randomnumbers.InverseCumulativeRsg::with_inverse_cumulative(
    source,
    VectorTestInverseCumulative::{ },
  )
  let second = @randomnumbers.InverseCumulativeRsg::with_inverse_cumulative(
    source,
    VectorTestInverseCumulative::{ },
  )
  let reference = @randomnumbers.RandomSequenceGenerator::from_seed(
    2,
    seed=42UL,
  )
  let first_reference = reference.next_sequence().value
  let second_reference = reference.next_sequence().value
  assert_eq(first.next_sequence().value, [
    first_reference[0] * 2.0,
    first_reference[1] * 2.0,
  ])
  assert_eq(second.next_sequence().value, [
    second_reference[0] * 2.0,
    second_reference[1] * 2.0,
  ])
}
