// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmamericanstepcondition.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmamericanstepcondition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008, 2009 Klaus Spanderen

///|
/// Applies early exercise values on an American exercise time interval.
pub struct FdmAmericanStepCondition {
  priv mesher : &@grid.FdmMesher
  priv calculator : &FdmInnerValueCalculator
  priv exercise_start : Double
}

///|
pub fn FdmAmericanStepCondition::new(
  mesher : &@grid.FdmMesher,
  calculator : &FdmInnerValueCalculator,
  exercise_start~ : Double = 0.0,
) -> FdmAmericanStepCondition {
  { mesher, calculator, exercise_start, }
}

///|
pub fn FdmAmericanStepCondition::applyTo(
  self : FdmAmericanStepCondition,
  values : @linear_algebra.QlArray,
  time : Double,
) -> Unit raise {
  if time < self.exercise_start {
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
pub fn FdmAmericanStepCondition::as_step_condition(
  self : FdmAmericanStepCondition,
) -> @legacy.StepCondition[@linear_algebra.QlArray] {
  @legacy.StepCondition::new(fn(state, time) raise { self.applyTo(state, time) })
}
