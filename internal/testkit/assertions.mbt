// Relative comparison adapted from Boost.Test `boost/test/tools/floating_point_comparison.hpp`.
// Copyright Gennadiy Rozental 2001.
// Distributed under the Boost Software License, Version 1.0. See THIRD_PARTY_NOTICES.md.

///|
/// Compares both relative differences, as in Boost's strong comparison.
pub fn assert_close_fraction(
  actual : Double,
  expected : Double,
  fraction : Double,
) -> Unit raise {
  let difference = (actual - expected).abs()
  assert_true(
    actual.is_finite() &&
    expected.is_finite() &&
    fraction.is_finite() &&
    fraction >= 0.0 &&
    relative_difference(difference, actual.abs()) <= fraction &&
    relative_difference(difference, expected.abs()) <= fraction,
    msg="expected \{actual} and \{expected} to be within a fraction of \{fraction}",
  )
}

///|
fn relative_difference(difference : Double, magnitude : Double) -> Double {
  let smallest_normal = 2.2250738585072014e-308
  let largest_finite = 1.7976931348623157e308
  if magnitude < 1.0 && difference > magnitude * largest_finite {
    largest_finite
  } else if difference <= smallest_normal ||
    (magnitude > 1.0 && difference < magnitude * smallest_normal) {
    0.0
  } else {
    difference / magnitude
  }
}

///|
/// Applies the percentage tolerance accepted by QL_CHECK_CLOSE.
pub fn assert_close_percent(
  actual : Double,
  expected : Double,
  percent : Double,
) -> Unit raise {
  assert_close_fraction(actual, expected, percent * 0.01)
}

///|
/// Compares an output against a reference with explicit absolute and relative tolerances.
pub fn assert_golden(
  actual : Double,
  expected : Double,
  atol~ : Double,
  rtol~ : Double,
) -> Unit raise {
  assert_true(
    actual.is_finite() &&
    expected.is_finite() &&
    atol.is_finite() &&
    rtol.is_finite() &&
    atol >= 0.0 &&
    rtol >= 0.0 &&
    (actual - expected).abs() <= atol + rtol * expected.abs(),
    msg="expected \{actual} to match \{expected} within atol \{atol} and rtol \{rtol}",
  )
}
