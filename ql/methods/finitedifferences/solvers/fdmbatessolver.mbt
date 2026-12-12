// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmbatessolver.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmbatessolver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen
// Copyright (C) 2010, 2011 Klaus Spanderen

///|
/// Lazy two-dimensional finite-difference solver for the Bates process.
pub struct FdmBatesSolver {
  priv lazy_state : @observe.LazyObjectBase
  priv process : @observe.Handle[@heston_hybrid.BatesProcess]
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : FdmSchemeDesc
  priv integro_integration_order : Int32
  priv quanto_helper : @observe.Handle[@models.FdmQuantoHelper]?
  priv mut solver : Fdm2DimSolver?
}

///|
pub fn FdmBatesSolver::new(
  process : @observe.Handle[@heston_hybrid.BatesProcess],
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : FdmSchemeDesc = FdmSchemeDesc::hundsdorfer(),
  integro_integration_order~ : Int32 = 12,
  quanto_helper~ : @observe.Handle[@models.FdmQuantoHelper]? = None,
) -> FdmBatesSolver raise @base.QlError {
  let lazy_state = @observe.LazyObjectBase::new()
  lazy_state.node().register_with(@observe.Observable::node(process))
  if quanto_helper is Some(handle) {
    lazy_state.node().register_with(@observe.Observable::node(handle))
  }
  {
    lazy_state,
    process,
    solver_desc: copy_solver_desc(solver_desc),
    scheme_desc,
    integro_integration_order,
    quanto_helper,
    solver: None,
  }
}

///|
pub impl @observe.Observable for FdmBatesSolver with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmBatesSolver with fn base(self) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for FdmBatesSolver with fn perform_calculations(
  self,
) raise {
  let process = self.process.get()
  let quanto_helper = match self.quanto_helper {
    Some(handle) if !handle.empty() => Some(handle.get())
    _ => None
  }
  let op : &@grid.FdmLinearOpComposite = @models.FdmBatesOp::new(
    self.solver_desc.mesher,
    process,
    self.solver_desc.bc_set,
    self.integro_integration_order,
    quanto_helper~,
  )
  self.solver = Some(Fdm2DimSolver::new(self.solver_desc, self.scheme_desc, op))
}

///|
fn FdmBatesSolver::calculated_solver(
  self : FdmBatesSolver,
) -> Fdm2DimSolver raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.solver {
    Some(solver) => solver
    // D0317: report the unavailable solver before dereferencing it.
    None => @base.ql_fail("FdmBatesSolver was not calculated")
  }
}

///|
pub fn FdmBatesSolver::valueAt(
  self : FdmBatesSolver,
  s : Double,
  v : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  solver.interpolateAt(@math.ln(s), v)
}

///|
/// First derivative of the option value with respect to spot at fixed variance.
pub fn FdmBatesSolver::deltaAt(
  self : FdmBatesSolver,
  s : Double,
  v : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  solver.derivativeX(@math.ln(s), v) / s
}

///|
/// Second derivative of the option value with respect to spot at fixed variance.
pub fn FdmBatesSolver::gammaAt(
  self : FdmBatesSolver,
  s : Double,
  v : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  let x = @math.ln(s)
  (solver.derivativeXX(x, v) - solver.derivativeX(x, v)) / (s * s)
}

///|
pub fn FdmBatesSolver::thetaAt(
  self : FdmBatesSolver,
  s : Double,
  v : Double,
) -> Double raise {
  let solver = self.calculated_solver()
  solver.thetaAt(@math.ln(s), v)
}
