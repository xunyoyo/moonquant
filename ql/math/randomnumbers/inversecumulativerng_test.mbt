///|
priv struct ScalarTestUniformRng {
  value : Double
  weight : Double
}

///|
impl @randomnumbers.UniformRng for ScalarTestUniformRng with fn next(self) {
  @randomnumbers.Sample::new(self.value, self.weight)
}

///|
priv struct ScalarTestInverseCumulative {}

///|
impl @randomnumbers.InverseCumulative for ScalarTestInverseCumulative with fn call(
  _,
  value,
) {
  value * 2.0
}

///|
test "InverseCumulativeRng transforms the value and preserves weight" {
  let rng = @randomnumbers.InverseCumulativeRng::with_inverse_cumulative(
    ScalarTestUniformRng::{ value: 0.25, weight: 0.75, },
    ScalarTestInverseCumulative::{ },
  )
  let sample = rng.next()
  assert_eq(sample.value, 0.5)
  assert_eq(sample.weight, 0.75)
}

///|
priv struct IdentityInverseCumulative {}

///|
impl @randomnumbers.InverseCumulative for IdentityInverseCumulative with fn call(
  _,
  value,
) {
  value
}

///|
test "InverseCumulativeRng adapters share a directly supplied RNG" {
  let source = @randomnumbers.MersenneTwisterUniformRng::new(seed=42UL)
  let first = @randomnumbers.InverseCumulativeRng::with_inverse_cumulative(
    source,
    IdentityInverseCumulative::{ },
  )
  let second = @randomnumbers.InverseCumulativeRng::with_inverse_cumulative(
    source,
    IdentityInverseCumulative::{ },
  )
  let reference = @randomnumbers.MersenneTwisterUniformRng::new(seed=42UL)
  assert_eq(first.next().value, reference.nextReal())
  assert_eq(second.next().value, reference.nextReal())
}
