// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdm3dimsolver.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdm3dimsolver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Three-dimensional finite-difference solver with bicubic slices.
pub struct Fdm3DimSolver {
  priv lazy_state : @observe.LazyObjectBase
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : FdmSchemeDesc
  priv op : &@grid.FdmLinearOpComposite
  priv theta_condition : @models.FdmSnapshotCondition
  priv conditions : @models.FdmStepConditionComposite
  priv x : Array[Double]
  priv y : Array[Double]
  priv z : Array[Double]
  priv initial_values : @linear_algebra.QlArray
  priv mut result_values : Array[@linear_algebra.Matrix]
  priv mut interpolation : Array[@interpolations.BicubicSpline]
}

///|
pub fn Fdm3DimSolver::new(
  solver_desc : @models.FdmSolverDesc,
  scheme_desc : FdmSchemeDesc,
  op : &@grid.FdmLinearOpComposite,
) -> Fdm3DimSolver raise {
  let solver_desc = @models.FdmSolverDesc::new(
    solver_desc.mesher,
    solver_desc.bc_set.copy(),
    solver_desc.condition,
    solver_desc.calculator,
    solver_desc.maturity,
    solver_desc.time_steps,
    solver_desc.damping_steps,
  )
  let layout = @grid.FdmMesher::layout(solver_desc.mesher)
  let dimensions = layout.dim()
  @base.ql_require(
    dimensions.length() == 3,
    "Fdm3DimSolver requires a three-dimensional mesher",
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
  let initial_values = @linear_algebra.QlArray::new(layout.size())
  let x = Array::new(capacity=dimensions[0])
  let y = Array::new(capacity=dimensions[1])
  let z = Array::new(capacity=dimensions[2])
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
    if coordinates[1] == 0 && coordinates[2] == 0 {
      x.push(@grid.FdmMesher::location(solver_desc.mesher, iter, 0))
    }
    if coordinates[0] == 0 && coordinates[2] == 0 {
      y.push(@grid.FdmMesher::location(solver_desc.mesher, iter, 1))
    }
    if coordinates[0] == 0 && coordinates[1] == 0 {
      z.push(@grid.FdmMesher::location(solver_desc.mesher, iter, 2))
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
    z,
    initial_values,
    result_values: [],
    interpolation: [],
  }
}

///|
pub fn Fdm3DimSolver::performCalculations(self : Fdm3DimSolver) -> Unit raise {
  self.perform_calculations()
}

///|
fn Fdm3DimSolver::perform_calculations(self : Fdm3DimSolver) -> Unit raise {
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
  let slice_size = self.x.length() * self.y.length()
  let result_values = Array::new(capacity=self.z.length())
  let interpolation = Array::new(capacity=self.z.length())
  for slice_index in 0..<self.z.length() {
    let slice_values = Array::new(capacity=slice_size)
    for value_index in 0..<slice_size {
      slice_values.push(rhs[slice_index * slice_size + value_index])
    }
    let matrix = @linear_algebra.Matrix::from_iter(
      self.y.length(),
      self.x.length(),
      slice_values.iter(),
    )
    result_values.push(matrix)
    interpolation.push(
      @interpolations.BicubicSpline::new(self.x, self.y, matrix),
    )
  }
  self.result_values = result_values
  self.interpolation = interpolation
}

///|
fn Fdm3DimSolver::interpolate(
  self : Fdm3DimSolver,
  x : Double,
  y : Double,
  z : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  let z_values = Array::new(capacity=self.interpolation.length())
  for interpolation in self.interpolation {
    z_values.push(interpolation.value(x, y))
  }
  @interpolations.MonotonicCubicNaturalSpline::new(self.z, z_values).call(z)
}

///|
pub fn Fdm3DimSolver::interpolateAt(
  self : Fdm3DimSolver,
  x : Double,
  y : Double,
  z : Double,
) -> Double raise {
  self.interpolate(x, y, z)
}

///|
pub fn Fdm3DimSolver::thetaAt(
  self : Fdm3DimSolver,
  x : Double,
  y : Double,
  z : Double,
) -> Double raise {
  if self.conditions.stoppingTimes()[0] == 0.0 {
    return @base.null()
  }
  @observe.LazyObjectBehavior::calculate(self)
  let rhs = self.theta_condition.get_values()
  let slice_size = self.x.length() * self.y.length()
  let z_values = Array::new(capacity=self.z.length())
  for slice_index in 0..<self.z.length() {
    let slice_values = Array::new(capacity=slice_size)
    for value_index in 0..<slice_size {
      slice_values.push(rhs[slice_index * slice_size + value_index])
    }
    let matrix = @linear_algebra.Matrix::from_iter(
      self.y.length(),
      self.x.length(),
      slice_values.iter(),
    )
    z_values.push(
      @interpolations.BicubicSpline::new(self.x, self.y, matrix).value(x, y),
    )
  }
  let theta_value = @interpolations.MonotonicCubicNaturalSpline::new(
    self.z,
    z_values,
  ).call(z)
  (theta_value - self.interpolateAt(x, y, z)) / self.theta_condition.get_time()
}

///|
pub impl @observe.Observable for Fdm3DimSolver with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for Fdm3DimSolver with fn base(self) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for Fdm3DimSolver with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}
