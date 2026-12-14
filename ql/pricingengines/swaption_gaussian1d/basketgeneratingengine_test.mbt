///|
test "Exercise dynamically exposes only rebated exercise values" {
  let expiry = @time.Date::new(2026, 6, 8)
  let prior = expiry.sub_days(1)
  let european = @valuation.EuropeanExercise::new(expiry)
  let bermudan = @valuation.BermudanExercise::new([prior, expiry])
  let american = @valuation.AmericanExercise::new(prior, expiry)
  let plain : Array[&@valuation.Exercise] = [european, bermudan, american]
  for exercise in plain {
    assert_true(exercise.as_rebated_exercise() is None)
  }
  let rebated : &@valuation.Exercise = @valuation.RebatedExercise::with_rebates(
    bermudan,
    [1.0, 2.0],
    rebate_settlement_days=3,
  )
  guard rebated.as_rebated_exercise() is Some(rebate) else {
    fail("expected to recover the rebated exercise")
  }
  assert_eq(rebate.rebate(1), 2.0)
  assert_eq(rebate.rebate_payment_date(1), expiry.add_days(3))
}
