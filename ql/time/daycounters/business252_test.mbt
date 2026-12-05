///|
test "Business252 propagates the empty calendar error through DayCounter" {
  let business = @daycounters.Business252::new(calendar=@time.Calendar::new())
  let counter = business.to_day_counter()
  let valid = @daycounters.Business252::new().to_day_counter()
  assert_false(counter.empty())
  assert_eq(valid.name(), "Business/252(Brazil)")
  let name = Ok(counter.name()) catch { error => Err(error) }
  let equal = Ok(valid.equal(counter)) catch { error => Err(error) }
  let not_equal = Ok(counter.not_equal(valid)) catch { error => Err(error) }
  assert_true(
    name is Err(@base.QlError::Failure("no calendar implementation provided")),
  )
  assert_true(
    equal is Err(@base.QlError::Failure("no calendar implementation provided")),
  )
  assert_true(
    not_equal
    is Err(@base.QlError::Failure("no calendar implementation provided")),
  )
}
