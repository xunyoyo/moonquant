// Ported from QuantLib v1.44 test-suite/matrices.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007, 2008 Klaus Spanderen
// Copyright (C) 2007 Neil Firth
// Copyright (C) 2016 Peter Caspers

///|
test "matrices.cpp::testMoorePenroseInverse" {
  let matrix = @linear_algebra.Matrix::from_rows([
    [64.0, 2.0, 3.0, 61.0, 60.0, 6.0],
    [9.0, 55.0, 54.0, 12.0, 13.0, 51.0],
    [17.0, 47.0, 46.0, 20.0, 21.0, 43.0],
    [40.0, 26.0, 27.0, 37.0, 36.0, 30.0],
    [32.0, 34.0, 35.0, 29.0, 28.0, 38.0],
    [41.0, 23.0, 22.0, 44.0, 45.0, 19.0],
    [49.0, 15.0, 14.0, 52.0, 53.0, 11.0],
    [8.0, 58.0, 59.0, 5.0, 4.0, 62.0],
  ])
  let inverse = @math.moore_penrose_inverse(matrix)
  let x = inverse.mul_vector(@linear_algebra.QlArray::new(8, fill=260.0))
  let cached = [
    1.153846153846152, 1.461538461538463, 1.384615384615384, 1.384615384615385, 1.461538461538462,
    1.153846153846152,
  ]
  for i in 0..<6 {
    @testkit.assert_golden(
      x[i],
      cached[i],
      atol=500.0 * @base.QL_EPSILON,
      rtol=0.0,
    )
  }
  let y = matrix.mul_vector(x)
  for i in 0..<6 {
    @testkit.assert_golden(
      y[i],
      260.0,
      atol=2000.0 * @base.QL_EPSILON,
      rtol=0.0,
    )
  }
}
