// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmbermudanstepcondition.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmbermudanstepcondition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen

///|
/// Applies exercise values on the exact Bermudan exercise times.
pub struct FdmBermudanStepCondition {
  priv exercise_times : Array[Double]
  priv mesher : &@grid.FdmMesher
  priv calculator : &FdmInnerValueCalculator
}

///|
pub fn FdmBermudanStepCondition::new(
  exercise_dates : ArrayView[@time.Date],
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
  mesher : &@grid.FdmMesher,
  calculator : &FdmInnerValueCalculator,
) -> FdmBermudanStepCondition raise @base.QlError {
  let exercise_times = exercise_dates.map(date => {
    day_counter.year_fraction(reference_date, date)
  })
  { exercise_times, mesher, calculator, }
}

///|
pub fn FdmBermudanStepCondition::exerciseTimes(
  self : FdmBermudanStepCondition,
) -> Array[Double] {
  self.exercise_times.copy()
}

///|
pub fn FdmBermudanStepCondition::applyTo(
  self : FdmBermudanStepCondition,
  values : @linear_algebra.QlArray,
  time : Double,
) -> Unit raise {
  if !self.exercise_times.contains(time) {
    return
  }
  let layout = @grid.FdmMesher::layout(self.mesher)
  @base.ql_require(
    layout.size() == values.length(),
    "inconsistent array dimensions",
  )
  let iter = layout.begin()
  for _ in 0..<layout.size() {
    let value = FdmInnerValueCalculator::innerValue(self.calculator, iter, time)
    let index = @grid.FdmLinearOpIterator::index(iter)
    if value > values[index] {
      values[index] = value
    }
    @grid.FdmLinearOpIterator::next(iter)
  }
}

///|
pub fn FdmBermudanStepCondition::as_step_condition(
  self : FdmBermudanStepCondition,
) -> @legacy.StepCondition[@linear_algebra.QlArray] {
  @legacy.StepCondition::new(fn(state, time) raise { self.applyTo(state, time) })
}
