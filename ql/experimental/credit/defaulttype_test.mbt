///|
test "FailureToPay keeps the grace period by value and compares as an atomic event" {
  let grace = @time.Period::new(3, @time.Days)
  let event = @credit.FailureToPay::new(grace)
  grace.mul_assign(2)
  event.grace_period().mul_assign(2)
  assert_eq(event.grace_period().length(), 3)
  assert_eq(event.amount_required(), 1.0e6)
  assert_true(event.contains_default_type(@credit.AtomicDefault::FailureToPay))
  assert_true(
    event.contains_restructuring_type(@credit.Restructuring::AnyRestructuring),
  )
  assert_false(event.is_restructuring())
  assert_true(event == @credit.FailureToPay::new(grace, amount_required=12.0))
  let invalid = Ok(
    @credit.DefaultType::new(default_type=@credit.AtomicDefault::Restructuring),
  ) catch {
    error => Err(error)
  }
  assert_true(
    invalid
    is Err(
      @base.QlError::Requirement("Incoherent credit event type definition."),
    ),
  )
}

///|
test "A DefaultType view retains the original contractual FailureToPay event" {
  let first = @credit.FailureToPay::new(@time.Period::new(3, @time.Days))
  let second = @credit.FailureToPay::new(
    @time.Period::new(7, @time.Days),
    amount_required=2.0e6,
  )
  let plain = @credit.DefaultType::new(
    default_type=@credit.AtomicDefault::FailureToPay,
  )
  let views = [first.as_default_type(), second.as_default_type(), plain]
  assert_true(views[0] == views[1])
  assert_true(views[0] == views[2])
  for index, original in [first, second] {
    guard views[index].as_failure_to_pay() is Some(recovered) else {
      fail("missing contractual event")
    }
    assert_true(physical_equal(recovered, original))
    assert_eq(recovered.grace_period().length(), [3, 7][index])
    assert_eq(recovered.amount_required(), [1.0e6, 2.0e6][index])
  }
  assert_true(views[2].as_failure_to_pay() is None)
}
