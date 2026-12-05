///|
test "rebated exercise defaults to a NullCalendar" {
  let exercise_date = @time.Date::new(2026, 12, 4)
  let expected_payment_date = @time.Date::new(2026, 12, 5)
  let european = @valuation.EuropeanExercise::new(exercise_date)
  let european_exercise : &@valuation.Exercise = european
  let scalar_rebate = @valuation.RebatedExercise::new(
    european_exercise,
    rebate=1.0,
    rebate_settlement_days=1,
  )
  assert_eq(scalar_rebate.rebate_payment_date(0), expected_payment_date)

  let bermudan = @valuation.BermudanExercise::new([exercise_date])
  let bermudan_exercise : &@valuation.Exercise = bermudan
  let vector_rebate = @valuation.RebatedExercise::with_rebates(
    bermudan_exercise,
    [1.0],
    rebate_settlement_days=1,
  )
  assert_eq(vector_rebate.rebate_payment_date(0), expected_payment_date)
}
