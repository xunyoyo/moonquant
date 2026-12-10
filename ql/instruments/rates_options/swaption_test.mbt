///|
test "swaption settlement type and method consistency" {
  Settlement::checkTypeAndMethodConsistency(Physical, PhysicalOTC)
  Settlement::checkTypeAndMethodConsistency(Physical, PhysicalCleared)
  Settlement::checkTypeAndMethodConsistency(Cash, CollateralizedCashPrice)
  Settlement::checkTypeAndMethodConsistency(Cash, ParYieldCurve)

  let invalid_physical = Ok(
    Settlement::checkTypeAndMethodConsistency(Physical, ParYieldCurve),
  ) catch {
    error => Err(error)
  }
  assert_true(invalid_physical is Err(@base.QlError::Requirement(_)))

  let invalid_cash = Ok(
    Settlement::checkTypeAndMethodConsistency(Cash, PhysicalOTC),
  ) catch {
    error => Err(error)
  }
  assert_true(invalid_cash is Err(@base.QlError::Requirement(_)))
}
