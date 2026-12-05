// Ported from QuantLib v1.44 rounding.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 StatPro Italia srl

///|
// Input, precision, closest, up, down, floor, ceiling
let rounding_cases : ReadOnlyArray[
  (Double, Int32, Double, Double, Double, Double, Double),
] = [
  (0.86313513, 5, 0.86314, 0.86314, 0.86313, 0.86314, 0.86313),
  (0.86313, 5, 0.86313, 0.86313, 0.86313, 0.86313, 0.86313),
  (-7.64555346, 1, -7.6, -7.7, -7.6, -7.6, -7.6),
  (0.13961605, 2, 0.14, 0.14, 0.13, 0.14, 0.13),
  (0.14344179, 4, 0.1434, 0.1435, 0.1434, 0.1434, 0.1434),
  (-4.74315016, 2, -4.74, -4.75, -4.74, -4.74, -4.74),
  (-7.82772074, 5, -7.82772, -7.82773, -7.82772, -7.82772, -7.82772),
  (2.74137947, 3, 2.741, 2.742, 2.741, 2.741, 2.741),
  (2.13056714, 1, 2.1, 2.2, 2.1, 2.1, 2.1),
  (-1.06228670, 1, -1.1, -1.1, -1.0, -1.0, -1.1),
  (8.29234094, 4, 8.2923, 8.2924, 8.2923, 8.2923, 8.2923),
  (7.90185598, 2, 7.90, 7.91, 7.90, 7.90, 7.90),
  (-0.26738058, 1, -0.3, -0.3, -0.2, -0.2, -0.3),
  (1.78128713, 1, 1.8, 1.8, 1.7, 1.8, 1.7),
  (4.23537260, 1, 4.2, 4.3, 4.2, 4.2, 4.2),
  (3.64369953, 4, 3.6437, 3.6437, 3.6436, 3.6437, 3.6436),
  (6.34542470, 2, 6.35, 6.35, 6.34, 6.35, 6.34),
  (-0.84754962, 4, -0.8475, -0.8476, -0.8475, -0.8475, -0.8475),
  (4.60998652, 1, 4.6, 4.7, 4.6, 4.6, 4.6),
  (6.28794223, 3, 6.288, 6.288, 6.287, 6.288, 6.287),
  (7.89428221, 2, 7.89, 7.90, 7.89, 7.89, 7.89),
]

///|
fn assert_rounding(
  rounding : @math.Rounding,
  input : Double,
  expected : Double,
) -> Unit raise {
  let calculated = rounding.round(input)
  assert_true(
    @math.close(calculated, expected, n=1),
    msg="rounding \{input} to \{rounding.precision()} places gave \{calculated}, expected \{expected}",
  )
}

///|
test "rounding.cpp::testClosest" {
  for (input, precision, expected, _, _, _, _) in rounding_cases {
    assert_rounding(@math.closest_rounding(precision), input, expected)
  }
}

///|
test "rounding.cpp::testUp" {
  for (input, precision, _, expected, _, _, _) in rounding_cases {
    assert_rounding(@math.up_rounding(precision), input, expected)
  }
}

///|
test "rounding.cpp::testDown" {
  for (input, precision, _, _, expected, _, _) in rounding_cases {
    assert_rounding(@math.down_rounding(precision), input, expected)
  }
}

///|
test "rounding.cpp::testFloor" {
  for (input, precision, _, _, _, expected, _) in rounding_cases {
    assert_rounding(@math.floor_truncation(precision), input, expected)
  }
}

///|
test "rounding.cpp::testCeiling" {
  for (input, precision, _, _, _, _, expected) in rounding_cases {
    assert_rounding(@math.ceiling_truncation(precision), input, expected)
  }
}

///|
test "Rounding defaults depend on whether precision is supplied" {
  let unconfigured = @math.Rounding::new()
  assert_true(unconfigured.rounding_type() is None)
  assert_eq(unconfigured.round(1.236), 1.236)
  let configured = @math.Rounding::new(precision=2)
  assert_true(configured.rounding_type() is Closest)
  assert_eq(configured.precision(), 2)
  assert_eq(configured.rounding_digit(), 5)
  assert_eq(configured.round(1.236), 1.24)
  assert_eq(@math.Rounding::new(precision=0).round(1.5), 2.0)
  assert_eq(@math.Rounding::new(precision=2, type_=None).round(1.236), 1.236)
}
