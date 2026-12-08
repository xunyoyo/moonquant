// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmhullwhitesolver.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmhullwhitesolver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Lazy one-dimensional Hull-White finite-difference solver.
pub struct FdmHullWhiteSolver {
  priv lazy_state : @observe.LazyObjectBase
  priv model : @observe.Handle[@onefactormodels.HullWhite]
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : FdmSchemeDesc
  priv mut solver : Fdm1DimSolver?
}

///|
pub fn FdmHullWhiteSolver::new(
  model : @observe.Handle[@onefactormodels.HullWhite],
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : FdmSchemeDesc = FdmSchemeDesc::hundsdorfer(),
) -> FdmHullWhiteSolver raise @base.QlError {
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
pub impl @observe.Observable for FdmHullWhiteSolver with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmHullWhiteSolver with fn base(self) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for FdmHullWhiteSolver with fn perform_calculations(
  self,
) raise {
  let op : &@grid.FdmLinearOpComposite = @models.FdmHullWhiteOp::new(
    self.solver_desc.mesher,
    self.model.get(),
    0,
  )
  self.solver = Some(Fdm1DimSolver::new(self.solver_desc, self.scheme_desc, op))
}

///|
pub fn FdmHullWhiteSolver::valueAt(
  self : FdmHullWhiteSolver,
  r : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.solver {
    Some(solver) => solver.interpolateAt(r)
    None => @base.ql_fail("FdmHullWhiteSolver was not calculated")
  }
}
