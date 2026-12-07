// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdm2dimsolver.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdm2dimsolver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen

///|
/// Two-dimensional finite-difference solver with bicubic interpolation.
pub struct Fdm2DimSolver {
  priv lazy_state : @observe.LazyObjectBase
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : FdmSchemeDesc
  priv op : &@grid.FdmLinearOpComposite
  priv theta_condition : @models.FdmSnapshotCondition
  priv conditions : @models.FdmStepConditionComposite
  priv x : Array[Double]
  priv y : Array[Double]
  priv initial_values : @linear_algebra.QlArray
  priv mut result_values : @linear_algebra.Matrix
  priv mut interpolation : @interpolations.BicubicSpline?
}

///|
pub fn Fdm2DimSolver::new(
  solver_desc : @models.FdmSolverDesc,
  scheme_desc : FdmSchemeDesc,
  op : &@grid.FdmLinearOpComposite,
) -> Fdm2DimSolver raise {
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
  let dimensions = layout.dim()
  let initial_values = @linear_algebra.QlArray::new(layout.size())
  let x = Array::new(capacity=dimensions[0])
  let y = Array::new(capacity=dimensions[1])
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    let index = iter.index()
    let coordinates = iter.coordinates()
    initial_values[index] = @models.FdmInnerValueCalculator::avgInnerValue(
      solver_desc.calculator,
      iter,
      solver_desc.maturity,
    )
    if coordinates[1] == 0 {
      x.push(@grid.FdmMesher::location(solver_desc.mesher, iter, 0))
    }
    if coordinates[0] == 0 {
      y.push(@grid.FdmMesher::location(solver_desc.mesher, iter, 1))
    }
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
    y,
    initial_values,
    result_values: @linear_algebra.Matrix::new(dimensions[1], dimensions[0]),
    interpolation: None,
  }
}

///|
fn Fdm2DimSolver::calculate(self : Fdm2DimSolver) -> Unit raise {
  @observe.LazyObjectBehavior::calculate(self)
}

///|
fn Fdm2DimSolver::perform_calculations(self : Fdm2DimSolver) -> Unit raise {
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
  let dimensions = @grid.FdmMesher::layout(self.solver_desc.mesher).dim()
  self.result_values = @linear_algebra.Matrix::from_iter(
    dimensions[1],
    dimensions[0],
    rhs.iter(),
  )
  self.interpolation = Some(
    @interpolations.BicubicSpline::new(self.x, self.y, self.result_values),
  )
}

///|
pub fn Fdm2DimSolver::interpolateAt(
  self : Fdm2DimSolver,
  x : Double,
  y : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.interpolation {
    Some(interpolation) => interpolation.value(x, y)
    None => @base.ql_fail("Fdm2DimSolver interpolation was not calculated")
  }
}

///|
pub fn Fdm2DimSolver::derivativeX(
  self : Fdm2DimSolver,
  x : Double,
  y : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.interpolation {
    Some(interpolation) => interpolation.derivativeX(x, y)
    None => @base.ql_fail("Fdm2DimSolver interpolation was not calculated")
  }
}

///|
pub fn Fdm2DimSolver::derivativeY(
  self : Fdm2DimSolver,
  x : Double,
  y : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.interpolation {
    Some(interpolation) => interpolation.derivativeY(x, y)
    None => @base.ql_fail("Fdm2DimSolver interpolation was not calculated")
  }
}

///|
pub fn Fdm2DimSolver::derivativeXX(
  self : Fdm2DimSolver,
  x : Double,
  y : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.interpolation {
    Some(interpolation) => interpolation.secondDerivativeX(x, y)
    None => @base.ql_fail("Fdm2DimSolver interpolation was not calculated")
  }
}

///|
pub fn Fdm2DimSolver::derivativeYY(
  self : Fdm2DimSolver,
  x : Double,
  y : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.interpolation {
    Some(interpolation) => interpolation.secondDerivativeY(x, y)
    None => @base.ql_fail("Fdm2DimSolver interpolation was not calculated")
  }
}

///|
pub fn Fdm2DimSolver::derivativeXY(
  self : Fdm2DimSolver,
  x : Double,
  y : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.interpolation {
    Some(interpolation) => interpolation.derivativeXY(x, y)
    None => @base.ql_fail("Fdm2DimSolver interpolation was not calculated")
  }
}

///|
pub fn Fdm2DimSolver::thetaAt(
  self : Fdm2DimSolver,
  x : Double,
  y : Double,
) -> Double raise {
  if self.conditions.stoppingTimes()[0] == 0.0 {
    return @base.null()
  }
  @observe.LazyObjectBehavior::calculate(self)
  let dimensions = @grid.FdmMesher::layout(self.solver_desc.mesher).dim()
  let theta_values = @linear_algebra.Matrix::from_iter(
    dimensions[1],
    dimensions[0],
    self.theta_condition.get_values().iter(),
  )
  let theta_interpolation = @interpolations.BicubicSpline::new(
    self.x,
    self.y,
    theta_values,
  )
  (theta_interpolation.value(x, y) - self.interpolateAt(x, y)) /
  self.theta_condition.get_time()
}

///|
pub impl @observe.Observable for Fdm2DimSolver with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for Fdm2DimSolver with fn base(self) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for Fdm2DimSolver with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}
