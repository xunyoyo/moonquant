// Ported from QuantLib v1.44 ql/methods/finitedifferences/dminus.hpp.

///|
fn check_dminus_array(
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
test "dminus builds the expected tridiagonal coefficients" {
  let op = dminus(4, 0.5) catch { _ => fail("dminus construction failed") }
  assert_true(
    check_dminus_array(
      op.lower_diagonal(),
      @linear_algebra.QlArray::from_iter([-2.0, -2.0, -2.0].iter()),
    ),
  )
  assert_true(
    check_dminus_array(
      op.diagonal(),
      @linear_algebra.QlArray::from_iter([-2.0, 2.0, 2.0, 2.0].iter()),
    ),
  )
  assert_true(
    check_dminus_array(
      op.upper_diagonal(),
      @linear_algebra.QlArray::from_iter([2.0, 0.0, 0.0].iter()),
    ),
  )
}

///|
test "dminus propagates invalid grid size" {
  let result = Ok(dminus(1, 0.5)) catch { error => Err(error) }
  assert_true(result is Err(@base.QlError::Requirement(_)))
}
