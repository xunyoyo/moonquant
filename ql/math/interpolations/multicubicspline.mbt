// Ported from QuantLib v1.44 `ql/math/interpolations/multicubicspline.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Roman Gitlin

///|
/// Runtime-dimensional grid. D0046 replaces QuantLib's compile-time dimension.
pub type SplineGrid = Array[Array[Double]]

///|
/// A row-major N-dimensional table. The first dimension varies slowest.
pub struct DataTable {
  priv shape : Array[Int32]
  priv values : Array[Double]
}

///|
pub fn DataTable::new(grid : SplineGrid) -> DataTable raise @base.QlError {
  let shape = grid.map(points => points.length())
  let size = for length in shape; product = 1 {
    @base.ql_require(
      length > 0 && product <= @base.QL_MAX_INTEGER / length,
      "Invalid or oversized data-table shape",
    )
    continue product * length
  } nobreak {
    product
  }
  { shape, values: Array::make(size, 0.0), }
}

///|
pub fn DataTable::shape(self : DataTable) -> Array[Int32] {
  self.shape.copy()
}

///|
pub fn DataTable::get(
  self : DataTable,
  index : Array[Int32],
) -> Double raise @base.QlError {
  self.values[data_table_offset(self.shape, index)]
}

///|
pub fn DataTable::set(
  self : DataTable,
  index : Array[Int32],
  value : Double,
) -> Unit raise @base.QlError {
  self.values[data_table_offset(self.shape, index)] = value
}

///|
fn data_table_offset(
  shape : Array[Int32],
  index : Array[Int32],
) -> Int32 raise @base.QlError {
  @base.ql_require(
    index.length() == shape.length(),
    "Data-table index has wrong dimension",
  )
  for axis = 0, offset = 0; axis < shape.length(); {
    let coordinate = index[axis]
    @base.ql_require(
      coordinate >= 0 && coordinate < shape[axis],
      "Data-table index is out of bounds",
    )
    continue axis + 1, offset * shape[axis] + coordinate
  } nobreak {
    offset
  }
}

///|
priv struct SplineIncrements {
  widths : FixedArray[Double]
  diagonals : FixedArray[Double]
}

///|
priv struct SplineSegment {
  lower : Int32
  a : Double
  b : Double
  a2 : Double
  b2 : Double
}

///|
priv enum SplinePosition {
  Segment(SplineSegment)
  UpperEndpoint
}

///|
/// Natural cubic interpolation with runtime dimensions, as approved in D0046.
pub struct MultiCubicSpline {
  priv grid : SplineGrid
  priv strides : FixedArray[Int32]
  priv y : DataTable
  priv second_derivatives : FixedArray[Double]
  priv allows_extrapolation : FixedArray[Bool]
  priv mut increments : FixedArray[SplineIncrements]
  priv mut positions : FixedArray[SplinePosition]?
}

///|
/// `ae` follows the approved D0046 constructor mapping. Grid and data are held
/// by reference to preserve QuantLib's observable shared-update behavior.
pub fn MultiCubicSpline::new(
  grid : SplineGrid,
  y : DataTable,
  ae~ : Array[Bool] = [],
) -> MultiCubicSpline raise @base.QlError {
  let dimensions = grid.length()
  @base.ql_require(
    dimensions > 0,
    "The spline grid must have at least one dimension",
  )
  @base.ql_require(
    y.shape.length() == dimensions,
    "Spline values must match the grid shape",
  )
  for axis in 0..<dimensions {
    @base.ql_require(
      y.shape[axis] == grid[axis].length(),
      "Spline values must match the grid shape",
    )
  }
  @base.ql_require(
    ae.is_empty() || ae.length() == dimensions,
    "Extrapolation flags must match the number of dimensions",
  )
  let increments = grid_increments(grid)
  let strides = FixedArray::make(dimensions, 1)
  let total_size = for axis = dimensions - 1, stride = 1; axis >= 0; {
    strides[axis] = stride
    continue axis - 1, stride * grid[axis].length()
  } nobreak {
    stride
  }
  let y2 = FixedArray::make(total_size, 0.0)
  let last_axis = dimensions - 1
  let line_length = grid[last_axis].length()
  let work = FixedArray::make(line_length, 0.0)
  let initial_values = FixedArray::makei(total_size, i => y.values[i])
  for line in 0..<(total_size / line_length) {
    base_cubic_spline(
      increments[last_axis],
      initial_values,
      y2,
      line * line_length,
      work,
    )
  }
  {
    grid,
    strides,
    y,
    second_derivatives: y2,
    allows_extrapolation: FixedArray::makei(dimensions, axis => {
      !ae.is_empty() && ae[axis]
    }),
    increments,
    positions: None,
  }
}

///|
pub fn MultiCubicSpline::dimensions(self : MultiCubicSpline) -> Int32 {
  self.grid.length()
}

///|
/// Refreshes cached interval coefficients from the caller-owned grid.
pub fn MultiCubicSpline::set_shared_increments(
  self : MultiCubicSpline,
) -> Unit raise @base.QlError {
  self.increments = grid_increments(self.grid)
}

///|
fn grid_increments(
  grid : SplineGrid,
) -> FixedArray[SplineIncrements] raise @base.QlError {
  FixedArray::makei(grid.length(), axis => {
    let points = grid[axis]
    let intervals = points.length() - 1
    @base.ql_require(
      intervals >= 3,
      "Dimension \{axis} : not enough points for interpolation",
    )
    let widths = FixedArray::make(intervals, 0.0)
    let diagonals = FixedArray::make(intervals - 1, 0.0)
    for k in 0..<intervals {
      let width = points[k + 1] - points[k]
      @base.ql_require(width > 0.0, "Dimension \{axis} : invalid data")
      widths[k] = width
      if k > 0 {
        diagonals[k - 1] = 2.0 * (points[k + 1] - points[k - 1])
      }
    }
    { widths, diagonals, }
  })
}

///|
fn base_cubic_spline(
  increments : SplineIncrements,
  values : FixedArray[Double],
  second : FixedArray[Double],
  offset : Int32,
  work : FixedArray[Double],
) -> Unit {
  let { widths, diagonals, } = increments
  let last = widths.length()
  let first_slope = (values[offset + 1] - values[offset]) / widths[0]
  let second_slope = (values[offset + 2] - values[offset + 1]) / widths[1]
  second[offset + 1] = -widths[1] / diagonals[0]
  work[1] = 6.0 * (second_slope - first_slope) / diagonals[0]
  for k in 2..<last; previous_slope = second_slope {
    let slope = (values[offset + k + 1] - values[offset + k]) / widths[k]
    let rhs = (previous_slope - slope) * 6.0
    let denominator = -second[offset + k - 1] * widths[k - 1] - diagonals[k - 1]
    second[offset + k] = widths[k] / denominator
    work[k] = (rhs + widths[k - 1] * work[k - 1]) / denominator
    continue slope
  }
  second[offset] = 0.0
  second[offset + last] = 0.0
  for k = last - 1; k > 0; k = k - 1 {
    second[offset + k] = second[offset + k] * second[offset + k + 1] + work[k]
  }
}

///|
fn spline_position(
  points : Array[Double],
  coordinate : Double,
  axis : Int32,
  allows_extrapolation : Bool,
  previous : SplinePosition?,
) -> SplinePosition raise @base.QlError {
  @base.ql_require(
    !coordinate.is_nan(),
    "Dimension \{axis} : invalid coordinate",
  )
  let last = points.length() - 1
  if coordinate < points[0] || coordinate >= points[last] {
    @base.ql_require(
      allows_extrapolation,
      "Dimension \{axis}: extrapolation is not allowed.",
    )
    if coordinate < points[0] {
      return Segment({ lower: 0, a: 1.0, b: 0.0, a2: 0.0, b2: 0.0, })
    }
    return UpperEndpoint
  }
  let lower = match previous {
    Some(Segment(segment)) if points[segment.lower] <= coordinate &&
      coordinate < points[segment.lower + 1] => segment.lower
    _ =>
      for low = 0, high = last; high - low > 1; {
        let middle = low + (high - low) / 2
        if coordinate < points[middle] {
          continue low, middle
        }
        continue middle, high
      } nobreak {
        low
      }
  }
  let h = points[lower + 1] - points[lower]
  let a = (points[lower + 1] - coordinate) / h
  let b = (coordinate - points[lower]) / h
  Segment({
    lower,
    a,
    b,
    a2: (a * a * a - a) * h * h / 6.0,
    b2: (b * b * b - b) * h * h / 6.0,
  })
}

///|
fn MultiCubicSpline::select_positions(
  self : MultiCubicSpline,
  point : Array[Double],
) -> FixedArray[SplinePosition] raise @base.QlError {
  let dimensions = self.dimensions()
  @base.ql_require(
    point.length() == dimensions,
    "Point must match the number of dimensions",
  )
  let previous = self.positions
  let positions = FixedArray::makei(dimensions, axis => {
    spline_position(
      self.grid[axis],
      point[axis],
      axis,
      self.allows_extrapolation[axis],
      previous.map(positions => positions[axis]),
    )
  })
  self.positions = Some(positions)
  positions
}

///|
pub fn MultiCubicSpline::set_shared_coefficients(
  self : MultiCubicSpline,
  point : Array[Double],
) -> Unit raise @base.QlError {
  ignore(self.select_positions(point))
}

///|
fn base_cubic_splint(
  position : SplinePosition,
  values : FixedArray[Double],
  second : FixedArray[Double],
  offset : Int32,
  length : Int32,
) -> Double {
  match position {
    UpperEndpoint => values[offset + length - 1]
    Segment({ lower, a, b, a2, b2, }) => {
      let left = offset + lower
      let right = left + 1
      a * values[left] +
      b * values[right] +
      a2 * second[left] +
      b2 * second[right]
    }
  }
}

///|
priv struct SplineWork {
  values : FixedArray[Double]
  second : FixedArray[Double]
  solve : FixedArray[Double]
}

///|
fn MultiCubicSpline::evaluate_axis(
  self : MultiCubicSpline,
  values_source : FixedArray[Double],
  positions : FixedArray[SplinePosition],
  work : FixedArray[SplineWork],
  axis : Int32,
  offset : Int32,
) -> Double {
  let length = self.grid[axis].length()
  if axis == work.length() {
    return base_cubic_splint(
      positions[axis],
      values_source,
      self.second_derivatives,
      offset,
      length,
    )
  }
  let { values, second, solve, } = work[axis]
  let stride = self.strides[axis]
  for i in 0..<length {
    values[i] = self.evaluate_axis(
      values_source,
      positions,
      work,
      axis + 1,
      offset + i * stride,
    )
  }
  base_cubic_spline(self.increments[axis], values, second, 0, solve)
  base_cubic_splint(positions[axis], values, second, 0, length)
}

///|
pub fn MultiCubicSpline::call(
  self : MultiCubicSpline,
  x : Array[Double],
) -> Double raise @base.QlError {
  let positions = self.select_positions(x)
  let values = FixedArray::makei(self.y.values.length(), i => self.y.values[i])
  let work = FixedArray::makei(self.dimensions() - 1, axis => {
    let length = self.grid[axis].length()
    {
      values: FixedArray::make(length, 0.0),
      second: FixedArray::make(length, 0.0),
      solve: FixedArray::make(length, 0.0),
    }
  })
  self.evaluate_axis(values, positions, work, 0, 0)
}
