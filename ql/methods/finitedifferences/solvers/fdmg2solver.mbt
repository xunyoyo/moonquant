// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmg2solver.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmg2solver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Lazy two-dimensional finite-difference solver for the G2 short-rate model.
pub struct FdmG2Solver {
  priv lazy_state : @observe.LazyObjectBase
  priv model : @observe.Handle[@twofactormodels.G2]
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : FdmSchemeDesc
  priv mut solver : Fdm2DimSolver?
}

///|
pub fn FdmG2Solver::new(
  model : @observe.Handle[@twofactormodels.G2],
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : FdmSchemeDesc = FdmSchemeDesc::hundsdorfer(),
) -> FdmG2Solver raise @base.QlError {
  let lazy_state = @observe.LazyObjectBase::new()
  lazy_state.node().register_with(@observe.Observable::node(model))
  {
    lazy_state,
    model,
    solver_desc: copy_solver_desc(solver_desc),
    scheme_desc,
    solver: None,
  }
}

///|
pub impl @observe.Observable for FdmG2Solver with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmG2Solver with fn base(self) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for FdmG2Solver with fn perform_calculations(
  self,
) raise {
  let op : &@grid.FdmLinearOpComposite = @models.FdmG2Op::new(
    self.solver_desc.mesher,
    self.model.get(),
    0,
    1,
  )
  self.solver = Some(Fdm2DimSolver::new(self.solver_desc, self.scheme_desc, op))
}

///|
pub fn FdmG2Solver::valueAt(
  self : FdmG2Solver,
  x : Double,
  y : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.solver {
    Some(solver) => solver.interpolateAt(x, y)
    // D0317: report the unavailable solver before dereferencing it.
    None => @base.ql_fail("FdmG2Solver was not calculated")
  }
}
