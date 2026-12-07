// Ported from QuantLib v1.44 ql/methods/finitedifferences/dplusdminus.hpp.

///|
fn check_dplusdminus_array(
  actual : @linear_algebra.QlArray,
  expected : @linear_algebra.QlArray,
) -> Bool {
  if actual.length() != expected.length() {
    return false
  }
  let mut matches = true
  for i = 0; i < actual.length(); i = i + 1 {
    matches = matches && actual[i] == expected[i]
  }
  matches
}

///|
test "dplusdminus builds the expected tridiagonal coefficients" {
  let op = dplusdminus(4, 0.5) catch {
    _ => fail("dplusdminus construction failed")
  }
  assert_true(
    check_dplusdminus_array(
      op.lower_diagonal(),
      @linear_algebra.QlArray::from_iter([4.0, 4.0, 0.0].iter()),
    ),
  )
  assert_true(
    check_dplusdminus_array(
      op.diagonal(),
      @linear_algebra.QlArray::from_iter([0.0, -8.0, -8.0, 0.0].iter()),
    ),
  )
  assert_true(
    check_dplusdminus_array(
      op.upper_diagonal(),
      @linear_algebra.QlArray::from_iter([0.0, 4.0, 4.0].iter()),
    ),
  )
}

///|
test "dplusdminus propagates invalid grid size" {
  let result = Ok(dplusdminus(1, 0.5)) catch { error => Err(error) }
  assert_true(result is Err(@base.QlError::Requirement(_)))
}
