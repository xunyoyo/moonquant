// Ported from QuantLib v1.44 ql/math/comparison.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004, 2005, 2007 StatPro Italia srl

///|
const COMPARISON_EPSILON : Double = 2.22044604925031308085e-16

///|
/// Requires the difference to be within the tolerance relative to both inputs.
pub fn close(x : Double, y : Double, n~ : Int32 = 42) -> Bool {
  if x == y {
    return true
  }
  let difference = (x - y).abs()
  let tolerance = n.to_double() * COMPARISON_EPSILON
  if x == 0.0 || y == 0.0 {
    return difference < tolerance * tolerance
  }
  difference <= tolerance * x.abs() && difference <= tolerance * y.abs()
}

///|
/// Allows the difference to be within the tolerance relative to either input.
pub fn close_enough(x : Double, y : Double, n~ : Int32 = 42) -> Bool {
  if x == y {
    return true
  }
  let difference = (x - y).abs()
  let tolerance = n.to_double() * COMPARISON_EPSILON
  if x == 0.0 || y == 0.0 {
    return difference < tolerance * tolerance
  }
  difference <= tolerance * x.abs() || difference <= tolerance * y.abs()
}
