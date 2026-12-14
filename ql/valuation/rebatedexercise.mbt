// Ported from QuantLib v1.44 ql/rebatedexercise.hpp.
// Ported from QuantLib v1.44 ql/rebatedexercise.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Peter Caspers

///|
/// Exercise with a rebate payable after the configured settlement days.
pub struct RebatedExercise {
  priv base : ExerciseBase
  priv rebates : Array[Double]
  priv rebate_settlement_days : Int32
  priv rebate_payment_calendar : @time.Calendar
  priv rebate_payment_convention : @time.BusinessDayConvention
}

///|
fn default_rebate_payment_calendar() -> @time.Calendar {
  let implementation : &@time.CalendarImpl = @time.NullCalendar::new()
  @time.Calendar::new(implementation=Some(implementation))
}

///|
/// Builds an exercise with the same rebate for every exercise date.
pub fn RebatedExercise::new(
  exercise : &Exercise,
  rebate~ : Double = 0.0,
  rebate_settlement_days~ : Int32 = 0,
  rebate_payment_calendar~ : @time.Calendar = default_rebate_payment_calendar(),
  rebate_payment_convention~ : @time.BusinessDayConvention = @time.BusinessDayConvention::Following,
) -> RebatedExercise {
  let base = Exercise::base(exercise)
  let rebates = Array::make(base.dates().length(), rebate)
  {
    base,
    rebates,
    rebate_settlement_days,
    rebate_payment_calendar,
    rebate_payment_convention,
  }
}

///|
/// Builds a Bermudan exercise with one rebate for each exercise date.
pub fn RebatedExercise::with_rebates(
  exercise : &Exercise,
  rebates : ArrayView[Double],
  rebate_settlement_days~ : Int32 = 0,
  rebate_payment_calendar~ : @time.Calendar = default_rebate_payment_calendar(),
  rebate_payment_convention~ : @time.BusinessDayConvention = @time.BusinessDayConvention::Following,
) -> RebatedExercise raise @base.QlError {
  let base = Exercise::base(exercise)
  @base.ql_require(
    base.type_() == ExerciseType::Bermudan,
    "a rebate vector is allowed only for a bermudan style exercise",
  )
  @base.ql_require(
    rebates.length() == base.dates().length(),
    "the number of rebates must be equal to the number of exercise dates",
  )
  {
    base,
    rebates: rebates.to_owned(),
    rebate_settlement_days,
    rebate_payment_calendar,
    rebate_payment_convention,
  }
}

///|
/// Returns the rebate at an exercise-date index.
pub fn RebatedExercise::rebate(
  self : RebatedExercise,
  index : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < self.rebates.length(),
    "rebate index out of range",
  )
  self.rebates[index]
}

///|
/// Returns the payment date for a European or Bermudan exercise date.
pub fn RebatedExercise::rebate_payment_date(
  self : RebatedExercise,
  index : Int32,
) -> @time.Date raise @base.QlError {
  @base.ql_require(
    self.base.type_() == ExerciseType::European ||
    self.base.type_() == ExerciseType::Bermudan,
    "for american style exercises the rebate payment date has to be calculated in the client code",
  )
  let exercise_date = self.base.date_at(index)
  self.rebate_payment_calendar.advance(
    exercise_date,
    self.rebate_settlement_days,
    @time.TimeUnit::Days,
    convention=self.rebate_payment_convention,
  )
}

///|
/// Returns a copy of the rebate values. This follows K0033, since exposing
/// the internal mutable array would allow callers to change this exercise.
pub fn RebatedExercise::rebates(self : RebatedExercise) -> Array[Double] {
  self.rebates.copy()
}

///|
pub impl Exercise for RebatedExercise with fn base(self) {
  self.base
}

///|
impl Exercise with fn as_rebated_exercise(_) {
  None
}

///|
pub impl Exercise for RebatedExercise with fn as_rebated_exercise(self) {
  Some(self)
}
