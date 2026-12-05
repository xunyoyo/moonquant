// Ported from QuantLib v1.44 `ql/math/interpolations/multicubicspline.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Roman Gitlin

///|
test "D0046 one-dimensional table construction and interpolation" {
  let grid = [[0.0, 1.0, 2.0, 3.0]]
  let values = @interpolations.DataTable::new(grid)
  values.set([0], 0.0)
  values.set([1], 1.0)
  values.set([2], 2.0)
  values.set([3], 3.0)
  let spline = @interpolations.MultiCubicSpline::new(grid, values)
  assert_eq(spline.dimensions(), 1)
  assert_eq(spline.call([1.0]), 1.0)
  assert_close(spline.call([1.5]), 1.5)
}

///|
test "D0046 two-dimensional node and between-node values" {
  let grid = [[0.0, 1.0, 2.0, 3.0], [0.0, 1.0, 2.0, 3.0]]
  let values = @interpolations.DataTable::new(grid)
  for i in 0..<4 {
    for j in 0..<4 {
      values.set([i, j], (i + 2 * j).to_double())
    }
  }
  let spline = @interpolations.MultiCubicSpline::new(grid, values)
  assert_eq(spline.call([1.0, 2.0]), 5.0)
  assert_close(spline.call([1.5, 1.5]), 4.5)
}

///|
test "D0046 three-dimensional node and between-node values" {
  let grid = [[0.0, 1.0, 2.0, 3.0], [0.0, 1.0, 2.0, 3.0], [0.0, 1.0, 2.0, 3.0]]
  let values = @interpolations.DataTable::new(grid)
  for i in 0..<4 {
    for j in 0..<4 {
      for k in 0..<4 {
        values.set([i, j, k], (i + 2 * j + 3 * k).to_double())
      }
    }
  }
  let spline = @interpolations.MultiCubicSpline::new(grid, values)
  assert_eq(spline.call([1.0, 2.0, 2.0]), 11.0)
  assert_close(spline.call([1.5, 1.5, 1.5]), 9.0)
}

///|
fn assert_close(actual : Double, expected : Double) -> Unit raise {
  let relative_error = (actual - expected).abs() / expected.abs()
  assert_true(relative_error <= 1.0e-12)
}

///|
test "D0046 invalid dimensions and data-table indices raise QlError" {
  let grid = [[0.0, 1.0, 2.0, 3.0]]
  let values = @interpolations.DataTable::new(grid)
  let wrong_point = @interpolations.MultiCubicSpline::new(grid, values)
  let point_error = Ok(wrong_point.call([0.0, 1.0])) catch {
    error => Err(error)
  }
  assert_true(
    point_error
    is Err(
      @base.QlError::Requirement("Point must match the number of dimensions"),
    ),
  )
  let bad_get = Ok(values.get([4])) catch { error => Err(error) }
  assert_true(
    bad_get
    is Err(@base.QlError::Requirement("Data-table index is out of bounds")),
  )
  let bad_set = Ok(values.set([], 2.0)) catch { error => Err(error) }
  assert_true(
    bad_set
    is Err(@base.QlError::Requirement("Data-table index has wrong dimension")),
  )
}

///|
test "D0046 spline observes shared data and refreshed grid increments" {
  let grid = [[0.0, 1.0, 2.0, 3.0]]
  let values = @interpolations.DataTable::new(grid)
  values.set([0], 0.0)
  values.set([1], 1.0)
  values.set([2], 2.0)
  values.set([3], 3.0)
  let spline = @interpolations.MultiCubicSpline::new(grid, values, ae=[true])
  values.set([1], 7.0)
  assert_eq(spline.call([1.0]), 7.0)
  values.set([1], 1.0)
  grid[0][1] = 1.5
  spline.set_shared_increments()
  assert_close(spline.call([1.5]), 1.0)
}
