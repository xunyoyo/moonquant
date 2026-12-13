// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmsimple3dextoujumpsolver.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Shared state for the three-dimensional extended OU jump solver.
pub struct FdmSimple3dExtOUJumpSolverBase {
  priv lazy_state : @observe.LazyObjectBase
  priv process : @observe.Handle[@experimental_processes.ExtOUWithJumpsProcess]
  priv r_ts : &@yield.YieldTermStructure
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : @solvers.FdmSchemeDesc
  priv mut solver : @solvers.Fdm3DimSolver?
}

///|
pub fn FdmSimple3dExtOUJumpSolverBase::new(
  process : @observe.Handle[@experimental_processes.ExtOUWithJumpsProcess],
  r_ts : &@yield.YieldTermStructure,
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdmSimple3dExtOUJumpSolverBase raise @base.QlError {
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
pub fn FdmSimple3dExtOUJumpSolverBase::lazy_object_base(
  self : FdmSimple3dExtOUJumpSolverBase,
) -> @observe.LazyObjectBase {
  self.lazy_state
}

///|
/// Implements the C++ protected performCalculations hook for delegation by derived solvers.
pub fn FdmSimple3dExtOUJumpSolverBase::perform_calculations(
  self : FdmSimple3dExtOUJumpSolverBase,
) -> Unit raise {
  let op : &@grid.FdmLinearOpComposite = FdmExtOUJumpOp::new(
    self.solver_desc.mesher,
    self.process.get(),
    self.r_ts,
    self.solver_desc.bc_set,
    32,
  )
  self.solver = Some(
    @solvers.Fdm3DimSolver::new(self.solver_desc, self.scheme_desc, op),
  )
}

///|
pub(open) trait FdmSimple3dExtOUJumpSolverImpl: @observe.LazyObjectBehavior {
  fn solver_base(Self) -> FdmSimple3dExtOUJumpSolverBase
}

///|
pub struct FdmSimple3dExtOUJumpSolver {
  priv base_ : FdmSimple3dExtOUJumpSolverBase
}

///|
pub fn FdmSimple3dExtOUJumpSolver::new(
  process : @observe.Handle[@experimental_processes.ExtOUWithJumpsProcess],
  r_ts : &@yield.YieldTermStructure,
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdmSimple3dExtOUJumpSolver raise @base.QlError {
  {
    base_: FdmSimple3dExtOUJumpSolverBase::new(
      process,
      r_ts,
      solver_desc,
      scheme_desc~,
    ),
  }
}

///|
/// Evaluates the solver after dispatching lazy calculation on the supplied receiver.
pub fn[I : FdmSimple3dExtOUJumpSolverImpl] FdmSimple3dExtOUJumpSolver::valueAt(
  self : I,
  x : Double,
  y : Double,
  z : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match FdmSimple3dExtOUJumpSolverImpl::solver_base(self).solver {
    Some(solver) => solver.interpolateAt(x, y, z)
    None => @base.ql_fail("FdmSimple3dExtOUJumpSolver was not calculated")
  }
}

///|
pub impl FdmSimple3dExtOUJumpSolverImpl for FdmSimple3dExtOUJumpSolver with fn solver_base(
  self,
) {
  self.base_
}

///|
pub impl @observe.Observable for FdmSimple3dExtOUJumpSolver with fn node(self) {
  self.base_.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmSimple3dExtOUJumpSolver with fn base(
  self,
) {
  self.base_.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for FdmSimple3dExtOUJumpSolver with fn perform_calculations(
  self,
) raise {
  self.base_.perform_calculations()
}
