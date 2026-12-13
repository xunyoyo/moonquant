// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmklugeextousolver.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Shared state for Kluge/extended OU finite-difference solvers.
pub struct FdmKlugeExtOUSolverBase {
  priv lazy_state : @observe.LazyObjectBase
  priv process : @observe.Handle[@experimental_processes.KlugeExtOUProcess]
  priv r_ts : &@yield.YieldTermStructure
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : @solvers.FdmSchemeDesc
  priv mut solver : @solvers.FdmNdimSolver?
}

///|
pub fn FdmKlugeExtOUSolverBase::new(
  process : @observe.Handle[@experimental_processes.KlugeExtOUProcess],
  r_ts : &@yield.YieldTermStructure,
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdmKlugeExtOUSolverBase raise @base.QlError {
  @base.ql_require(
    solver_desc.mesher.layout().dim().length() >= 3,
    "KlugeExtOU solver requires at least three dimensions",
  )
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
pub fn FdmKlugeExtOUSolverBase::lazy_object_base(
  self : FdmKlugeExtOUSolverBase,
) -> @observe.LazyObjectBase {
  self.lazy_state
}

///|
/// Implements the C++ protected performCalculations hook for derived solvers.
pub fn FdmKlugeExtOUSolverBase::perform_calculations(
  self : FdmKlugeExtOUSolverBase,
) -> Unit raise {
  let op : &@grid.FdmLinearOpComposite = FdmKlugeExtOUOp::new(
    self.solver_desc.mesher,
    self.process.get(),
    self.r_ts,
    self.solver_desc.bc_set,
    16,
  )
  self.solver = Some(
    @solvers.FdmNdimSolver::new(self.solver_desc, self.scheme_desc, op),
  )
}

///|
pub(open) trait FdmKlugeExtOUSolverImpl: @observe.LazyObjectBehavior {
  fn solver_base(Self) -> FdmKlugeExtOUSolverBase
}

///|
pub struct FdmKlugeExtOUSolver {
  priv base_ : FdmKlugeExtOUSolverBase
}

///|
pub fn FdmKlugeExtOUSolver::new(
  process : @observe.Handle[@experimental_processes.KlugeExtOUProcess],
  r_ts : &@yield.YieldTermStructure,
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdmKlugeExtOUSolver raise @base.QlError {
  {
    base_: FdmKlugeExtOUSolverBase::new(
      process,
      r_ts,
      solver_desc,
      scheme_desc~,
    ),
  }
}

///|
pub fn[I : FdmKlugeExtOUSolverImpl] FdmKlugeExtOUSolver::valueAt(
  self : I,
  x : Array[Double],
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match FdmKlugeExtOUSolverImpl::solver_base(self).solver {
    Some(solver) => solver.interpolateAt(x)
    None => @base.ql_fail("FdmKlugeExtOUSolver was not calculated")
  }
}

///|
pub impl FdmKlugeExtOUSolverImpl for FdmKlugeExtOUSolver with fn solver_base(
  self,
) {
  self.base_
}

///|
pub impl @observe.Observable for FdmKlugeExtOUSolver with fn node(self) {
  self.base_.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmKlugeExtOUSolver with fn base(self) {
  self.base_.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for FdmKlugeExtOUSolver with fn perform_calculations(
  self,
) raise {
  self.base_.perform_calculations()
}
