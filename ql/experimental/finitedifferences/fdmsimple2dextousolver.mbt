// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmsimple2dextousolver.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Shared lazy state for the extended OU two-dimensional solver.
pub struct FdmSimple2dExtOUSolverBase {
  lazy_state : @observe.LazyObjectBase
  process : @observe.Handle[
    @experimental_processes.ExtendedOrnsteinUhlenbeckProcess,
  ]
  r_ts : &@yield.YieldTermStructure
  solver_desc : @models.FdmSolverDesc
  scheme_desc : @solvers.FdmSchemeDesc
  mut solver : @solvers.Fdm2DimSolver?
}

///|
/// Solver state exposed so implementations can provide the C++ protected hook.
pub struct FdmSimple2dExtOUSolver {
  priv base_ : FdmSimple2dExtOUSolverBase
}

///|
pub(open) trait FdmSimple2dExtOUSolverImpl {
  fn base(Self) -> FdmSimple2dExtOUSolverBase
  fn perform_calculations(Self) -> Unit raise
}

///|
fn FdmSimple2dExtOUSolverBase::new(
  process : @observe.Handle[
    @experimental_processes.ExtendedOrnsteinUhlenbeckProcess,
  ],
  r_ts : &@yield.YieldTermStructure,
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdmSimple2dExtOUSolverBase raise @base.QlError {
  let lazy_state = @observe.LazyObjectBase::new()
  lazy_state.node().register_with(@observe.Observable::node(process))
  { lazy_state, process, r_ts, solver_desc, scheme_desc, solver: None, }
}

///|
pub fn FdmSimple2dExtOUSolver::new(
  process : @observe.Handle[
    @experimental_processes.ExtendedOrnsteinUhlenbeckProcess,
  ],
  r_ts : &@yield.YieldTermStructure,
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdmSimple2dExtOUSolver raise @base.QlError {
  {
    base_: FdmSimple2dExtOUSolverBase::new(
      process,
      r_ts,
      solver_desc,
      scheme_desc~,
    ),
  }
}

///|
/// Evaluates the lazy solver at the supplied state coordinates.
pub fn FdmSimple2dExtOUSolver::valueAt(
  self : FdmSimple2dExtOUSolver,
  x : Double,
  y : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.base_.solver {
    Some(solver) => solver.interpolateAt(x, y)
    None => @base.ql_fail("FdmSimple2dExtOUSolver was not calculated")
  }
}

///|
/// C++ protected performCalculations hook.
pub fn FdmSimple2dExtOUSolverBase::perform_calculations(
  self : FdmSimple2dExtOUSolverBase,
) -> Unit raise @base.QlError {
  let base_process = self.process.get()
  let op = FdmExtendedOrnsteinUhlenbeckOp::new(
    self.solver_desc.mesher,
    base_process,
    self.r_ts,
    self.solver_desc.bc_set,
  )
  let composite : &@grid.FdmLinearOpComposite = op
  self.solver = Some(
    @base.ql_wrap(fn() raise {
      @solvers.Fdm2DimSolver::new(self.solver_desc, self.scheme_desc, composite)
    }),
  )
}

///|
pub impl @observe.Observable for FdmSimple2dExtOUSolverBase with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmSimple2dExtOUSolverBase with fn base(
  self,
) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for FdmSimple2dExtOUSolverBase with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}

///|
pub impl @observe.Observable for FdmSimple2dExtOUSolver with fn node(self) {
  self.base_.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmSimple2dExtOUSolver with fn base(
  self,
) {
  self.base_.lazy_state
}

///|
pub impl FdmSimple2dExtOUSolverImpl for FdmSimple2dExtOUSolver with fn base(
  self,
) {
  self.base_
}

///|
pub impl FdmSimple2dExtOUSolverImpl for FdmSimple2dExtOUSolver with fn perform_calculations(
  self,
) raise {
  self.base_.perform_calculations()
}

///|
pub impl @observe.LazyObjectBehavior for FdmSimple2dExtOUSolver with fn perform_calculations(
  self,
) raise {
  FdmSimple2dExtOUSolverImpl::perform_calculations(self)
}
