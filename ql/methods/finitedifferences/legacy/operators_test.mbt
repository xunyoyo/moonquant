// Ported from QuantLib v1.44 test-suite/operators.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2011 Ferdinando Ametrano

///|
test "operators.cpp::testTridiagonal" {
  let n = 8
  let op = @tridiagonal.TridiagonalOperator::new(size=n)
  op.set_first_row(1.0, 2.0)
  op.set_mid_rows(0.0, 2.0, 0.0)
  op.set_last_row(2.0, 1.0)
  let original = @linear_algebra.QlArray::new(n, fill=1.0)
  let intermediate = op.apply_to(original)

  let final_in_place = intermediate.copy()
  op.solve_for_into(final_in_place, final_in_place)
  for i = 0; i < n; i = i + 1 {
    assert_true(final_in_place[i] == original[i])
  }

  let temp = intermediate.copy()
  let final_separate = @linear_algebra.QlArray::new(n)
  op.solve_for_into(temp, final_separate)
  for i = 0; i < n; i = i + 1 {
    assert_true(temp[i] == intermediate[i])
    assert_true(final_separate[i] == original[i])
  }

  let solved = op.solve_for(temp)
  for i = 0; i < n; i = i + 1 {
    assert_true(temp[i] == intermediate[i])
    assert_true(solved[i] == original[i])
  }

  let tolerance = 1.0e-9
  let sor = op.sor(temp, tolerance)
  let mut error = 0.0
  for i = 0; i < n; i = i + 1 {
    let delta = sor[i] - original[i]
    error = error + delta * delta
    assert_true(temp[i] == intermediate[i])
  }
  assert_true(error <= tolerance)
}

///|
// Trapezoidal norm from the QuantLib operator test's utilities.hpp.
fn operator_test_norm(values : @linear_algebra.QlArray, h : Double) -> Double {
  let squares = values * values
  let mut sum = 0.0
  for square in squares.iter() {
    sum = sum + square
  }
  (h * (sum - 0.5 * squares.front() - 0.5 * squares.back())).sqrt()
}

///|
test "operators.cpp::testConsistency" {
  let average = 0.0
  let sigma = 1.0
  let normal = @distributions.NormalDistribution::new(average~, sigma~) catch {
    _ => fail("normal distribution construction failed")
  }
  let cumulative = @distributions.CumulativeNormalDistribution::new(
    average~,
    sigma~,
  ) catch {
    _ => fail("cumulative normal construction failed")
  }
  let x_min = average - 4.0 * sigma
  let x_max = average + 4.0 * sigma
  let n = 10001
  let h = (x_max - x_min) / (n - 1).to_double()
  let x = @linear_algebra.QlArray::new(n)
  let y = @linear_algebra.QlArray::new(n)
  let yi = @linear_algebra.QlArray::new(n)
  let yd = @linear_algebra.QlArray::new(n)
  for i = 0; i < n; i = i + 1 {
    x[i] = x_min + h * i.to_double()
    y[i] = normal.evaluate(x[i])
    yi[i] = cumulative.evaluate(x[i])
    yd[i] = normal.derivative(x[i])
  }

  let first = @legacy.dzero(n, h) catch { error => fail(error.message()) }
  let second = @legacy.dplusdminus(n, h) catch {
    error => fail(error.message())
  }
  let first_result = first.apply_to(yi)
  let first_error = operator_test_norm(y - first_result, h)
  assert_true(first_error <= 1.0e-6)

  let second_result = second.apply_to(yi)
  let second_error = operator_test_norm(yd - second_result, h)
  assert_true(second_error <= 1.0e-4)
}
