// Ported from QuantLib v1.44 test-suite/linearleastsquaresregression.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Klaus Spanderen
// Copyright (C) 2010 Slava Mazur

///|
test "linearleastsquaresregression.cpp::test1dLinearRegression" {
  let x = [2.4, 1.8, 2.5, 3.0, 2.1, 1.2, 2.0, 2.7, 3.6]
  let y = [7.8, 5.5, 8.0, 9.0, 6.5, 4.0, 6.3, 8.4, 10.2]
  let tolerance = 0.0002
  let expected_coefficients = [0.9448, 2.6853]
  let expected_errors = [0.3654, 0.1487]

  let fit = @linear_algebra.LinearRegression::new(x, y)
  let copied_container_fit = @linear_algebra.LinearRegression::new(
    x.copy(),
    y.copy(),
  )
  for index in 0..<2 {
    assert_true(
      (fit.standardErrors()[index] - expected_errors[index]).abs() <= tolerance,
    )
    assert_true(
      (fit.coefficients()[index] - expected_coefficients[index]).abs() <=
      tolerance,
    )
    assert_true(
      (copied_container_fit.standardErrors()[index] - expected_errors[index]).abs() <=
      tolerance,
    )
    assert_true(
      (copied_container_fit.coefficients()[index] - expected_coefficients[index]).abs() <=
      tolerance,
    )
  }
}

///|
test "linearleastsquaresregression.cpp::testMultiDimRegression" {
  let nr = 100000
  let dims = 4
  let tolerance = 0.01
  let rng = @randomnumbers.pseudo_random().make_sequence_generator(
    1,
    seed=1234UL,
  )
  let basis : Array[(Array[Double]) -> Double raise] = [
    _ => 1.0,
    sample => sample[0],
    sample => sample[1],
    sample => sample[2],
    sample => sample[3],
  ]
  let coefficients = Array::make(basis.length(), 0.0)
  for index in 0..<basis.length() {
    coefficients[index] = rng.next_sequence().value[0]
  }

  let x : Array[Array[Double]] = []
  let y : Array[Double] = []
  for _ in 0..<nr {
    let sample = Array::make(dims, 0.0)
    for index in 0..<dims {
      sample[index] = rng.next_sequence().value[0]
    }
    let mut value = 0.0
    for index in 0..<basis.length() {
      value = value + coefficients[index] * basis[index](sample)
    }
    value = value + rng.next_sequence().value[0]
    x.push(sample)
    y.push(value)
  }

  let fit = @linear_algebra.LinearRegression::from_basis(x, y, basis)
  for index in 0..<basis.length() {
    assert_true(fit.standardErrors()[index] <= tolerance)
    assert_true(
      (fit.coefficients()[index] - coefficients[index]).abs() <= 3.0 * tolerance,
    )
  }

  let automatic_fit = @linear_algebra.LinearRegression::new(x, y)
  for index in 0..<automatic_fit.dim() {
    assert_true(automatic_fit.standardErrors()[index] <= tolerance)
    assert_true(
      (automatic_fit.coefficients()[index] - coefficients[index]).abs() <=
      3.0 * tolerance,
    )
  }
}

///|
test "linearleastsquaresregression.cpp::testRegression" {
  let tolerance = 0.05
  let nr = 100000
  let rng = @randomnumbers.pseudo_random().make_sequence_generator(
    1,
    seed=1234UL,
  )
  let basis : Array[(Double) -> Double raise] = [
    _ => 1.0,
    value => value,
    value => value * value,
    value => @core_math.sin(value),
  ]
  let duplicate_basis = basis.copy()
  duplicate_basis.push(value => value * value)

  for _ in 0..<3 {
    let coefficients = Array::make(4, 0.0)
    for index in 0..<4 {
      coefficients[index] = rng.next_sequence().value[0]
    }
    let x : Array[Double] = []
    let y : Array[Double] = []
    for _ in 0..<nr {
      let sample = rng.next_sequence().value[0]
      let value = coefficients[0] * basis[0](sample) +
        coefficients[1] * basis[1](sample) +
        coefficients[2] * basis[2](sample) +
        coefficients[3] * basis[3](sample) +
        rng.next_sequence().value[0]
      x.push(sample)
      y.push(value)
    }

    let fit = @linear_algebra.LinearRegression::from_basis(x, y, basis)
    for index in 0..<basis.length() {
      let standard_error = fit.standardErrors()[index]
      assert_true(standard_error <= tolerance)
      assert_true(
        (fit.coefficients()[index] - coefficients[index]).abs() <=
        3.0 * standard_error,
      )
    }

    let duplicate_fit = @linear_algebra.LinearRegression::from_basis(
      x, y, duplicate_basis,
    )
    let combined_coefficients = [
      duplicate_fit.coefficients()[0],
      duplicate_fit.coefficients()[1],
      duplicate_fit.coefficients()[2] + duplicate_fit.coefficients()[4],
      duplicate_fit.coefficients()[3],
    ]
    let combined_errors = [
      duplicate_fit.standardErrors()[0],
      duplicate_fit.standardErrors()[1],
      (duplicate_fit.standardErrors()[2] * duplicate_fit.standardErrors()[2] +
      duplicate_fit.standardErrors()[4] * duplicate_fit.standardErrors()[4]).sqrt(),
      duplicate_fit.standardErrors()[3],
    ]
    for index in 0..<basis.length() {
      assert_true(
        (combined_coefficients[index] - coefficients[index]).abs() <=
        3.0 * combined_errors[index],
      )
    }
  }
}
