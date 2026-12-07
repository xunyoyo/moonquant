///|
priv struct LineSearchQuadratic {}

///|
impl @optimization.CostFunction for LineSearchQuadratic with fn values(_, x) {
  x
}

///|
impl @optimization.CostFunction for LineSearchQuadratic with fn value_and_gradient(
  _,
  gradient,
  x,
) {
  gradient[0] = 2.0 * x[0]
  x[0] * x[0]
}

///|
priv struct ScriptedLineSearch {
  state : @optimization.LineSearchBase
  fail_second_search : Bool
  steps : Array[Double]
}

///|
impl @optimization.LineSearch for ScriptedLineSearch with fn base(self) {
  self.state
}

///|
impl @optimization.LineSearch for ScriptedLineSearch with fn search(
  self,
  problem,
  ec_type,
  _,
  step,
) {
  self.steps.push(step)
  let current = problem.current_value()
  let direction = @optimization.LineSearch::search_direction(self)
  let trial = current.add_checked(direction.mul_scalar(step))
  if self.steps.length() == 1 {
    assert_eq(current[0], 2.0)
    assert_eq(direction[0], -4.0)
    self.state.set_last_x(@linear_algebra.QlArray::new(1, fill=1.0))
    self.state.set_last_function_value(1.0)
    self.state.set_last_gradient(@linear_algebra.QlArray::new(1, fill=2.0))
    self.state.set_last_gradient_norm2(4.0)
  } else {
    assert_eq(current[0], 1.0)
    assert_eq(direction[0], -2.0)
    self.state.set_last_x(trial)
    self.state.set_last_function_value(1.0 + 1.0e-9)
    self.state.set_last_gradient(@linear_algebra.QlArray::new(1, fill=-3.0))
    self.state.set_last_gradient_norm2(9.0)
    if self.fail_second_search {
      self.state.set_succeed(false)
      ec_type.val = MaxIterations
    }
  }
  0.25
}

///|
priv struct LineSearchDescent {
  state : @optimization.LineSearchBasedMethodBase
  gradient_updates : Array[(Double, Double, Double)]
}

///|
impl @optimization.LineSearchBasedMethodHooks for LineSearchDescent with fn base(
  self,
) {
  self.state
}

///|
impl @optimization.LineSearchBasedMethodHooks for LineSearchDescent with fn get_updated_direction(
  self,
  problem,
  old_gradient_norm2,
  old_gradient,
) {
  self.gradient_updates.push(
    (problem.current_value()[0], old_gradient_norm2, old_gradient[0]),
  )
  -self.state.line_search().last_gradient()
}

///|
fn minimize_through_optimization_method(
  optimizer : &@optimization.OptimizationMethod,
  problem : @optimization.Problem,
  end_criteria : @optimization.EndCriteria,
) -> @optimization.Type raise {
  optimizer.minimize(problem, end_criteria)
}

///|
test "LineSearchBasedMethod uses the default Armijo search" {
  let optimizer = LineSearchDescent::{
    state: @optimization.LineSearchBasedMethodBase::new(),
    gradient_updates: [],
  }
  let problem = @optimization.Problem::new(
    LineSearchQuadratic::{ },
    @optimization.NoConstraint::new(),
    initial_value=@linear_algebra.QlArray::new(1),
  )
  let criteria = @optimization.EndCriteria::new(10, 2, 1.0e-8, 1.0e-8, 1.0e-8)
  let result = @optimization.line_search_based_minimize(
    optimizer, problem, criteria,
  )
  assert_true(result is StationaryFunctionValue)
  assert_eq(problem.function_evaluation(), 2)
  assert_eq(problem.gradient_evaluation(), 2)
}

///|
test "LineSearchBasedMethod preserves state on stationary and failed searches" {
  for fail_second_search in [false, true] {
    let search = ScriptedLineSearch::{
      state: @optimization.LineSearchBase::new(),
      fail_second_search,
      steps: [],
    }
    let derived = LineSearchDescent::{
      state: @optimization.LineSearchBasedMethodBase::new(),
      gradient_updates: [],
    }
    derived.state.set_line_search(search)
    let line_search_method = @optimization.line_search_based_method(derived)
    let problem = @optimization.Problem::new(
      LineSearchQuadratic::{ },
      @optimization.NoConstraint::new(),
      initial_value=@linear_algebra.QlArray::new(1, fill=2.0),
    )
    let criteria = @optimization.EndCriteria::new(10, 2, 1.0e-8, 1.0e-8, 1.0e-8)
    ignore(problem.value(problem.current_value()))
    let result = @optimization.OptimizationMethod::minimize(
      line_search_method, problem, criteria,
    )
    assert_eq(search.steps, [1.0, 0.25])
    assert_eq(problem.current_value()[0], 1.0)
    assert_eq(problem.function_evaluation(), 1)
    assert_eq(problem.gradient_evaluation(), 1)
    if fail_second_search {
      assert_true(result is MaxIterations)
      assert_eq(problem.function_value(), 1.0)
      assert_eq(problem.gradient_norm_value(), 4.0)
      assert_eq(derived.gradient_updates, [(2.0, 16.0, 4.0)])
    } else {
      assert_true(result is StationaryFunctionValue)
      assert_eq(problem.function_value(), 1.0 + 1.0e-9)
      assert_eq(problem.gradient_norm_value(), 9.0)
      assert_eq(derived.gradient_updates, [(2.0, 16.0, 4.0), (1.0, 4.0, 2.0)])
      assert_eq(@optimization.LineSearch::search_direction(search)[0], 3.0)
    }
  }
}

///|
test "LineSearchBasedMethod reuses minimize through OptimizationMethod" {
  let derived = LineSearchDescent::{
    state: @optimization.LineSearchBasedMethodBase::new(),
    gradient_updates: [],
  }
  let line_search_method : &@optimization.LineSearchBasedMethod = @optimization.line_search_based_method(
    derived,
  )
  let problem = @optimization.Problem::new(
    LineSearchQuadratic::{ },
    @optimization.NoConstraint::new(),
    initial_value=@linear_algebra.QlArray::new(1),
  )
  let criteria = @optimization.EndCriteria::new(10, 2, 1.0e-8, 1.0e-8, 1.0e-8)
  let result_from_derived_trait = @optimization.OptimizationMethod::minimize(
    line_search_method, problem, criteria,
  )
  assert_true(result_from_derived_trait is StationaryFunctionValue)
  assert_eq(problem.function_evaluation(), 2)
  assert_eq(problem.gradient_evaluation(), 2)
  assert_eq(derived.gradient_updates.length(), 1)
  let result_from_parent_trait = minimize_through_optimization_method(
    line_search_method, problem, criteria,
  )
  assert_true(result_from_parent_trait is StationaryFunctionValue)
  assert_eq(problem.function_evaluation(), 2)
  assert_eq(problem.gradient_evaluation(), 2)
  assert_eq(derived.gradient_updates.length(), 2)
}
