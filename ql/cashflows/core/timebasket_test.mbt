///|
test "TimeBasket missing-date access inserts a zero entry" {
  let basket = @core.TimeBasket::new()
  let date = @time.Date::new(2024, 7, 1)
  assert_eq(basket[date], 0.0)
  assert_eq(basket.size(), 1)
  assert_true(basket.has_date(date))
}

///|
test "TimeBasket compound updates and operators merge dates" {
  let d1 = @time.Date::new(2024, 7, 1)
  let d2 = @time.Date::new(2024, 8, 1)
  let left = @core.TimeBasket::new(dates=[d1], values=[10.0])
  let right = @core.TimeBasket::new(dates=[d1, d2], values=[3.0, 4.0])

  left.add_assign(right)
  assert_eq(left[d1], 13.0)
  assert_eq(left[d2], 4.0)

  let difference = left - right
  assert_eq(difference[d1], 10.0)
  assert_eq(difference[d2], 0.0)

  let original = @core.TimeBasket::new(dates=[d1], values=[10.0])
  let sum = original + right
  assert_eq(sum[d1], 13.0)
  assert_eq(sum[d2], 4.0)
  let delta = original - right
  assert_eq(delta[d1], 7.0)
  assert_eq(delta[d2], -4.0)
  assert_eq(original[d1], 10.0)

  original.sub_assign(right)
  assert_eq(original[d1], 7.0)
  assert_eq(original[d2], -4.0)
}

///|
test "TimeBasket iterators traverse in ascending and descending order" {
  let early = @time.Date::new(2024, 7, 1)
  let late = @time.Date::new(2024, 8, 1)
  let basket = @core.TimeBasket::new(dates=[late, early], values=[8.0, 7.0])
  assert_eq(basket.iter().collect(), [(early, 7.0), (late, 8.0)])
  assert_eq(basket.rev_iter().collect(), [(late, 8.0), (early, 7.0)])
}
