// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmsimple2dbssolver.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmsimple2dbssolver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Ralph Schreyer

///|
/// Lazy two-dimensional Black-Scholes finite-difference solver.
pub struct FdmSimple2dBSSolver {
  priv lazy_state : @observe.LazyObjectBase
  priv process : @observe.Handle[@equity.GeneralizedBlackScholesProcess]
  priv strike : Double
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : FdmSchemeDesc
  priv mut solver : Fdm2DimSolver?
}

///|
pub fn FdmSimple2dBSSolver::new(
  process : @observe.Handle[@equity.GeneralizedBlackScholesProcess],
  strike : Double,
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : FdmSchemeDesc = FdmSchemeDesc::douglas(),
) -> FdmSimple2dBSSolver raise @base.QlError {
  let lazy_state = @observe.LazyObjectBase::new()
  lazy_state.node().register_with(@observe.Observable::node(process))
  { lazy_state, process, strike, solver_desc, scheme_desc, solver: None, }
}

///|
fn FdmSimple2dBSSolver::perform_calculations(
  self : FdmSimple2dBSSolver,
) -> Unit raise @base.QlError {
  let concrete_op = @models.FdmBlackScholesOp::new(
    self.solver_desc.mesher,
    self.process.get(),
    self.strike,
  )
  let op : &@grid.FdmLinearOpComposite = concrete_op
  self.solver = Some(
    Fdm2DimSolver::new(self.solver_desc, self.scheme_desc, op) catch {
      error => @base.ql_fail(error.to_string())
    },
  )
}

///|
fn FdmSimple2dBSSolver::calculate(self : FdmSimple2dBSSolver) -> Unit raise {
  @observe.LazyObjectBase::calculate(self.lazy_state, fn() raise {
    self.perform_calculations()
  })
}

///|
pub fn FdmSimple2dBSSolver::valueAt(
  self : FdmSimple2dBSSolver,
  s : Double,
  a : Double,
) -> Double raise {
  self.calculate()
  match self.solver {
    Some(solver) => solver.interpolateAt(@math.ln(s), @math.ln(a))
    None => @base.ql_fail("FdmSimple2dBSSolver was not calculated")
  }
}

///|
pub fn FdmSimple2dBSSolver::deltaAt(
  self : FdmSimple2dBSSolver,
  s : Double,
  a : Double,
  eps : Double,
) -> Double raise {
  (self.valueAt(s + eps, a) - self.valueAt(s - eps, a)) / (2.0 * eps)
}

///|
pub fn FdmSimple2dBSSolver::gammaAt(
  self : FdmSimple2dBSSolver,
  s : Double,
  a : Double,
  eps : Double,
) -> Double raise {
  (
    self.valueAt(s + eps, a) +
    self.valueAt(s - eps, a) -
    2.0 * self.valueAt(s, a)
  ) /
  (eps * eps)
}

///|
pub fn FdmSimple2dBSSolver::thetaAt(
  self : FdmSimple2dBSSolver,
  s : Double,
  a : Double,
) -> Double raise {
  self.calculate()
  match self.solver {
    Some(solver) => solver.thetaAt(@math.ln(s), @math.ln(a))
    None => @base.ql_fail("FdmSimple2dBSSolver was not calculated")
  }
}

///|
pub impl @observe.Observable for FdmSimple2dBSSolver with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmSimple2dBSSolver with fn base(self) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for FdmSimple2dBSSolver with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}
