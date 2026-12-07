// Ported from QuantLib v1.44 ql/models/marketmodels/utilities.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/utilities.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2006 Marco Bianchetti
// Copyright (C) 2006 Mark Joshi

///|
pub fn checkIncreasingTimes(
  times : ArrayView[Double],
) -> Unit raise @base.QlError {
  @base.ql_require(times.length() > 0, "at least one time is required")
  @base.ql_require(
    times[0] > 0.0,
    "first time (\{times[0]}) must be greater than zero",
  )
  for i in 0..<(times.length() - 1) {
    let previous = times[i]
    let next = times[i + 1]
    @base.ql_require(
      next - previous > 0.0,
      "non increasing rate times: times[\{i}]=\{previous}, times[\{i + 1}]=\{next}",
    )
  }
}

///|
pub fn checkIncreasingTimesAndCalculateTaus(
  times : ArrayView[Double],
  taus : Array[Double],
) -> Unit raise @base.QlError {
  @base.ql_require(
    times.length() > 1,
    "at least two times are required, \{times.length()} provided",
  )
  @base.ql_require(
    times[0] > 0.0,
    "first time (\{times[0]}) must be greater than zero",
  )
  if taus.length() != times.length() - 1 {
    taus.clear()
    for _ in 0..<(times.length() - 1) {
      taus.push(0.0)
    }
  }
  for i in 0..<(times.length() - 1) {
    let previous = times[i]
    let next = times[i + 1]
    let tau = next - previous
    @base.ql_require(
      tau > 0.0,
      "non increasing rate times: times[\{i}]=\{previous}, times[\{i + 1}]=\{next}",
    )
    taus[i] = tau
  }
}

///|
pub fn isInSubset(
  set : ArrayView[Double],
  subset : ArrayView[Double],
) -> Array[Bool] raise @base.QlError {
  let result = Array::make(set.length(), false)
  if subset.length() == 0 {
    return result
  }
  @base.ql_require(
    set.length() >= subset.length(),
    "set is required to be larger or equal than subset",
  )
  for i in 0..<set.length() {
    for j in 0..<subset.length() {
      if set[i] < subset[j] {
        break
      }
      if set[i] == subset[j] {
        result[i] = true
        break
      }
    }
  }
  result
}

///|
pub fn mergeTimes(
  times : ArrayView[Array[Double]],
  merged_times : Array[Double],
  is_present : Array[Array[Bool]],
) -> Unit {
  let all_times : Array[Double] = []
  for row in times {
    for t in row {
      all_times.push(t)
    }
  }
  all_times.sort()
  let unique : Array[Double] = []
  for t in all_times {
    if unique.length() == 0 || unique[unique.length() - 1] != t {
      unique.push(t)
    }
  }
  // The C++ implementation appends to mergedTimes without clearing it.
  for t in unique {
    merged_times.push(t)
  }
  is_present.clear()
  for row in times {
    // QuantLib sizes each presence row from the sorted concatenation before compaction.
    let present = Array::make(all_times.length(), false)
    for j in 0..<all_times.length() {
      for t in row {
        if t == all_times[j] {
          present[j] = true
          break
        }
      }
    }
    is_present.push(present)
  }
}
