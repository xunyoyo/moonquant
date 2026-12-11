// Ported from QuantLib v1.44 ql/experimental/math/laplaceinterpolation.hpp.
// Ported from QuantLib v1.44 ql/experimental/math/laplaceinterpolation.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015, 2024 Peter Caspers

///|
/// Layout, fixed observations, and the solved values for a Laplace grid.
pub struct LaplaceInterpolation {
  priv y : (Array[Int32]) -> Double raise @base.QlError
  priv x : Array[Array[Double]]
  priv included : Array[Bool]
  priv strides : Array[Int32]
  priv number_included : Int32
  priv solution : @linear_algebra.QlArray
}

///|
fn laplace_decode(
  index : Int32,
  dimensions : Array[Int32],
  strides : Array[Int32],
) -> Array[Int32] {
  let coordinates = Array::make(dimensions.length(), 0)
  for d in 0..<dimensions.length() {
    coordinates[d] = index / strides[d] % dimensions[d]
  }
  coordinates
}

///|
fn laplace_index(coordinates : Array[Int32], strides : Array[Int32]) -> Int32 {
  let mut index = 0
  for d in 0..<coordinates.length() {
    index += coordinates[d] * strides[d]
  }
  index
}

///|
/// Builds and solves the same sparse Laplace system used by QuantLib.
pub fn LaplaceInterpolation::new(
  y : (Array[Int32]) -> Double raise @base.QlError,
  x : ArrayView[Array[Double]],
  rel_tol? : Double,
  max_iter_multiplier? : Int32,
) -> LaplaceInterpolation raise @base.QlError {
  let grids = x.to_owned().map(grid => grid.copy())
  let included = Array::make(grids.length(), false)
  let dimensions = Array(capacity=grids.length())
  let mut number_included = 0
  for d, grid in grids {
    included[d] = grid.length() > 1
    if included[d] {
      dimensions.push(grid.length())
      number_included += 1
    }
  }
  let strides = Array::make(number_included, 0)
  let mut size = 1
  for d in 0..<number_included {
    strides[d] = size
    size *= dimensions[d]
  }
  let tolerance = rel_tol.unwrap_or(1.0e-6)
  let iteration_multiplier = max_iter_multiplier.unwrap_or(10)
  let solution = @linear_algebra.QlArray::new(size)
  if number_included == 0 {
    return { y, x: grids, included, strides, number_included, solution, }
  }

  let matrix = @linear_algebra.SparseMatrix::new(size, size)
  let rhs = @linear_algebra.QlArray::new(size)
  let initial = @linear_algebra.QlArray::new(size)
  let mut guess = 0.0
  for row in 0..<size {
    let projected = laplace_decode(row, dimensions, strides)
    let full = Array::make(grids.length(), 0)
    let mut included_index = 0
    for d in 0..<grids.length() {
      if included[d] {
        full[d] = projected[included_index]
        included_index += 1
      }
    }
    let value = y(full)
    if !@base.is_null(value) {
      matrix.set(row, row, 1.0)
      rhs[row] = value
      guess = value
      initial[row] = guess
    } else {
      let mut corner = true
      let corner_h = Array::make(number_included, 0.0)
      let corner_neighbours = projected.copy()
      for d in 0..<number_included {
        if projected[d] == 0 {
          corner_h[d] = grids[find_included_grid(included, d)].at(1) -
            grids[find_included_grid(included, d)].at(0)
          corner_neighbours[d] = 1
        } else if projected[d] == dimensions[d] - 1 {
          let grid = grids[find_included_grid(included, d)]
          corner_h[d] = grid[grid.length() - 1] - grid[grid.length() - 2]
          corner_neighbours[d] = dimensions[d] - 2
        } else {
          corner = false
        }
      }
      if corner {
        let mut total_h = 0.0
        for h in corner_h {
          total_h += h
        }
        for direction in 0..<number_included {
          let mut weight = 0.0
          for d in 0..<number_included {
            if d != direction {
              weight += corner_h[d]
            }
          }
          if number_included == 1 {
            weight = 1.0
          } else {
            weight /= total_h
          }
          let column = row +
            (corner_neighbours[direction] - projected[direction]) *
            strides[direction]
          matrix.set(row, column, -weight)
        }
        matrix.set(row, row, 1.0)
      } else {
        let mut diagonal = 0.0
        for d in 0..<number_included {
          let coordinate = projected[d]
          if coordinate > 0 && coordinate + 1 < dimensions[d] {
            let grid = grids[find_included_grid(included, d)]
            let hm = grid[coordinate] - grid[coordinate - 1]
            let hp = grid[coordinate + 1] - grid[coordinate]
            let lower = projected.copy()
            let upper = projected.copy()
            lower[d] -= 1
            upper[d] += 1
            matrix.set(
              row,
              laplace_index(lower, strides),
              2.0 / (hm * (hm + hp)),
            )
            diagonal -= 2.0 / (hm * hp)
            matrix.set(
              row,
              laplace_index(upper, strides),
              2.0 / (hp * (hm + hp)),
            )
          }
        }
        matrix.set(row, row, diagonal)
      }
      initial[row] = guess
    }
  }
  let solver = @linear_algebra.BiCGstab::new(
    x => @linear_algebra.prod(matrix, x),
    iteration_multiplier * size,
    tolerance,
  )
  let solved = @base.ql_wrap(() => solver.solve(rhs, x0=initial).x())
  { y, x: grids, included, strides, number_included, solution: solved, }
}

///|
fn find_included_grid(included : Array[Bool], dimension : Int32) -> Int32 {
  let mut found = 0
  let mut index = 0
  for d in 0..<included.length() {
    if included[d] {
      if index == dimension {
        found = d
      }
      index += 1
    }
  }
  found
}

///|
/// Returns the interpolation result at full-grid coordinates.
pub fn LaplaceInterpolation::call(
  self : LaplaceInterpolation,
  coordinates : ArrayView[Int32],
) -> Double raise @base.QlError {
  @base.ql_require(
    coordinates.length() == self.x.length(),
    "LaplaceInterpolation::operator(): expected {self.x.length()} coordinates, got {coordinates.length()}",
  )
  if self.number_included == 0 {
    let value = (self.y)(coordinates.to_owned())
    return if @base.is_null(value) { 0.0 } else { value }
  }
  let projected = Array(capacity=self.number_included)
  for d in 0..<self.included.length() {
    if self.included[d] {
      @base.ql_require(
        coordinates[d] >= 0 && coordinates[d] < self.x[d].length(),
        "coordinate out of range",
      )
      projected.push(coordinates[d])
    }
  }
  self.solution[laplace_index(projected, self.strides)]
}

///|
/// Fills missing entries in a matrix using Laplace interpolation.
pub fn laplace_interpolation(
  matrix : @linear_algebra.Matrix,
  x? : ArrayView[Double],
  y? : ArrayView[Double],
  rel_tol? : Double,
  max_iter_multiplier? : Int32,
) -> Unit raise @base.QlError {
  let rows = matrix.rows()
  let columns = matrix.columns()
  let y_grid = match y {
    Some(values) if !values.is_empty() => values.to_owned()
    _ => Array::makei(rows, i => i.to_double())
  }
  let x_grid = match x {
    Some(values) if !values.is_empty() => values.to_owned()
    _ => Array::makei(columns, j => j.to_double())
  }
  @base.ql_require(
    y_grid.length() == rows,
    "y grid length must match matrix rows",
  )
  @base.ql_require(
    x_grid.length() == columns,
    "x grid length must match matrix columns",
  )
  let interpolation = LaplaceInterpolation::new(
    coordinates => matrix[(coordinates[0], coordinates[1])],
    [y_grid, x_grid],
    rel_tol?,
    max_iter_multiplier?,
  )
  for i in 0..<rows {
    for j in 0..<columns {
      if @base.is_null(matrix[(i, j)]) {
        matrix[(i, j)] = interpolation.call([i, j])
      }
    }
  }
}

///|
/// C++ spelling retained for source compatibility.
pub fn laplaceInterpolation(
  matrix : @linear_algebra.Matrix,
  x? : ArrayView[Double],
  y? : ArrayView[Double],
  rel_tol? : Double,
  max_iter_multiplier? : Int32,
) -> Unit raise @base.QlError {
  laplace_interpolation(matrix, x?, y?, rel_tol?, max_iter_multiplier?)
}
