///|
test "time_homogeneous_forward_correlation::evolved_matrices_are_independent" {
  let forward_correlation = @linear_algebra.Matrix::from_rows([
    [1.0, 0.25],
    [0.25, 1.0],
  ])
  let evolved = TimeHomogeneousForwardCorrelation::evolved_matrices(
    forward_correlation,
  )

  assert_eq(evolved.length(), 2)
  assert_eq(evolved[0].at((0, 0)), 1.0)
  assert_eq(evolved[0].at((1, 1)), 1.0)
  assert_eq(evolved[0].at((0, 1)), 0.25)
  assert_eq(evolved[1].at((0, 0)), 0.0)
  assert_eq(evolved[1].at((1, 1)), 1.0)
  assert_eq(evolved[1].at((0, 1)), 0.0)
}
