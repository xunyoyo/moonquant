///|
test "TRBDF2 keeps values unchanged for a zero operator" {
  let operator = @tridiagonal.TridiagonalOperator::new(size=4) catch {
    error => fail(error.message())
  }
  let scheme = @legacy.TRBDF2::new(operator, []) catch {
    error => fail(error.message())
  }
  let values = @linear_algebra.QlArray::new(4, fill=2.0, increment=1.0)
  scheme.set_step(0.25) catch {
    error => fail(error.message())
  }
  scheme.step(values, 1.0) catch {
    _ => fail("TRBDF2 step failed")
  }

  assert_true((values[0] - 2.0).abs() <= 1.0e-12)
  assert_true((values[1] - 3.0).abs() <= 1.0e-12)
  assert_true((values[2] - 4.0).abs() <= 1.0e-12)
  assert_true((values[3] - 5.0).abs() <= 1.0e-12)
}
