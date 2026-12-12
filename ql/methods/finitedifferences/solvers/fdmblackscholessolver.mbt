// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmblackscholessolver.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmblackscholessolver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008, 2009 Klaus Spanderen

///|
/// Lazy one-dimensional Black-Scholes finite-difference solver.
pub struct FdmBlackScholesSolver {
  priv lazy_state : @observe.LazyObjectBase
  priv process : @observe.Handle[@equity.GeneralizedBlackScholesProcess]
  priv strike : Double
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : FdmSchemeDesc
  priv local_vol : Bool
  priv illegal_local_vol_overwrite : Double
  priv quanto_helper : @observe.Handle[@models.FdmQuantoHelper]?
  priv mut solver : Fdm1DimSolver?
}

///|
pub fn FdmBlackScholesSolver::new(
  process : @observe.Handle[@equity.GeneralizedBlackScholesProcess],
  strike : Double,
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : FdmSchemeDesc = FdmSchemeDesc::douglas(),
  local_vol~ : Bool = false,
  illegal_local_vol_overwrite~ : Double = -@base.null(),
  quanto_helper~ : @observe.Handle[@models.FdmQuantoHelper]? = None,
) -> FdmBlackScholesSolver raise @base.QlError {
  let lazy_state = @observe.LazyObjectBase::new()
  lazy_state.node().register_with(@observe.Observable::node(process))
  match quanto_helper {
    Some(helper) =>
      lazy_state.node().register_with(@observe.Observable::node(helper))
    None => ()
  }
  {
    lazy_state,
    process,
    strike,
    solver_desc,
    scheme_desc,
    local_vol,
    illegal_local_vol_overwrite,
    quanto_helper,
    solver: None,
  }
}

///|
fn FdmBlackScholesSolver::perform_calculations(
  self : FdmBlackScholesSolver,
) -> Unit raise @base.QlError {
  let process = self.process.get()
  let quanto_helper = match self.quanto_helper {
    Some(handle) => if handle.empty() { None } else { Some(handle.get()) }
    None => None
  }
  let concrete_op = @models.FdmBlackScholesOp::new(
    self.solver_desc.mesher,
    process,
    self.strike,
    local_vol=self.local_vol,
    illegal_local_vol_overwrite=self.illegal_local_vol_overwrite,
    direction=0,
    quanto_helper~,
  )
  let op : &@grid.FdmLinearOpComposite = concrete_op
  self.solver = Some(
    Fdm1DimSolver::new(self.solver_desc, self.scheme_desc, op) catch {
      error => @base.ql_fail(error.to_string())
    },
  )
}

///|
fn FdmBlackScholesSolver::calculate(self : FdmBlackScholesSolver) -> Unit raise {
  @observe.LazyObjectBase::calculate(self.lazy_state, fn() raise {
    self.perform_calculations()
  })
}

///|
pub fn FdmBlackScholesSolver::valueAt(
  self : FdmBlackScholesSolver,
  s : Double,
) -> Double raise {
  self.calculate()
  match self.solver {
    Some(solver) => solver.interpolateAt(@math.ln(s))
    None => @base.ql_fail("FdmBlackScholesSolver was not calculated")
  }
}

///|
pub fn FdmBlackScholesSolver::deltaAt(
  self : FdmBlackScholesSolver,
  s : Double,
) -> Double raise {
  self.calculate()
  match self.solver {
    Some(solver) => solver.derivativeX(@math.ln(s)) / s
    None => @base.ql_fail("FdmBlackScholesSolver was not calculated")
  }
}

///|
pub fn FdmBlackScholesSolver::gammaAt(
  self : FdmBlackScholesSolver,
  s : Double,
) -> Double raise {
  self.calculate()
  match self.solver {
    Some(solver) =>
      (solver.derivativeXX(@math.ln(s)) - solver.derivativeX(@math.ln(s))) /
      (s * s)
    None => @base.ql_fail("FdmBlackScholesSolver was not calculated")
  }
}

///|
pub fn FdmBlackScholesSolver::thetaAt(
  self : FdmBlackScholesSolver,
  s : Double,
) -> Double raise {
  match self.solver {
    Some(solver) => solver.thetaAt(@math.ln(s))
    None => @base.ql_fail("FdmBlackScholesSolver was not calculated")
  }
}

///|
pub impl @observe.Observable for FdmBlackScholesSolver with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmBlackScholesSolver with fn base(
  self,
) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for FdmBlackScholesSolver with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}
