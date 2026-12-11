// Ported from QuantLib v1.44 test-suite/interpolations.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "interpolations.cpp::testLaplaceInterpolation" {
  let matrix = @linear_algebra.Matrix::from_rows([
    [1.0, 2.0, 4.0],
    [6.0, @base.null(), 7.0],
    [5.0, 3.0, 2.0],
  ])
  laplace_interpolation(matrix)
  @testkit.assert_golden(matrix[(1, 1)], 4.5, atol=1.0e-12, rtol=0.0)
  assert_eq(matrix[(0, 0)], 1.0)
  let boundary = @linear_algebra.Matrix::from_rows([
    [1.0, @base.null(), 4.0],
    [6.0, 6.5, 7.0],
    [5.0, 3.0, 2.0],
  ])
  @math.laplace_interpolation(boundary)
  @testkit.assert_golden(boundary[(0, 1)], 2.5, atol=1.0e-12, rtol=0.0)
  let corner = @linear_algebra.Matrix::from_rows([
    [@base.null(), 2.0, 4.0],
    [6.0, 6.5, 7.0],
    [5.0, 3.0, 2.0],
  ])
  @math.laplace_interpolation(corner)
  @testkit.assert_golden(corner[(0, 0)], 4.0, atol=1.0e-12, rtol=0.0)
  let one_dimensional = @linear_algebra.Matrix::from_rows([
    [@base.null()],
    [@base.null()],
    [3.0],
    [5.0],
    [7.0],
    [@base.null()],
  ])
  laplace_interpolation(one_dimensional)
  assert_eq(one_dimensional[(0, 0)], 3.0)
  assert_eq(one_dimensional[(1, 0)], 3.0)
  assert_eq(one_dimensional[(5, 0)], 7.0)
}
