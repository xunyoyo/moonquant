///|
test "exercise trait preserves early expiry payoff flag" {
  let expiry = @time.Date::new(2027, 6, 30)
  let pay_at_expiry = @valuation.AmericanExercise::new(
    expiry,
    expiry,
    payoff_at_expiry=true,
  )
  let pay_at_exercise = @valuation.AmericanExercise::new(
    expiry,
    expiry,
    payoff_at_expiry=false,
  )
  let first : &@valuation.EarlyExercise = pay_at_expiry
  let second : &@valuation.EarlyExercise = pay_at_exercise
  assert_true(first.payoff_at_expiry())
  assert_false(second.payoff_at_expiry())
  assert_eq(@valuation.Exercise::last_date(first), expiry)
  assert_eq(@valuation.Exercise::last_date(second), expiry)
}

///|
test "early exercise trait accepts American and Bermudan exercises" {
  let expiry = @time.Date::new(2027, 6, 30)
  let american = @valuation.AmericanExercise::new(
    expiry,
    expiry,
    payoff_at_expiry=true,
  )
  let bermudan = @valuation.BermudanExercise::new(
    [expiry],
    payoff_at_expiry=false,
  )
  let american_early : &@valuation.EarlyExercise = american
  let bermudan_early : &@valuation.EarlyExercise = bermudan
  assert_true(american_early.payoff_at_expiry())
  assert_false(bermudan_early.payoff_at_expiry())
  assert_eq(@valuation.Exercise::last_date(american_early), expiry)
  assert_eq(@valuation.Exercise::last_date(bermudan_early), expiry)
}
