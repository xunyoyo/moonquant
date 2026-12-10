///|
test "Loss orders and compares by time" {
  let first = @credit.Loss::new(time=1.0, amount=5.0)
  let same_time = @credit.Loss::new(time=1.0, amount=9.0)
  let second = @credit.Loss::new(time=2.0, amount=0.0)
  assert_true(first == same_time)
  assert_true(first != second)
  assert_true(first < second)
  assert_true(second > first)
}
