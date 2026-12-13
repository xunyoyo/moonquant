// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmextoujumpsolver.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmextoujumpsolver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Shared state for the two-dimensional extended OU jump solver.
pub struct FdmExtOUJumpSolverBase {
  priv lazy_state : @observe.LazyObjectBase
  priv process : @observe.Handle[@experimental_processes.ExtOUWithJumpsProcess]
  priv r_ts : &@yield.YieldTermStructure
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : @solvers.FdmSchemeDesc
  priv mut solver : @solvers.Fdm2DimSolver?
}

///|
// Copy the boundary array while retaining its shared boundary condition objects.
fn copy_jump_solver_desc(desc : @models.FdmSolverDesc) -> @models.FdmSolverDesc {
  @models.FdmSolverDesc::new(
    desc.mesher,
    desc.bc_set.copy(),
    desc.condition,
    desc.calculator,
    desc.maturity,
    desc.time_steps,
    desc.damping_steps,
  )
}

///|
pub fn FdmExtOUJumpSolverBase::new(
  process : @observe.Handle[@experimental_processes.ExtOUWithJumpsProcess],
  r_ts : &@yield.YieldTermStructure,
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdmExtOUJumpSolverBase raise @base.QlError {
  let lazy_state = @observe.LazyObjectBase::new()
  lazy_state.node().register_with(@observe.Observable::node(process))
  {
    lazy_state,
    process,
    r_ts,
    solver_desc: copy_jump_solver_desc(solver_desc),
    scheme_desc,
    solver: None,
  }
}

///|
pub fn FdmExtOUJumpSolverBase::lazy_object_base(
  self : FdmExtOUJumpSolverBase,
) -> @observe.LazyObjectBase {
  self.lazy_state
}

///|
/// Implements the C++ protected performCalculations hook for delegation by derived solvers.
pub fn FdmExtOUJumpSolverBase::perform_calculations(
  self : FdmExtOUJumpSolverBase,
) -> Unit raise {
  let op : &@grid.FdmLinearOpComposite = FdmExtOUJumpOp::new(
    self.solver_desc.mesher,
    self.process.get(),
    self.r_ts,
    self.solver_desc.bc_set,
    32,
  )
  self.solver = Some(
    @solvers.Fdm2DimSolver::new(self.solver_desc, self.scheme_desc, op),
  )
}

///|
pub(open) trait FdmExtOUJumpSolverImpl: @observe.LazyObjectBehavior {
  fn solver_base(Self) -> FdmExtOUJumpSolverBase
}

///|
pub struct FdmExtOUJumpSolver {
  priv base_ : FdmExtOUJumpSolverBase
}

///|
pub fn FdmExtOUJumpSolver::new(
  process : @observe.Handle[@experimental_processes.ExtOUWithJumpsProcess],
  r_ts : &@yield.YieldTermStructure,
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdmExtOUJumpSolver raise @base.QlError {
  {
    base_: FdmExtOUJumpSolverBase::new(process, r_ts, solver_desc, scheme_desc~),
  }
}

///|
/// Evaluates the solver after dispatching lazy calculation on the supplied receiver.
pub fn[I : FdmExtOUJumpSolverImpl] FdmExtOUJumpSolver::valueAt(
  self : I,
  x : Double,
  y : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match FdmExtOUJumpSolverImpl::solver_base(self).solver {
    Some(solver) => solver.interpolateAt(x, y)
    None => @base.ql_fail("FdmExtOUJumpSolver was not calculated")
  }
}

///|
pub impl FdmExtOUJumpSolverImpl for FdmExtOUJumpSolver with fn solver_base(self) {
  self.base_
}

///|
pub impl @observe.Observable for FdmExtOUJumpSolver with fn node(self) {
  self.base_.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmExtOUJumpSolver with fn base(self) {
  self.base_.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for FdmExtOUJumpSolver with fn perform_calculations(
  self,
) raise {
  self.base_.perform_calculations()
}
