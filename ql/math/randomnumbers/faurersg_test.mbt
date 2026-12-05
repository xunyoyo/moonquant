// Ported from QuantLib v1.44 ql/math/randomnumbers/faurersg.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2004 Gianni Piolanti

///|
test "FaureRsg emits the known base-two and base-three points" {
  let one_dimensional = @randomnumbers.FaureRsg::new(1)
  let expected_base_two = [0.5, 0.75, 0.25, 0.375, 0.875, 0.625, 0.125]
  for expected in expected_base_two {
    let point = one_dimensional.nextSequence().value
    @testkit.assert_golden(point[0], expected, atol=1.0e-15, rtol=0.0)
  }

  let three_dimensional = @randomnumbers.FaureRsg::new(3)
  let expected_base_three : Array[Array[Double]] = [
    [1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0],
    [2.0 / 3.0, 2.0 / 3.0, 2.0 / 3.0],
    [7.0 / 9.0, 1.0 / 9.0, 4.0 / 9.0],
    [1.0 / 9.0, 4.0 / 9.0, 7.0 / 9.0],
    [4.0 / 9.0, 7.0 / 9.0, 1.0 / 9.0],
    [5.0 / 9.0, 2.0 / 9.0, 8.0 / 9.0],
    [8.0 / 9.0, 5.0 / 9.0, 2.0 / 9.0],
    [2.0 / 9.0, 8.0 / 9.0, 5.0 / 9.0],
  ]
  for expected in expected_base_three {
    let point = three_dimensional.nextSequence().value
    for dimension in 0..<3 {
      @testkit.assert_golden(
        point[dimension],
        expected[dimension],
        atol=1.0e-15,
        rtol=0.0,
      )
    }
  }
}

///|
test "FaureRsg preserves integer state and returns snapshots" {
  let rsg = @randomnumbers.FaureRsg::new(2)
  assert_eq(rsg.dimension(), 2)
  assert_eq(rsg.lastIntSequence(), [0L, 0L])
  assert_eq(rsg.nextIntSequence(), [4611686018427387904L, 4611686018427387904L])
  let last_integer = rsg.lastIntSequence()
  last_integer[0] = 999L
  assert_eq(rsg.lastIntSequence(), [4611686018427387904L, 4611686018427387904L])
  assert_eq(rsg.nextSequence().value, [0.75, 0.25])
  assert_eq(rsg.lastSequence().value, [0.75, 0.25])
  let last_real = rsg.lastSequence()
  last_real.value[0] = -1.0
  assert_eq(rsg.lastSequence().value, [0.75, 0.25])
}

///|
test "KnuthUniformRng and LecuyerUniformRng produce repeatable samples" {
  let knuth_a = @randomnumbers.KnuthUniformRng::new(seed=123456L)
  let knuth_b = @randomnumbers.KnuthUniformRng::new(seed=123456L)
  let lecuyer_a = @randomnumbers.LecuyerUniformRng::new(seed=123456L)
  let lecuyer_b = @randomnumbers.LecuyerUniformRng::new(seed=123456L)
  for _ in 0..<100 {
    let ka = knuth_a.next()
    let kb = knuth_b.next()
    let la = lecuyer_a.next()
    let lb = lecuyer_b.next()
    assert_eq(ka.value, kb.value)
    assert_eq(la.value, lb.value)
    assert_true(ka.value > 0.0 && ka.value < 1.0)
    assert_eq(ka.weight, 1.0)
    assert_true(la.value > 0.0 && la.value < 1.0)
    assert_eq(la.weight, 1.0)
  }
}
