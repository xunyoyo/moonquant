// Ported from QuantLib v1.44 ql/math/optimization/method.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2001, 2002, 2003 Nicolas Di Césaré
// Copyright (C) 2007 François du Vignaud

///|
priv struct EvaluateInitialValue {}

///|
impl @optimization.OptimizationMethod for EvaluateInitialValue with fn minimize(
  _,
  problem,
  _,
) {
  problem.reset()
  problem.set_function_value(problem.value(problem.current_value()))
  @optimization.Type::StationaryPoint
}

///|
test "OptimizationMethod minimizes a concrete Problem through the trait object" {
  let optimizer : &@optimization.OptimizationMethod = EvaluateInitialValue::{ }
  let problem = @optimization.Problem::new(
    @optimization.SimpleCostFunction::new(x => x),
    @optimization.NoConstraint::new(),
    initial_value=@linear_algebra.QlArray::new(1, fill=1.0),
  )
  let criteria = @optimization.EndCriteria::new(10, 2, 1.0e-8, 1.0e-8, 1.0e-8)
  assert_true(optimizer.minimize(problem, criteria) is StationaryPoint)
  assert_eq(problem.function_value(), 1.0)
  assert_eq(problem.function_evaluation(), 1)
}
