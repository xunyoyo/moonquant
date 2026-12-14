// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmcirsolver.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmcirsolver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Lew Wei Hao

///|
/// Lazy finite-difference solver for an equity with CIR short rates.
pub struct FdmCIRSolver {
  priv lazy_state : @observe.LazyObjectBase
  priv cir_process : @observe.Handle[@process_core.CoxIngersollRossProcess]
  priv bs_process : @observe.Handle[@equity.GeneralizedBlackScholesProcess]
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : FdmSchemeDesc
  priv rho : Double
  priv strike : Double
  priv mut solver : Fdm2DimSolver?
}

///|
pub fn FdmCIRSolver::new(
  cir_process : @observe.Handle[@process_core.CoxIngersollRossProcess],
  bs_process : @observe.Handle[@equity.GeneralizedBlackScholesProcess],
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : FdmSchemeDesc = FdmSchemeDesc::hundsdorfer(),
  rho~ : Double = 1.0,
  strike~ : Double = 1.0,
) -> FdmCIRSolver raise @base.QlError {
  let lazy_state = @observe.LazyObjectBase::new()
  lazy_state.node().register_with(@observe.Observable::node(bs_process))
  lazy_state.node().register_with(@observe.Observable::node(cir_process))
  {
    lazy_state,
    cir_process,
    bs_process,
    solver_desc: copy_solver_desc(solver_desc),
    scheme_desc,
    rho,
    strike,
    solver: None,
  }
}

///|
pub impl @observe.Observable for FdmCIRSolver with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmCIRSolver with fn base(self) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for FdmCIRSolver with fn perform_calculations(
  self,
) raise {
  let op : &@grid.FdmLinearOpComposite = @models.FdmCIROp::new(
    self.solver_desc.mesher,
    self.cir_process.get(),
    self.bs_process.get(),
    self.rho,
    self.strike,
  )
  self.solver = Some(Fdm2DimSolver::new(self.solver_desc, self.scheme_desc, op))
}

///|
fn FdmCIRSolver::calculated_solver(self : FdmCIRSolver) -> Fdm2DimSolver raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.solver {
    Some(solver) => solver
    // D0317: a solver frozen before its first calculation has no result.
    None => @base.ql_fail("FdmCIRSolver was not calculated")
  }
}

///|
pub fn FdmCIRSolver::valueAt(
  self : FdmCIRSolver,
  s : Double,
  r : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  solver.interpolateAt(@math.ln(s), r)
}

///|
/// First spot derivative at a fixed short rate.
pub fn FdmCIRSolver::deltaAt(
  self : FdmCIRSolver,
  s : Double,
  r : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  solver.derivativeX(@math.ln(s), r) / s
}

///|
/// Second spot derivative at a fixed short rate.
pub fn FdmCIRSolver::gammaAt(
  self : FdmCIRSolver,
  s : Double,
  r : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  let x = @math.ln(s)
  (solver.derivativeXX(x, r) - solver.derivativeX(x, r)) / (s * s)
}

///|
pub fn FdmCIRSolver::thetaAt(
  self : FdmCIRSolver,
  s : Double,
  r : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  solver.thetaAt(@math.ln(s), r)
}
