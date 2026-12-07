// Ported from QuantLib v1.44 test-suite/numericaldifferentiation.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Klaus Spanderen

///|
fn assert_arrays_same(
  calculated : @linear_algebra.QlArray,
  expected : ArrayView[Double],
) -> Unit raise {
  assert_eq(calculated.length(), expected.length())
  for i in 0..<expected.length() {
    let a = calculated[i]
    let b = expected[i]
    let eps = 500.0 * @base.QL_EPSILON
    let same = if b.abs() < @base.QL_EPSILON {
      a.abs() < eps
    } else {
      ((a - b) / b).abs() < eps
    }
    assert_true(same)
  }
}

///|
fn assert_value_with_tolerance(
  calculated : Double,
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  @testkit.assert_golden(calculated, expected, atol=tolerance, rtol=0.0)
}

///|
test "numericaldifferentiation.cpp::testTabulatedCentralScheme" {
  let f : (Double) -> Double raise = fn(x) { x }
  assert_arrays_same(
    NumericalDifferentiation::with_scheme(f, 1, 1.0, 3, Central).weights(),
    [-0.5, 0.0, 0.5],
  )
  assert_arrays_same(
    NumericalDifferentiation::with_scheme(f, 1, 0.5, 3, Central).weights(),
    [-1.0, 0.0, 1.0],
  )
  assert_arrays_same(
    NumericalDifferentiation::with_scheme(f, 1, 0.25, 7, Central).weights(),
    [
      -4.0 / 60.0,
      12.0 / 20.0,
      -12.0 / 4.0,
      0.0,
      12.0 / 4.0,
      -12.0 / 20.0,
      4.0 / 60.0,
    ],
  )
  assert_arrays_same(
    NumericalDifferentiation::with_scheme(
      f,
      4,
      @core_math.pow(0.5, 0.25),
      9,
      Central,
    ).weights(),
    [
      14.0 / 240.0,
      -4.0 / 5.0,
      338.0 / 60.0,
      -244.0 / 15.0,
      182.0 / 8.0,
      -244.0 / 15.0,
      338.0 / 60.0,
      -4.0 / 5.0,
      14.0 / 240.0,
    ],
  )
  assert_arrays_same(
    NumericalDifferentiation::with_scheme(f, 1, 0.5, 7, Central).offsets(),
    [-1.5, -1.0, -0.5, 0.0, 0.5, 1.0, 1.5],
  )
}

///|
test "numericaldifferentiation.cpp::testTabulatedBackwardScheme" {
  let f : (Double) -> Double raise = fn(x) { x }
  assert_arrays_same(
    NumericalDifferentiation::with_scheme(f, 1, 1.0, 2, Backward).weights(),
    [1.0, -1.0],
  )
  assert_arrays_same(
    NumericalDifferentiation::with_scheme(f, 2, 2.0, 4, Backward).weights(),
    [2.0 / 4.0, -5.0 / 4.0, 4.0 / 4.0, -1.0 / 4.0],
  )
  assert_arrays_same(
    NumericalDifferentiation::with_scheme(f, 4, 1.0, 6, Backward).weights(),
    [3.0, -14.0, 26.0, -24.0, 11.0, -2.0],
  )
  assert_arrays_same(
    NumericalDifferentiation::with_scheme(f, 2, 0.5, 4, Backward).offsets(),
    [0.0, -0.5, -1.0, -1.5],
  )
}

///|
test "numericaldifferentiation.cpp::testTabulatedForwardScheme" {
  let f : (Double) -> Double raise = fn(x) { x }
  assert_arrays_same(
    NumericalDifferentiation::with_scheme(f, 1, 1.0, 2, Forward).weights(),
    [-1.0, 1.0],
  )
  assert_arrays_same(
    NumericalDifferentiation::with_scheme(f, 1, 0.5, 3, Forward).weights(),
    [-6.0 / 2.0, 4.0, -2.0 / 2.0],
  )
  assert_arrays_same(
    NumericalDifferentiation::with_scheme(f, 1, 0.5, 7, Forward).weights(),
    [
      -98.0 / 20.0,
      12.0,
      -30.0 / 2.0,
      40.0 / 3.0,
      -30.0 / 4.0,
      12.0 / 5.0,
      -2.0 / 6.0,
    ],
  )
  assert_arrays_same(
    NumericalDifferentiation::with_scheme(f, 2, 0.5, 4, Forward).offsets(),
    [0.0, 0.5, 1.0, 1.5],
  )
}

///|
test "numericaldifferentiation.cpp::testIrregularSchemeFirstOrder" {
  let f : (Double) -> Double raise = fn(x) { x }
  let h1 = 5.0e-7
  let h2 = 3.0e-6
  let alpha = -h2 / (h1 * (h1 + h2))
  let gamma = h1 / (h2 * (h1 + h2))
  let beta = -alpha - gamma
  let offsets = @linear_algebra.QlArray::from_buffer([-h1, 0.0, h2])
  assert_arrays_same(NumericalDifferentiation::new(f, 1, offsets).weights(), [
    alpha, beta, gamma,
  ])
}

///|
test "numericaldifferentiation.cpp::testIrregularSchemeSecondOrder" {
  let f : (Double) -> Double raise = fn(x) { x }
  let h1 = 2.0e-7
  let h2 = 8.0e-8
  let alpha = 2.0 / (h1 * (h1 + h2))
  let gamma = 2.0 / (h2 * (h1 + h2))
  let beta = -alpha - gamma
  let offsets = @linear_algebra.QlArray::from_buffer([-h1, 0.0, h2])
  assert_arrays_same(NumericalDifferentiation::new(f, 2, offsets).weights(), [
    alpha, beta, gamma,
  ])
}

///|
test "numericaldifferentiation.cpp::testDerivativesOfSineFunction" {
  let f : (Double) -> Double raise = fn(x) { @core_math.sin(x) }
  let df_central = NumericalDifferentiation::with_scheme(
    f,
    1,
    @base.QL_EPSILON.sqrt(),
    3,
    Central,
  )
  let df_backward = NumericalDifferentiation::with_scheme(
    f,
    1,
    @base.QL_EPSILON.sqrt(),
    3,
    Backward,
  )
  let df_forward = NumericalDifferentiation::with_scheme(
    f,
    1,
    @base.QL_EPSILON.sqrt(),
    3,
    Forward,
  )
  let mut x = 0.0
  while x < 5.0 {
    let expected = @core_math.cos(x)
    assert_value_with_tolerance(df_central.evaluate(x), expected, 1.0e-8)
    assert_value_with_tolerance(df_backward.evaluate(x), expected, 1.0e-6)
    assert_value_with_tolerance(df_forward.evaluate(x), expected, 1.0e-6)
    x += 0.1
  }
  let df4_central = NumericalDifferentiation::with_scheme(
    f,
    4,
    1.0e-2,
    7,
    Central,
  )
  let df4_backward = NumericalDifferentiation::with_scheme(
    f,
    4,
    1.0e-2,
    7,
    Backward,
  )
  let df4_forward = NumericalDifferentiation::with_scheme(
    f,
    4,
    1.0e-2,
    7,
    Forward,
  )
  x = 0.0
  while x < 5.0 {
    let expected = @core_math.sin(x)
    assert_value_with_tolerance(df4_central.evaluate(x), expected, 1.0e-4)
    assert_value_with_tolerance(df4_backward.evaluate(x), expected, 1.0e-4)
    assert_value_with_tolerance(df4_forward.evaluate(x), expected, 1.0e-4)
    x += 0.1
  }
  let offsets = [-0.01, -0.02, 0.03, 0.014, 0.041]
  let df3_irregular = NumericalDifferentiation::new(
    f,
    3,
    @linear_algebra.QlArray::from_iter(offsets.iter()),
  )
  assert_arrays_same(df3_irregular.offsets(), offsets)
  x = 0.0
  while x < 5.0 {
    assert_value_with_tolerance(
      df3_irregular.evaluate(x),
      -@core_math.cos(x),
      5.0e-5,
    )
    x += 0.1
  }
}

///|
fn vandermonde_coefficients(
  order : Int32,
  x : Double,
  points : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let n = points.length()
  let q = points.sub_scalar(x)
  let matrix = @linear_algebra.Matrix::new(n, n, fill=1.0)
  let rhs = @linear_algebra.QlArray::new(n, fill=0.0)
  rhs[order] = 1.0
  for i in 1..<n {
    let factorial = @distributions.Factorial::get(i.reinterpret_as_uint())
    for j in 0..<n {
      matrix[(i, j)] = @core_math.pow(q[j], i.to_double()) / factorial
    }
  }
  @linear_algebra.inverse(matrix).mul_vector(rhs)
}

///|
test "numericaldifferentiation.cpp::testCoefficientBasedOnVandermonde" {
  let f : (Double) -> Double raise = fn(x) { x }
  let order_begin = 1
  let order_end_extra = 3
  for order in 0..<5 {
    let point_count_begin = order + order_begin
    let point_count_end = order + order_end_extra
    for point_count in point_count_begin..<point_count_end {
      let grid_points = @linear_algebra.QlArray::new(point_count, fill=0.0)
      for i in 0..<point_count {
        let p = i.to_double()
        grid_points[i] = @core_math.sin(p) + @core_math.cos(p)
      }
      let x = 0.3902842
      let expected_weights = vandermonde_coefficients(order, x, grid_points)
      let nd = NumericalDifferentiation::new(
        f,
        order,
        grid_points.sub_scalar(x),
      )
      assert_arrays_same(
        grid_points,
        nd.offsets().add_scalar(x).iter().collect(),
      )
      assert_arrays_same(expected_weights, nd.weights().iter().collect())
    }
  }
}
