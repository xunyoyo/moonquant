// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmstepconditioncomposite.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmstepconditioncomposite.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Applies a collection of finite-difference step conditions in order.
pub type Conditions = Array[@legacy.StepCondition[@linear_algebra.QlArray]]

///|
pub struct FdmStepConditionComposite {
  priv stopping_times : Array[Double]
  priv conditions_ : Conditions
}

///|
pub fn FdmStepConditionComposite::new(
  stopping_times : ArrayView[Array[Double]],
  conditions : Conditions,
) -> FdmStepConditionComposite {
  let all_stopping_times : Array[Double] = []
  for times in stopping_times {
    all_stopping_times.append(times)
  }
  all_stopping_times.sort()
  let unique_stopping_times = Array::new(capacity=all_stopping_times.length())
  for time in all_stopping_times {
    if unique_stopping_times.is_empty() ||
      unique_stopping_times[unique_stopping_times.length() - 1] != time {
      unique_stopping_times.push(time)
    }
  }
  { stopping_times: unique_stopping_times, conditions_: conditions.copy(), }
}

///|
pub fn FdmStepConditionComposite::applyTo(
  self : FdmStepConditionComposite,
  state : @linear_algebra.QlArray,
  time : Double,
) -> Unit raise {
  for condition in self.conditions_ {
    @legacy.StepCondition::apply_to(condition, state, time)
  }
}

///|
/// Returns a copy of the sorted stopping times.
pub fn FdmStepConditionComposite::stoppingTimes(
  self : FdmStepConditionComposite,
) -> Array[Double] {
  self.stopping_times.copy()
}

///|
/// Returns the step conditions in application order.
pub fn FdmStepConditionComposite::conditions(
  self : FdmStepConditionComposite,
) -> Conditions {
  self.conditions_.copy()
}

///|
pub fn FdmStepConditionComposite::as_step_condition(
  self : FdmStepConditionComposite,
) -> @legacy.StepCondition[@linear_algebra.QlArray] {
  @legacy.StepCondition::new(fn(state, time) raise { self.applyTo(state, time) })
}

///|
pub fn FdmStepConditionComposite::joinConditions(
  snapshot : FdmSnapshotCondition,
  composite : FdmStepConditionComposite,
) -> FdmStepConditionComposite {
  let stopping_times = [composite.stoppingTimes(), [snapshot.get_time()]]
  let conditions = [composite.as_step_condition(), snapshot.as_step_condition()]
  FdmStepConditionComposite::new(stopping_times, conditions)
}

///|
pub fn FdmStepConditionComposite::vanillaComposite(
  cash_flow : ArrayView[&@core.Dividend],
  exercise : &@valuation.Exercise,
  mesher : &@grid.FdmMesher,
  calculator : &FdmInnerValueCalculator,
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
) -> FdmStepConditionComposite raise @base.QlError {
  let stopping_times : Array[Array[Double]] = []
  let step_conditions : Array[@legacy.StepCondition[@linear_algebra.QlArray]] = []

  if !cash_flow.is_empty() {
    let maturity_date = exercise.last_date()
    let dividends = cash_flow.filter(dividend => {
      let date = @core.Dividend::date(dividend)
      date >= reference_date && date <= maturity_date
    })
    let dividend_condition = FdmDividendHandler::new(
      dividends, mesher, reference_date, day_counter, 0,
    )
    step_conditions.push(dividend_condition.as_step_condition())

    let dividend_times = dividend_condition.dividend_times()
    let maturity_time = day_counter.year_fraction(
      reference_date,
      exercise.last_date(),
    )
    for index in 0..<dividend_times.length() {
      dividend_times[index] = dividend_times[index].min(maturity_time)
    }
    stopping_times.push(dividend_times.copy())

    for index in 0..<dividend_times.length() {
      dividend_times[index] = (dividend_times[index] + 1.0e-5).min(
        maturity_time,
      )
    }
    stopping_times.push(dividend_times)
  }

  let exercise_type = exercise.type_()
  @base.ql_require(
    exercise_type == @valuation.ExerciseType::American ||
    exercise_type == @valuation.ExerciseType::European ||
    exercise_type == @valuation.ExerciseType::Bermudan,
    "exercise type is not supported",
  )
  if exercise_type == @valuation.ExerciseType::American {
    let exercise_start = day_counter.year_fraction(
      reference_date,
      exercise.date(0),
    )
    let condition = FdmAmericanStepCondition::new(
      mesher,
      calculator,
      exercise_start~,
    )
    step_conditions.push(condition.as_step_condition())
  } else if exercise_type == @valuation.ExerciseType::Bermudan {
    let condition = FdmBermudanStepCondition::new(
      exercise.dates(),
      reference_date,
      day_counter,
      mesher,
      calculator,
    )
    step_conditions.push(condition.as_step_condition())
    stopping_times.push(condition.exerciseTimes())
  }

  FdmStepConditionComposite::new(stopping_times, step_conditions)
}
