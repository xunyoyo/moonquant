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

///|
priv struct TaggedEuropeanExercise {
  base : @valuation.ExerciseBase
}

///|
impl @valuation.Exercise for TaggedEuropeanExercise with fn base(self) {
  self.base
}

///|
test "exercise conversions recognize the concrete exercise types" {
  let expiry = @time.Date::new(2027, 6, 30)
  let american : &@valuation.Exercise = @valuation.AmericanExercise::new(
    expiry,
    expiry,
    payoff_at_expiry=true,
  )
  let bermudan : &@valuation.Exercise = @valuation.BermudanExercise::new(
    [expiry],
    payoff_at_expiry=false,
  )
  let early_instance : &@valuation.Exercise = @valuation.EarlyExerciseInstance::new(
    @valuation.American,
    [expiry],
  )
  let european : &@valuation.Exercise = @valuation.EuropeanExercise::new(expiry)
  let rebated : &@valuation.Exercise = @valuation.RebatedExercise::new(american)
  let base : &@valuation.Exercise = @valuation.ExerciseInstance::new(
    @valuation.European,
  )
  let custom : &@valuation.Exercise = TaggedEuropeanExercise::{
    base: @valuation.ExerciseBase::new(@valuation.European, [expiry]),
  }

  for exercise in [american, bermudan, early_instance] {
    assert_true(exercise.as_early_exercise() is Some(_))
    assert_true(exercise.as_european_exercise() is None)
  }
  assert_true(american.as_early_exercise().unwrap().payoff_at_expiry())
  assert_false(bermudan.as_early_exercise().unwrap().payoff_at_expiry())
  assert_true(european.as_early_exercise() is None)
  assert_eq(
    @valuation.Exercise::last_date(european.as_european_exercise().unwrap()),
    expiry,
  )
  assert_true(custom.type_() == @valuation.European)
  for exercise in [rebated, base, custom] {
    assert_true(exercise.as_early_exercise() is None)
    assert_true(exercise.as_european_exercise() is None)
  }
}
