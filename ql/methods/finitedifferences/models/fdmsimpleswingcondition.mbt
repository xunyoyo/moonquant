// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmsimpleswingcondition.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmsimpleswingcondition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010, 2014 Klaus Spanderen

///|
/// Applies a swing exercise condition on configured exercise times.
pub struct FdmSimpleSwingCondition {
  priv exercise_times : Array[Double]
  priv mesher : &@grid.FdmMesher
  priv calculator : &FdmInnerValueCalculator
  priv swing_direction : Int32
  priv min_exercises : Int32
}

///|
pub fn FdmSimpleSwingCondition::new(
  exercise_times : Array[Double],
  mesher : &@grid.FdmMesher,
  calculator : &FdmInnerValueCalculator,
  swing_direction : Int32,
  min_exercises~ : Int32 = 0,
) -> FdmSimpleSwingCondition {
  {
    exercise_times: exercise_times.copy(),
    mesher,
    calculator,
    swing_direction,
    min_exercises,
  }
}

///|
pub fn FdmSimpleSwingCondition::applyTo(
  self : FdmSimpleSwingCondition,
  values : @linear_algebra.QlArray,
  time : Double,
) -> Unit raise {
  guard self.exercise_times.search(time) is Some(first_exercise) else { return }
  let layout = self.mesher.layout()
  let dimensions = layout.dim()
  let max_exercise_value = dimensions[self.swing_direction] - 1
  let remaining_exercises = self.exercise_times.length() - first_exercise
  @base.ql_require(
    layout.size() == values.length(),
    "inconsistent array dimensions",
  )
  let before = values.copy()
  let result = before.copy()
  let iter = layout.begin()
  for _ in 0..<layout.size() {
    let coordinates = iter.coordinates()
    let exercises_used = coordinates[self.swing_direction]
    if exercises_used < max_exercise_value {
      let cashflow = FdmInnerValueCalculator::innerValue(
        self.calculator,
        iter,
        time,
      )
      let current = before[iter.index()]
      let next_index = layout.neighbourhood(iter, self.swing_direction, 1)
      let value_plus_one = before[next_index] + cashflow
      if current < value_plus_one ||
        exercises_used + remaining_exercises <= self.min_exercises {
        result[iter.index()] = value_plus_one
      }
    }
    iter.next()
  }
  for index in 0..<values.length() {
    values[index] = result[index]
  }
}

///|
pub fn FdmSimpleSwingCondition::as_step_condition(
  self : FdmSimpleSwingCondition,
) -> @legacy.StepCondition[@linear_algebra.QlArray] {
  @legacy.StepCondition::new(fn(state, time) raise { self.applyTo(state, time) })
}
