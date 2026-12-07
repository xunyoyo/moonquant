// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmndimsolver.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Runtime-dimensional finite-difference solver.
pub struct FdmNdimSolver {
  priv lazy_state : @observe.LazyObjectBase
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : FdmSchemeDesc
  priv op : &@grid.FdmLinearOpComposite
  priv theta_condition : @models.FdmSnapshotCondition
  priv conditions : @models.FdmStepConditionComposite
  priv x : Array[Array[Double]]
  priv initial_values : @linear_algebra.QlArray
  priv extrapolation : Array[Bool]
  priv mut values : @interpolations.DataTable
  priv mut interpolation : @interpolations.MultiCubicSpline?
}

///|
pub fn FdmNdimSolver::new(
  solver_desc : @models.FdmSolverDesc,
  scheme_desc : FdmSchemeDesc,
  op : &@grid.FdmLinearOpComposite,
) -> FdmNdimSolver raise {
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
  let x = Array::new(capacity=dimensions.length())
  for _ in dimensions {
    x.push([])
  }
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
    for axis in 0..<dimensions.length() {
      let mut other_coordinates_sum = 0
      for coordinate_index in 0..<coordinates.length() {
        if coordinate_index != axis {
          other_coordinates_sum += coordinates[coordinate_index]
        }
      }
      if other_coordinates_sum == 0 {
        x[axis].push(@grid.FdmMesher::location(solver_desc.mesher, iter, axis))
      }
    }
    iter.next()
  }
  let values = @interpolations.DataTable::new(x)
  {
    lazy_state: @observe.LazyObjectBase::new(),
    solver_desc,
    scheme_desc,
    op,
    theta_condition,
    conditions,
    x,
    initial_values,
    extrapolation: Array::make(dimensions.length(), false),
    values,
    interpolation: None,
  }
}

///|
/// Sets a value in the tensor data table at the supplied coordinates.
pub fn FdmNdimSolver::setValue(
  values : @interpolations.DataTable,
  coordinates : Array[Int32],
  value : Double,
) -> Unit raise @base.QlError {
  values.set(coordinates, value)
}

///|
pub fn FdmNdimSolver::performCalculations(self : FdmNdimSolver) -> Unit raise {
  self.perform_calculations()
}

///|
fn FdmNdimSolver::perform_calculations(self : FdmNdimSolver) -> Unit raise {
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
  let values = @interpolations.DataTable::new(self.x)
  let iter = @grid.FdmMesher::layout(self.solver_desc.mesher).begin()
  let end = @grid.FdmMesher::layout(self.solver_desc.mesher).end()
  while iter != end {
    FdmNdimSolver::setValue(values, iter.coordinates(), rhs[iter.index()])
    iter.next()
  }
  self.values = values
  self.interpolation = Some(
    @interpolations.MultiCubicSpline::new(self.x, values, ae=self.extrapolation),
  )
}

///|
pub fn FdmNdimSolver::interpolateAt(
  self : FdmNdimSolver,
  coordinates : Array[Double],
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.interpolation {
    Some(interpolation) => interpolation.call(coordinates)
    None => @base.ql_fail("FdmNdimSolver interpolation was not calculated")
  }
}

///|
pub fn FdmNdimSolver::thetaAt(
  self : FdmNdimSolver,
  coordinates : Array[Double],
) -> Double raise {
  if self.conditions.stoppingTimes()[0] == 0.0 {
    return @base.null()
  }
  @observe.LazyObjectBehavior::calculate(self)
  let theta_rhs = self.theta_condition.get_values()
  let theta_values = @interpolations.DataTable::new(self.x)
  let iter = @grid.FdmMesher::layout(self.solver_desc.mesher).begin()
  let end = @grid.FdmMesher::layout(self.solver_desc.mesher).end()
  while iter != end {
    FdmNdimSolver::setValue(
      theta_values,
      iter.coordinates(),
      theta_rhs[iter.index()],
    )
    iter.next()
  }
  let theta_interpolation = @interpolations.MultiCubicSpline::new(
    self.x,
    theta_values,
    ae=self.extrapolation,
  )
  (theta_interpolation.call(coordinates) - self.interpolateAt(coordinates)) /
  self.theta_condition.get_time()
}

///|
pub impl @observe.Observable for FdmNdimSolver with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmNdimSolver with fn base(self) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for FdmNdimSolver with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}
