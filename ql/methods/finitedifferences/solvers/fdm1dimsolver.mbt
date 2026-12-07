// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdm1dimsolver.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdm1dimsolver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// One-dimensional finite-difference solver with cubic interpolation.
pub struct Fdm1DimSolver {
  priv lazy_state : @observe.LazyObjectBase
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : FdmSchemeDesc
  priv op : &@grid.FdmLinearOpComposite
  priv theta_condition : @models.FdmSnapshotCondition
  priv conditions : @models.FdmStepConditionComposite
  priv x : Array[Double]
  priv initial_values : @linear_algebra.QlArray
  priv mut result_values : @linear_algebra.QlArray
  priv mut interpolation : @interpolations.Interpolation?
}

///|
pub fn Fdm1DimSolver::new(
  solver_desc : @models.FdmSolverDesc,
  scheme_desc : FdmSchemeDesc,
  op : &@grid.FdmLinearOpComposite,
) -> Fdm1DimSolver raise {
  let solver_desc = @models.FdmSolverDesc::new(
    solver_desc.mesher,
    solver_desc.bc_set.copy(),
    solver_desc.condition,
    solver_desc.calculator,
    solver_desc.maturity,
    solver_desc.time_steps,
    solver_desc.damping_steps,
  )
  let stopping_times = solver_desc.condition.stoppingTimes()
  let first_time = if stopping_times.is_empty() {
    solver_desc.maturity
  } else {
    stopping_times[0]
  }
  let theta_time = 0.99 *
    (if first_time < 1.0 / 365.0 { first_time } else { 1.0 / 365.0 })
  let theta_condition = @models.FdmSnapshotCondition::new(theta_time)
  let conditions = @models.FdmStepConditionComposite::joinConditions(
    theta_condition,
    solver_desc.condition,
  )
  let layout = @grid.FdmMesher::layout(solver_desc.mesher)
  let initial_values = @linear_algebra.QlArray::new(layout.size())
  let x = Array::new(capacity=layout.size())
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    let index = iter.index()
    initial_values[index] = @models.FdmInnerValueCalculator::avgInnerValue(
      solver_desc.calculator,
      iter,
      solver_desc.maturity,
    )
    x.push(@grid.FdmMesher::location(solver_desc.mesher, iter, 0))
    iter.next()
  }
  {
    lazy_state: @observe.LazyObjectBase::new(),
    solver_desc,
    scheme_desc,
    op,
    theta_condition,
    conditions,
    x,
    result_values: @linear_algebra.QlArray::new(layout.size()),
    initial_values,
    interpolation: None,
  }
}

///|
fn Fdm1DimSolver::calculate(self : Fdm1DimSolver) -> Unit raise {
  @observe.LazyObjectBehavior::calculate(self)
}

///|
fn Fdm1DimSolver::perform_calculations(self : Fdm1DimSolver) -> Unit raise {
  let rhs = self.initial_values.copy()
  FdmBackwardSolver::new(
    self.op,
    self.solver_desc.bc_set,
    self.scheme_desc,
    condition=self.conditions,
  ).rollback(
    Ref::new(rhs),
    self.solver_desc.maturity,
    0.0,
    self.solver_desc.time_steps,
    self.solver_desc.damping_steps,
  )
  self.result_values = rhs
  self.interpolation = Some(
    @interpolations.MonotonicCubicNaturalSpline::new(
      self.x,
      Array::from_iter(rhs.iter()),
    ),
  )
}

///|
pub fn Fdm1DimSolver::interpolateAt(
  self : Fdm1DimSolver,
  x : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.interpolation {
    Some(interpolation) => interpolation.call(x)
    None => @base.ql_fail("Fdm1DimSolver interpolation was not calculated")
  }
}

///|
pub fn Fdm1DimSolver::derivativeX(
  self : Fdm1DimSolver,
  x : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.interpolation {
    Some(interpolation) => interpolation.derivative(x)
    None => @base.ql_fail("Fdm1DimSolver interpolation was not calculated")
  }
}

///|
pub fn Fdm1DimSolver::derivativeXX(
  self : Fdm1DimSolver,
  x : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.interpolation {
    Some(interpolation) => interpolation.second_derivative(x)
    None => @base.ql_fail("Fdm1DimSolver interpolation was not calculated")
  }
}

///|
pub fn Fdm1DimSolver::thetaAt(self : Fdm1DimSolver, x : Double) -> Double raise {
  if self.conditions.stoppingTimes()[0] == 0.0 {
    return @base.null()
  }
  @observe.LazyObjectBehavior::calculate(self)
  let theta_values = self.theta_condition.get_values()
  let theta_interpolation = @interpolations.MonotonicCubicNaturalSpline::new(
    self.x,
    Array::from_iter(theta_values.iter()),
  )
  (theta_interpolation.call(x) - self.interpolateAt(x)) /
  self.theta_condition.get_time()
}

///|
pub impl @observe.Observable for Fdm1DimSolver with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for Fdm1DimSolver with fn base(self) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for Fdm1DimSolver with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}
