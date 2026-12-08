// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdm2dblackscholessolver.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdm2dblackscholessolver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen

///|
/// Lazy finite-difference solver for two correlated Black-Scholes processes.
pub struct Fdm2dBlackScholesSolver {
  priv lazy_state : @observe.LazyObjectBase
  priv p1 : @observe.Handle[@equity.GeneralizedBlackScholesProcess]
  priv p2 : @observe.Handle[@equity.GeneralizedBlackScholesProcess]
  priv correlation : Double
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : FdmSchemeDesc
  priv local_vol : Bool
  priv illegal_local_vol_overwrite : Double
  priv mut solver : Fdm2DimSolver?
}

///|
// Preserve the C++ descriptor's boundary-set value semantics across lazy calculation.
fn copy_solver_desc(desc : @models.FdmSolverDesc) -> @models.FdmSolverDesc {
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
pub fn Fdm2dBlackScholesSolver::new(
  p1 : @observe.Handle[@equity.GeneralizedBlackScholesProcess],
  p2 : @observe.Handle[@equity.GeneralizedBlackScholesProcess],
  correlation : Double,
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : FdmSchemeDesc = FdmSchemeDesc::hundsdorfer(),
  local_vol~ : Bool = false,
  illegal_local_vol_overwrite~ : Double = -@base.null(),
) -> Fdm2dBlackScholesSolver raise @base.QlError {
  let lazy_state = @observe.LazyObjectBase::new()
  lazy_state.node().register_with(@observe.Observable::node(p1))
  lazy_state.node().register_with(@observe.Observable::node(p2))
  {
    lazy_state,
    p1,
    p2,
    correlation,
    solver_desc: copy_solver_desc(solver_desc),
    scheme_desc,
    local_vol,
    illegal_local_vol_overwrite,
    solver: None,
  }
}

///|
pub impl @observe.Observable for Fdm2dBlackScholesSolver with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for Fdm2dBlackScholesSolver with fn base(
  self,
) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for Fdm2dBlackScholesSolver with fn perform_calculations(
  self,
) raise {
  let op : &@grid.FdmLinearOpComposite = @models.Fdm2dBlackScholesOp::new(
    self.solver_desc.mesher,
    self.p1.get(),
    self.p2.get(),
    self.correlation,
    self.solver_desc.maturity,
    local_vol=self.local_vol,
    illegal_local_vol_overwrite=self.illegal_local_vol_overwrite,
  )
  self.solver = Some(Fdm2DimSolver::new(self.solver_desc, self.scheme_desc, op))
}

///|
fn Fdm2dBlackScholesSolver::calculated_solver(
  self : Fdm2dBlackScholesSolver,
) -> Fdm2DimSolver raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.solver {
    Some(solver) => solver
    None => @base.ql_fail("Fdm2dBlackScholesSolver was not calculated")
  }
}

///|
pub fn Fdm2dBlackScholesSolver::valueAt(
  self : Fdm2dBlackScholesSolver,
  u : Double,
  v : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  solver.interpolateAt(@math.ln(u), @math.ln(v))
}

///|
pub fn Fdm2dBlackScholesSolver::thetaAt(
  self : Fdm2dBlackScholesSolver,
  u : Double,
  v : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  solver.thetaAt(@math.ln(u), @math.ln(v))
}

///|
pub fn Fdm2dBlackScholesSolver::deltaXat(
  self : Fdm2dBlackScholesSolver,
  u : Double,
  v : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  solver.derivativeX(@math.ln(u), @math.ln(v)) / u
}

///|
pub fn Fdm2dBlackScholesSolver::deltaYat(
  self : Fdm2dBlackScholesSolver,
  u : Double,
  v : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  solver.derivativeY(@math.ln(u), @math.ln(v)) / v
}

///|
pub fn Fdm2dBlackScholesSolver::gammaXat(
  self : Fdm2dBlackScholesSolver,
  u : Double,
  v : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  let x = @math.ln(u)
  let y = @math.ln(v)
  (solver.derivativeXX(x, y) - solver.derivativeX(x, y)) / (u * u)
}

///|
pub fn Fdm2dBlackScholesSolver::gammaYat(
  self : Fdm2dBlackScholesSolver,
  u : Double,
  v : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  let x = @math.ln(u)
  let y = @math.ln(v)
  (solver.derivativeYY(x, y) - solver.derivativeY(x, y)) / (v * v)
}

///|
pub fn Fdm2dBlackScholesSolver::gammaXYat(
  self : Fdm2dBlackScholesSolver,
  u : Double,
  v : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  solver.derivativeXY(@math.ln(u), @math.ln(v)) / (u * v)
}
