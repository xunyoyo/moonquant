// Ported from QuantLib v1.44 ql/experimental/math/isotropicrandomwalk.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Andres Hernandez

///|
test "Isotropic walk rescales coordinates by the relative bound widths" {
  let walk = @math.IsotropicRandomWalk::new(2.0, radius => radius, 1, seed=42)
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=42)
  let point = @linear_algebra.QlArray::new(3, fill=99.0)
  let signed_radius = if rng.nextReal() < 0.5 { -2.0 } else { 2.0 }
  walk.next_real(point)
  assert_eq(point[0], signed_radius)
  assert_eq(point[1], 99.0)
  let lower = @linear_algebra.QlArray::from_iter([-2.0, -1.0, -0.5].iter())
  let upper = @linear_algebra.QlArray::from_iter([2.0, 1.0, 0.5].iter())
  walk.set_dimension_with_bounds(3, lower, upper)
  walk.next_real(point)
  let theta = @base.M_PI * rng.nextReal()
  let phi = 2.0 * (@base.M_PI * rng.nextReal())
  @testkit.assert_golden(
    point[0],
    2.0 * @core_math.cos(theta),
    atol=1.0e-15,
    rtol=0.0,
  )
  @testkit.assert_golden(
    point[1],
    @core_math.sin(theta) * @core_math.cos(phi),
    atol=1.0e-15,
    rtol=0.0,
  )
  @testkit.assert_golden(
    point[2],
    0.5 * @core_math.sin(theta) * @core_math.sin(phi),
    atol=1.0e-15,
    rtol=0.0,
  )
}

///|
test "Isotropic walk writes at an offset or to a caller-supplied destination" {
  let walk = @math.IsotropicRandomWalk::new(2.0, radius => radius, 2, seed=42)
  let reference = @math.IsotropicRandomWalk::new(
    2.0,
    radius => radius,
    2,
    seed=42,
  )
  let expected = @linear_algebra.QlArray::new(2)
  let output = @linear_algebra.QlArray::new(3, fill=99.0)
  let invalid = Ok(walk.next_real(output, offset=2)) catch {
    error => Err(error)
  }
  assert_true(
    invalid is Err(@base.QlError::Requirement("Invalid walk output size")),
  )
  walk.next_real(output, offset=1)
  reference.next_real(expected)
  assert_eq(output[0], 99.0)
  assert_eq(output[1], expected[0])
  assert_eq(output[2], expected[1])

  let writes : Array[(Int32, Double)] = []
  walk.next_real_into((i, value) => writes.push((i, value)))
  reference.next_real(expected)
  assert_eq(writes, [(0, expected[0]), (1, expected[1])])
}
