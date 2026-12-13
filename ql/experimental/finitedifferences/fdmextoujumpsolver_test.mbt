///|
suberror JumpSolverCalculatorError {
  MissingTerminalValue
}

///|
struct JumpSolverTerminalCalculator {
  mut missing : Bool
}

///|
impl @models.FdmInnerValueCalculator for JumpSolverTerminalCalculator with fn innerValue(
  _,
  _,
  _,
) {
  0.0
}

///|
impl @models.FdmInnerValueCalculator for JumpSolverTerminalCalculator with fn avgInnerValue(
  self,
  _,
  _,
) {
  if self.missing {
    raise JumpSolverCalculatorError::MissingTerminalValue
  }
  0.0
}

///|
struct CountedJumpSolver2d {
  state : @finitedifferences.FdmExtOUJumpSolverBase
  mut calls : Int32
}

///|
impl @finitedifferences.FdmExtOUJumpSolverImpl for CountedJumpSolver2d with fn solver_base(
  self,
) {
  self.state
}

///|
impl @observe.Observable for CountedJumpSolver2d with fn node(self) {
  self.state.lazy_object_base().node()
}

///|
impl @observe.LazyObjectBehavior for CountedJumpSolver2d with fn base(self) {
  self.state.lazy_object_base()
}

///|
impl @observe.LazyObjectBehavior for CountedJumpSolver2d with fn perform_calculations(
  self,
) {
  self.calls += 1
  self.state.perform_calculations()
}

///|
struct CountedJumpSolver3d {
  state : @finitedifferences.FdmSimple3dExtOUJumpSolverBase
  mut calls : Int32
}

///|
impl @finitedifferences.FdmSimple3dExtOUJumpSolverImpl for CountedJumpSolver3d with fn solver_base(
  self,
) {
  self.state
}

///|
impl @observe.Observable for CountedJumpSolver3d with fn node(self) {
  self.state.lazy_object_base().node()
}

///|
impl @observe.LazyObjectBehavior for CountedJumpSolver3d with fn base(self) {
  self.state.lazy_object_base()
}

///|
impl @observe.LazyObjectBehavior for CountedJumpSolver3d with fn perform_calculations(
  self,
) {
  self.calls += 1
  self.state.perform_calculations()
}

///|
fn jump_solver_test_process(
  intensity : Double,
) -> @experimental_processes.ExtOUWithJumpsProcess raise @base.QlError {
  let ou = @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
    0.2,
    0.1,
    0.0,
    _ => 0.0,
  )
  @experimental_processes.ExtOUWithJumpsProcess::new(
    ou, 0.0, 1.0, intensity, 1.0,
  )
}

///|
fn jump_solver_test_inputs() -> (
  @observe.Handle[@experimental_processes.ExtOUWithJumpsProcess],
  &@yield.YieldTermStructure,
) raise @base.QlError {
  let date = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let process = @observe.Handle::new(p => @observe.Observable::node(p))
  process.link_to(Some(jump_solver_test_process(0.1)))
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    date, 0.0, day_counter,
  )
  (process, curve)
}

///|
fn jump_solver_test_desc(
  dimensions : Int32,
  calculator : &@models.FdmInnerValueCalculator,
) -> @models.FdmSolverDesc raise @base.QlError {
  let mesher = @grid.UniformGridMesher::new(
    @grid.FdmLinearOpLayout::new(Array::make(dimensions, 5)),
    Array::make(dimensions, (-2.0, 2.0)),
  )
  @models.FdmSolverDesc::new(
    mesher,
    [],
    @models.FdmStepConditionComposite::new([], []),
    calculator,
    0.25,
    2,
    0,
  )
}

///|
test "jump solvers snapshot boundary arrays across first calculation and relink" {
  let (process, curve) = jump_solver_test_inputs()
  let calculator = @models.FdmZeroInnerValue::new()
  let desc_2d = jump_solver_test_desc(2, calculator)
  let desc_3d = jump_solver_test_desc(3, calculator)
  let solver_2d = @finitedifferences.FdmExtOUJumpSolver::new(
    process, curve, desc_2d,
  )
  let solver_3d = @finitedifferences.FdmSimple3dExtOUJumpSolver::new(
    process, curve, desc_3d,
  )
  for desc in [desc_2d, desc_3d] {
    desc.bc_set.push(
      @grid.FdmDirichletBoundary::new(desc.mesher, 1.0, 0, @legacy.Upper),
    )
  }
  assert_eq(solver_2d.valueAt(2.0, 0.0), 0.0)
  assert_eq(solver_3d.valueAt(2.0, 0.0, 0.0), 0.0)

  process.link_to(Some(jump_solver_test_process(0.2)))
  assert_eq(solver_2d.valueAt(2.0, 0.0), 0.0)
  assert_eq(solver_3d.valueAt(2.0, 0.0, 0.0), 0.0)

  // A fresh solver sees the boundary already present in its own snapshot.
  let with_boundary_2d = @finitedifferences.FdmExtOUJumpSolver::new(
    process, curve, desc_2d,
  )
  let with_boundary_3d = @finitedifferences.FdmSimple3dExtOUJumpSolver::new(
    process, curve, desc_3d,
  )
  desc_2d.bc_set.clear()
  desc_3d.bc_set.clear()
  assert_true((with_boundary_2d.valueAt(2.0, 0.0) - 1.0).abs() < 1.0e-12)
  assert_true((with_boundary_3d.valueAt(2.0, 0.0, 0.0) - 1.0).abs() < 1.0e-12)
}

///|
test "jump solvers preserve terminal calculator errors and can retry" {
  let (process, curve) = jump_solver_test_inputs()
  let calculator : JumpSolverTerminalCalculator = { missing: true, }
  let solver_2d = @finitedifferences.FdmExtOUJumpSolver::new(
    process,
    curve,
    jump_solver_test_desc(2, calculator),
  )
  let solver_3d = @finitedifferences.FdmSimple3dExtOUJumpSolver::new(
    process,
    curve,
    jump_solver_test_desc(3, calculator),
  )
  let result_2d = Ok(solver_2d.valueAt(0.0, 0.0)) catch { error => Err(error) }
  let result_3d = Ok(solver_3d.valueAt(0.0, 0.0, 0.0)) catch {
    error => Err(error)
  }
  assert_true(result_2d is Err(JumpSolverCalculatorError::MissingTerminalValue))
  assert_true(result_3d is Err(JumpSolverCalculatorError::MissingTerminalValue))
  calculator.missing = false
  assert_eq(solver_2d.valueAt(0.0, 0.0), 0.0)
  assert_eq(solver_3d.valueAt(0.0, 0.0, 0.0), 0.0)
}

///|
test "jump solver valueAt dispatches on the actual receiver and reuses its cache" {
  let (process, curve) = jump_solver_test_inputs()
  let calculator = @models.FdmZeroInnerValue::new()
  let derived_2d : CountedJumpSolver2d = {
    state: @finitedifferences.FdmExtOUJumpSolverBase::new(
      process,
      curve,
      jump_solver_test_desc(2, calculator),
    ),
    calls: 0,
  }
  let derived_3d : CountedJumpSolver3d = {
    state: @finitedifferences.FdmSimple3dExtOUJumpSolverBase::new(
      process,
      curve,
      jump_solver_test_desc(3, calculator),
    ),
    calls: 0,
  }
  let value_2d = () => {
    @finitedifferences.FdmExtOUJumpSolver::valueAt(derived_2d, 0.0, 0.0)
  }
  let value_3d = () => {
    @finitedifferences.FdmSimple3dExtOUJumpSolver::valueAt(
      derived_3d, 0.0, 0.0, 0.0,
    )
  }
  for _ in 0..<2 {
    assert_eq(value_2d(), 0.0)
    assert_eq(value_3d(), 0.0)
    assert_eq(derived_2d.calls, 1)
    assert_eq(derived_3d.calls, 1)
  }
  process.link_to(Some(jump_solver_test_process(0.2)))
  assert_eq(value_2d(), 0.0)
  assert_eq(value_3d(), 0.0)
  assert_eq(derived_2d.calls, 2)
  assert_eq(derived_3d.calls, 2)
}
