// Ported from QuantLib v1.44 ql/math/optimization/linesearchbasedmethod.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/linesearchbasedmethod.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2009 Frédéric Degraeve

///|
/// Holds the protected C++ line search (K0016).
pub struct LineSearchBasedMethodBase {
  priv mut line_search : &LineSearch
}

///|
/// Creates the base state, defaulting to an Armijo line search.
pub fn LineSearchBasedMethodBase::new(
  line_search? : &LineSearch,
) -> LineSearchBasedMethodBase raise {
  let line_search = match line_search {
    Some(search) => search
    None => ArmijoLineSearch::new()
  }
  { line_search, }
}

///|
/// Gives derived methods access to the protected C++ member `lineSearch_`.
pub fn LineSearchBasedMethodBase::line_search(
  self : LineSearchBasedMethodBase,
) -> &LineSearch {
  self.line_search
}

///|
/// Replaces the protected C++ member `lineSearch_`.
pub fn LineSearchBasedMethodBase::set_line_search(
  self : LineSearchBasedMethodBase,
  line_search : &LineSearch,
) -> Unit {
  self.line_search = line_search
}

///|
/// Supplies the base state and the protected C++ hook `getUpdatedDirection`
/// (K0016). The hook treats the problem and previous gradient as read-only.
pub(open) trait LineSearchBasedMethodHooks {
  fn base(Self) -> LineSearchBasedMethodBase
  fn get_updated_direction(Self, Problem, Double, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise
}

///|
/// A line-search optimizer that can be passed as an `&OptimizationMethod`.
pub(open) trait LineSearchBasedMethod: OptimizationMethod + LineSearchBasedMethodHooks {
}

///|
priv struct LineSearchBasedMethodAdapter(&LineSearchBasedMethodHooks)

///|
impl LineSearchBasedMethodHooks for LineSearchBasedMethodAdapter with fn base(
  self,
) {
  self.0.base()
}

///|
impl LineSearchBasedMethodHooks for LineSearchBasedMethodAdapter with fn get_updated_direction(
  self,
  problem,
  old_gradient_norm2,
  previous_gradient,
) {
  self.0.get_updated_direction(problem, old_gradient_norm2, previous_gradient)
}

///|
impl OptimizationMethod for LineSearchBasedMethodAdapter with fn minimize(
  self,
  problem,
  end_criteria,
) {
  line_search_based_minimize(self.0, problem, end_criteria)
}

///|
impl LineSearchBasedMethod for LineSearchBasedMethodAdapter

///|
/// Constructs an optimizer whose `minimize` uses the shared line-search
/// algorithm with the supplied base state and direction hook.
pub fn line_search_based_method(
  hooks : &LineSearchBasedMethodHooks,
) -> &LineSearchBasedMethod {
  LineSearchBasedMethodAdapter(hooks)
}

///|
/// Runs the C++ base class's `minimize` with the supplied hooks.
pub fn[T : LineSearchBasedMethodHooks] line_search_based_minimize(
  optimizer : T,
  problem : Problem,
  end_criteria : EndCriteria,
) -> Type raise {
  let function_epsilon = end_criteria.function_epsilon()
  let stationary_iterations = @ref.Ref(
    end_criteria.max_stationary_state_iterations(),
  )
  let ec_type = @ref.Ref(Type::None)
  problem.reset()
  let mut x = problem.current_value()
  let mut iteration = 0
  let base = optimizer.base()
  let initial_direction = @linear_algebra.QlArray::new(x.length())
  base.line_search.base().set_search_direction(initial_direction)
  let mut step = 1.0
  let (initial_value, gradient) = problem.value_and_gradient(x)
  let mut previous_gradient = @linear_algebra.QlArray::from_iter(
    gradient.iter(),
  )
  problem.set_function_value(initial_value)
  problem.set_gradient_norm_value(
    previous_gradient.dot_product(previous_gradient),
  )
  base.line_search.base().set_search_direction(-previous_gradient)

  for ;; {
    if iteration != 0 {
      previous_gradient = base.line_search.last_gradient()
    }
    step = LineSearch::search(
      base.line_search,
      problem,
      ec_type,
      end_criteria,
      step,
    )
    if !base.line_search.succeed() {
      break
    }

    x = base.line_search.last_x()
    let old_value = problem.function_value()
    problem.set_function_value(base.line_search.last_function_value())
    let old_gradient_norm2 = problem.gradient_norm_value()
    problem.set_gradient_norm_value(base.line_search.last_gradient_norm2())
    let direction = optimizer.get_updated_direction(
      problem, old_gradient_norm2, previous_gradient,
    )
    // Preserve the dimension check performed by the C++ direction difference.
    ignore(direction.sub_checked(base.line_search.search_direction()))
    base.line_search.base().set_search_direction(direction)

    let new_value = problem.function_value()
    let relative_change = 2.0 *
      (new_value - old_value).abs() /
      (new_value.abs() + old_value.abs() + @base.QL_EPSILON)
    if relative_change < function_epsilon ||
      end_criteria.check_max_iterations(iteration, ec_type) {
      ignore(
        end_criteria.check_stationary_function_value(
          0.0, 0.0, stationary_iterations, ec_type,
        ),
      )
      ignore(end_criteria.check_max_iterations(iteration, ec_type))
      // QuantLib returns before committing this trial point.
      return ec_type.val
    }
    problem.set_current_value(x)
    iteration += 1
  }
  problem.set_current_value(x)
  ec_type.val
}
