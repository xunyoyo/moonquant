// Ported from QuantLib v1.44 ql/timegrid.hpp.
// Ported from QuantLib v1.44 ql/timegrid.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2005, 2006 StatPro Italia srl

///|
/// Discrete time grid with mandatory dates and optional regular subdivisions.
pub struct TimeGrid {
  priv times : Array[Double]
  priv dts : Array[Double]
  priv mandatory_times : Array[Double]
}

///|
/// Creates the empty grid corresponding to QuantLib's default constructor.
pub fn TimeGrid::default() -> TimeGrid {
  { times: [], dts: [], mandatory_times: [], }
}

///|
pub impl Default for TimeGrid with fn default() {
  TimeGrid::default()
}

///|
/// Creates a regularly spaced grid from zero to `end` with `steps` intervals.
pub fn TimeGrid::new(
  end : Double,
  steps : Int32,
) -> TimeGrid raise @base.QlError {
  @base.ql_require(end > 0.0, "negative times not allowed")
  let dt = end / steps.to_double()
  let times = Array::make(steps + 1, 0.0)
  for i in 0..<=steps {
    times[i] = dt * i.to_double()
  }
  { times, dts: Array::make(steps, dt), mandatory_times: [end], }
}

///|
/// Creates a grid containing the supplied mandatory times without subdivisions.
pub fn TimeGrid::from_iter(
  times : Iter[Double],
) -> TimeGrid raise @base.QlError {
  let mandatory_times = normalize_mandatory_times(times)
  let grid_times = Array(capacity=mandatory_times.length() + 1)
  if mandatory_times[0] > 0.0 {
    grid_times.push(0.0)
  }
  for time in mandatory_times {
    grid_times.push(time)
  }
  { times: grid_times, dts: adjacent_differences(grid_times), mandatory_times, }
}

///|
/// Creates a grid containing the mandatory times and regular subdivisions.
/// A step count of zero chooses the smallest positive adjacent mandatory interval.
pub fn TimeGrid::from_iter_with_steps(
  times : Iter[Double],
  steps : Int32,
) -> TimeGrid raise @base.QlError {
  let mandatory_times = normalize_mandatory_times(times)
  let last = mandatory_times[mandatory_times.length() - 1]
  let dt_max = if steps == 0 {
    let differences = Array::make(mandatory_times.length(), 0.0)
    differences[0] = mandatory_times[0]
    for i in 1..<mandatory_times.length() {
      differences[i] = mandatory_times[i] - mandatory_times[i - 1]
    }
    let first_is_zero = differences[0] == 0.0
    let start = if first_is_zero { 1 } else { 0 }
    @base.ql_require(
      start < differences.length(),
      "not enough distinct points in time grid",
    )
    let mut minimum = differences[start]
    for i in (start + 1)..<differences.length() {
      if differences[i] < minimum {
        minimum = differences[i]
      }
    }
    minimum
  } else {
    @base.ql_require(steps > 0, "steps must be non-negative")
    last / steps.to_double()
  }

  let grid_times = [0.0]
  let mut period_begin = 0.0
  for period_end in mandatory_times {
    if period_end != 0.0 {
      let ratio = (period_end - period_begin) / dt_max
      let rounded_steps = (ratio + 0.5).to_int()
      let number_steps = if rounded_steps < 1 { 1 } else { rounded_steps }
      let dt = (period_end - period_begin) / number_steps.to_double()
      for n in 1..<=number_steps {
        grid_times.push(period_begin + n.to_double() * dt)
      }
    }
    period_begin = period_end
  }
  { times: grid_times, dts: adjacent_differences(grid_times), mandatory_times, }
}

///|
/// Returns the exact grid index for a time, or raises when no node matches.
pub fn TimeGrid::index(
  self : TimeGrid,
  time : Double,
) -> Int32 raise @base.QlError {
  let i = self.closest_index(time)
  if @math.close_enough(time, self.times[i]) {
    i
  } else if time < self.front() {
    @base.ql_fail(
      "using inadequate time grid: all nodes are later than the required time t = \{time} (earliest node is t1 = \{self.front()})",
    )
  } else if time > self.back() {
    @base.ql_fail(
      "using inadequate time grid: all nodes are earlier than the required time t = \{time} (latest node is t1 = \{self.back()})",
    )
  } else {
    let j = if time > self.times[i] { i } else { i - 1 }
    let k = if time > self.times[i] { i + 1 } else { i }
    @base.ql_fail(
      "using inadequate time grid: the nodes closest to the required time t = \{time} are t1 = \{self.times[j]} and t2 = \{self.times[k]}",
    )
  }
}

///|
/// Returns the index of the grid node nearest to `time`, breaking ties downwards.
pub fn TimeGrid::closest_index(self : TimeGrid, time : Double) -> Int32 {
  let mut low = 0
  let mut high = self.times.length()
  while low < high {
    let middle = low + (high - low) / 2
    if self.times[middle] < time {
      low = middle + 1
    } else {
      high = middle
    }
  }
  if low == 0 {
    0
  } else if low == self.times.length() {
    self.size() - 1
  } else {
    let upper_distance = self.times[low] - time
    let lower_distance = time - self.times[low - 1]
    if upper_distance < lower_distance {
      low
    } else {
      low - 1
    }
  }
}

///|
/// Returns the grid time nearest to `time`.
pub fn TimeGrid::closest_time(self : TimeGrid, time : Double) -> Double {
  self.times[self.closest_index(time)]
}

///|
/// Returns a copy of the mandatory times. This follows the approved const-reference
/// mapping in K0033 and prevents callers from mutating the grid's internal state.
pub fn TimeGrid::mandatory_times(self : TimeGrid) -> Array[Double] {
  self.mandatory_times.copy()
}

///|
/// Returns the interval length following the given node.
pub fn TimeGrid::dt(self : TimeGrid, index : Int32) -> Double {
  self.dts[index]
}

///|
/// Returns the grid value at the given index, raising a catchable error on bounds failure.
pub fn TimeGrid::at(
  self : TimeGrid,
  index : Int32,
) -> Double raise @base.QlError {
  if index < 0 || index >= self.times.length() {
    @base.ql_fail("time grid index out of range")
  } else {
    self.times[index]
  }
}

///|
/// Reads a grid value with the same unchecked bounds behavior as C++ operator[].
#alias("_[_]")
pub fn TimeGrid::get(self : TimeGrid, index : Int32) -> Double {
  self.times[index]
}

///|
/// Returns the number of grid nodes.
pub fn TimeGrid::size(self : TimeGrid) -> Int32 {
  self.times.length()
}

///|
/// Reports whether the grid has no nodes.
pub fn TimeGrid::empty(self : TimeGrid) -> Bool {
  self.times.is_empty()
}

///|
/// Iterates over grid times in increasing order.
pub fn TimeGrid::iter(self : TimeGrid) -> Iter[Double] {
  self.times.iter()
}

///|
/// Iterates over grid times in decreasing order.
pub fn TimeGrid::rev_iter(self : TimeGrid) -> Iter[Double] {
  self.times.rev_iter()
}

///|
/// Returns the first grid time.
pub fn TimeGrid::front(self : TimeGrid) -> Double {
  self.times[0]
}

///|
/// Returns the last grid time.
pub fn TimeGrid::back(self : TimeGrid) -> Double {
  self.times[self.times.length() - 1]
}

///|
/// Sorts and removes adjacent close-enough duplicate times, as in the C++ constructors.
fn normalize_mandatory_times(
  times : Iter[Double],
) -> Array[Double] raise @base.QlError {
  let mandatory_times = times.to_array()
  @base.ql_require(!mandatory_times.is_empty(), "empty time sequence")
  mandatory_times.sort_by((left, right) => {
    if left < right {
      -1
    } else if left > right {
      1
    } else {
      0
    }
  })
  @base.ql_require(mandatory_times[0] >= 0.0, "negative times not allowed")
  let unique_times = Array(capacity=mandatory_times.length())
  for time in mandatory_times {
    if unique_times.is_empty() ||
      !@math.close_enough(unique_times[unique_times.length() - 1], time) {
      unique_times.push(time)
    }
  }
  unique_times
}

///|
/// Builds adjacent differences, matching std::adjacent_difference for non-empty input.
fn adjacent_differences(times : Array[Double]) -> Array[Double] {
  let differences = Array(capacity=times.length())
  for i in 1..<times.length() {
    differences.push(times[i] - times[i - 1])
  }
  differences
}
