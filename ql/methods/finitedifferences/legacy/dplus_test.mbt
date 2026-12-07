// Ported from QuantLib v1.44 ql/methods/finitedifferences/dplus.hpp.

///|
fn check_dplus_array(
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
test "dplus builds the expected tridiagonal coefficients" {
  let op = dplus(4, 0.5) catch { _ => fail("dplus construction failed") }
  assert_true(
    check_dplus_array(
      op.lower_diagonal(),
      @linear_algebra.QlArray::from_iter([0.0, 0.0, -2.0].iter()),
    ),
  )
  assert_true(
    check_dplus_array(
      op.diagonal(),
      @linear_algebra.QlArray::from_iter([-2.0, -2.0, -2.0, 2.0].iter()),
    ),
  )
  assert_true(
    check_dplus_array(
      op.upper_diagonal(),
      @linear_algebra.QlArray::from_iter([2.0, 2.0, 2.0].iter()),
    ),
  )
}

///|
test "dplus propagates invalid grid size" {
  let result = Ok(dplus(1, 0.5)) catch { error => Err(error) }
  assert_true(result is Err(@base.QlError::Requirement(_)))
}
