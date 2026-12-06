// Ported from QuantLib v1.44 ql/termstructures/volatility/sabr.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Mario Pucci
// Copyright (C) 2006 StatPro Italia srl
// Copyright (C) 2015 Peter Caspers
// Copyright (C) 2019 Klaus Spanderen

///|
test "SABR alpha polynomial selects the smallest positive root" {
  let cubic = smallest_positive_root(1.0, -2.0, -5.0, 6.0)
  assert_true((cubic - 1.0).abs() < 1.0e-13)
  let quadratic = smallest_positive_root(0.0, 1.0, -1.0e12, 1.0)
  assert_true((quadratic - 1.0e-12).abs() < 1.0e-25)
  assert_eq(smallest_positive_root(1.0, 0.0, -3.0, 2.0), 1.0)
  assert_eq(smallest_positive_root(1.0, -2.0, -3.0, 0.0), 3.0)
  assert_eq(smallest_positive_root(1.0, 0.0, 1.0, -2.0), 1.0)
  let no_root = smallest_positive_root(1.0, 0.0, 1.0, 2.0) catch { _ => 0.0 }
  assert_eq(no_root, 0.0)
}

///|
test "SABR guess keeps the expansion alpha when no root is positive" {
  let result = sabr_guess(
    @core_math.exp(-0.1),
    -0.2,
    1.0,
    -0.3,
    @core_math.exp(0.1),
    -0.2,
    1.0,
    0.0,
    0.5,
    0.0,
    ShiftedLognormal,
  )
  assert_true((result[0] - -0.3).abs() < 1.0e-13)
  assert_eq(result[1], 0.5)
  assert_true((result[2] - 0.15).abs() < 1.0e-13)
  assert_eq(result[3], -1.0)
}

///|
test "SABR guess preserves the smallest positive root near beta one" {
  let result = sabr_guess(
    0.035,
    0.30,
    0.04,
    0.20,
    0.045,
    0.15,
    0.04,
    0.5,
    0.9999,
    0.0,
    ShiftedLognormal,
  )
  let alpha = result[0]
  assert_true((alpha - 0.19285138216899012).abs() < 1.0e-12)
  // Coefficients from equation (33) for the smile above.
  let residual = (
      (2.0846749634009586e-10 * alpha - 0.14416324582024637) * alpha +
      1.0645363301131712
    ) *
    alpha -
    0.19993563284355262
  assert_true(residual.abs() < 1.0e-12)
}
