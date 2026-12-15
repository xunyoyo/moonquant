// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmhestonhullwhitesolver.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmhestonhullwhitesolver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Klaus Spanderen

///|
/// Lazy three-dimensional Heston-Hull-White finite-difference solver.
pub struct FdmHestonHullWhiteSolver {
  priv lazy_state : @observe.LazyObjectBase
  priv heston_process : @observe.Handle[@heston_hybrid.HestonProcess]
  priv hull_white_process : @observe.Handle[@rates.HullWhiteProcess]
  priv corr_equity_short_rate : Double
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : FdmSchemeDesc
  priv mut solver : Fdm3DimSolver?
}

///|
pub fn FdmHestonHullWhiteSolver::new(
  heston_process : @observe.Handle[@heston_hybrid.HestonProcess],
  hull_white_process : @observe.Handle[@rates.HullWhiteProcess],
  corr_equity_short_rate : Double,
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : FdmSchemeDesc = FdmSchemeDesc::hundsdorfer(),
) -> FdmHestonHullWhiteSolver raise @base.QlError {
  let lazy_state = @observe.LazyObjectBase::new()
  lazy_state.node().register_with(@observe.Observable::node(heston_process))
  lazy_state.node().register_with(@observe.Observable::node(hull_white_process))
  {
    lazy_state,
    heston_process,
    hull_white_process,
    corr_equity_short_rate,
    solver_desc,
    scheme_desc,
    solver: None,
  }
}

///|
pub impl @observe.Observable for FdmHestonHullWhiteSolver with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmHestonHullWhiteSolver with fn base(
  self,
) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for FdmHestonHullWhiteSolver with fn perform_calculations(
  self,
) raise {
  let op : &@grid.FdmLinearOpComposite = @models.FdmHestonHullWhiteOp::new(
    self.solver_desc.mesher,
    self.heston_process.get(),
    self.hull_white_process.get(),
    self.corr_equity_short_rate,
  )
  self.solver = Some(Fdm3DimSolver::new(self.solver_desc, self.scheme_desc, op))
}

///|
pub fn FdmHestonHullWhiteSolver::valueAt(
  self : FdmHestonHullWhiteSolver,
  s : Double,
  v : Double,
  r : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.solver {
    Some(solver) => solver.interpolateAt(@math.ln(s), v, r)
    None => @base.ql_fail("FdmHestonHullWhiteSolver was not calculated")
  }
}

///|
pub fn FdmHestonHullWhiteSolver::deltaAt(
  self : FdmHestonHullWhiteSolver,
  s : Double,
  v : Double,
  r : Double,
  eps : Double,
) -> Double raise {
  (self.valueAt(s + eps, v, r) - self.valueAt(s - eps, v, r)) / (2.0 * eps)
}

///|
pub fn FdmHestonHullWhiteSolver::gammaAt(
  self : FdmHestonHullWhiteSolver,
  s : Double,
  v : Double,
  r : Double,
  eps : Double,
) -> Double raise {
  (
    self.valueAt(s + eps, v, r) +
    self.valueAt(s - eps, v, r) -
    2.0 * self.valueAt(s, v, r)
  ) /
  (eps * eps)
}

///|
pub fn FdmHestonHullWhiteSolver::thetaAt(
  self : FdmHestonHullWhiteSolver,
  s : Double,
  v : Double,
  r : Double,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.solver {
    Some(solver) => solver.thetaAt(@math.ln(s), v, r)
    None => @base.ql_fail("FdmHestonHullWhiteSolver was not calculated")
  }
}
