// Ported from QuantLib v1.44 `ql/experimental/math/piecewisefunction.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Peter Caspers

///|
/// Evaluates a right-continuous piecewise constant function over sorted knots.
/// At a knot, the function selects the interval after all equal knots.
/// With no knots, it returns `values[0]`. Extra values are ignored, and the
/// final value extends across any remaining intervals.
/// Panics if `values` is empty.
pub fn[Key : Compare, Value] piecewise_function(
  knots : ArrayView[Key],
  values : ArrayView[Value],
  x : Key,
) -> Value {
  for first = 0, last = knots.length(); first < last; {
    let middle = first + (last - first) / 2
    if x < knots[middle] {
      continue first, middle
    } else {
      continue middle + 1, last
    }
  } nobreak {
    values[Int32::min(first, values.length() - 1)]
  }
}
