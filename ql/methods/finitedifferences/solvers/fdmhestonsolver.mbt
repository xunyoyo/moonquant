// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmhestonsolver.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmhestonsolver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008, 2009, 2011, 2014, 2015 Klaus Spanderen
// Copyright (C) 2015 Johannes Göttker-Schnetmann

///|
/// Lazy two-dimensional Heston finite-difference solver.
pub struct FdmHestonSolver {
  priv lazy_state : @observe.LazyObjectBase
  priv process : @observe.Handle[@heston_hybrid.HestonProcess]
  priv solver_desc : @models.FdmSolverDesc
  priv scheme_desc : FdmSchemeDesc
  priv quanto_helper : @observe.Handle[@models.FdmQuantoHelper]?
  priv leverage_fct : &@equityfx.LocalVolTermStructure?
  priv mixing_factor : Double
  priv mut solver : Fdm2DimSolver?
}

///|
pub fn FdmHestonSolver::new(
  process : @observe.Handle[@heston_hybrid.HestonProcess],
  solver_desc : @models.FdmSolverDesc,
  scheme_desc~ : FdmSchemeDesc = FdmSchemeDesc::hundsdorfer(),
  quanto_helper~ : @observe.Handle[@models.FdmQuantoHelper]? = None,
  leverage_fct~ : &@equityfx.LocalVolTermStructure? = None,
  mixing_factor~ : Double = 1.0,
) -> FdmHestonSolver raise @base.QlError {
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
    solver_desc,
    scheme_desc,
    quanto_helper,
    leverage_fct,
    mixing_factor,
    solver: None,
  }
}

///|
fn FdmHestonSolver::perform_calculations(
  self : FdmHestonSolver,
) -> Unit raise @base.QlError {
  let process = self.process.get()
  let quanto_helper = match self.quanto_helper {
    Some(handle) => if handle.empty() { None } else { Some(handle.get()) }
    None => None
  }
  let concrete_op = @models.FdmHestonOp::new(
    self.solver_desc.mesher,
    process,
    quanto_helper~,
    leverage_fct=self.leverage_fct,
    mixing_factor=self.mixing_factor,
  )
  let op : &@grid.FdmLinearOpComposite = concrete_op
  self.solver = Some(
    Fdm2DimSolver::new(self.solver_desc, self.scheme_desc, op) catch {
      error => @base.ql_fail(error.to_string())
    },
  )
}

///|
fn FdmHestonSolver::calculate(self : FdmHestonSolver) -> Unit raise {
  @observe.LazyObjectBehavior::calculate(self)
}

///|
pub fn FdmHestonSolver::valueAt(
  self : FdmHestonSolver,
  s : Double,
  v : Double,
) -> Double raise {
  self.calculate()
  match self.solver {
    Some(solver) => solver.interpolateAt(@math.ln(s), v)
    None => @base.ql_fail("FdmHestonSolver was not calculated")
  }
}

///|
pub fn FdmHestonSolver::deltaAt(
  self : FdmHestonSolver,
  s : Double,
  v : Double,
) -> Double raise {
  self.calculate()
  match self.solver {
    Some(solver) => solver.derivativeX(@math.ln(s), v) / s
    None => @base.ql_fail("FdmHestonSolver was not calculated")
  }
}

///|
pub fn FdmHestonSolver::gammaAt(
  self : FdmHestonSolver,
  s : Double,
  v : Double,
) -> Double raise {
  self.calculate()
  match self.solver {
    Some(solver) => {
      let x = @math.ln(s)
      (solver.derivativeXX(x, v) - solver.derivativeX(x, v)) / (s * s)
    }
    None => @base.ql_fail("FdmHestonSolver was not calculated")
  }
}

///|
pub fn FdmHestonSolver::meanVarianceDeltaAt(
  self : FdmHestonSolver,
  s : Double,
  v : Double,
) -> Double raise {
  self.calculate()
  let alpha = self.process.get().rho() * self.process.get().sigma() / s
  match self.solver {
    Some(solver) =>
      self.deltaAt(s, v) + alpha * solver.derivativeY(@math.ln(s), v)
    None => @base.ql_fail("FdmHestonSolver was not calculated")
  }
}

///|
pub fn FdmHestonSolver::meanVarianceGammaAt(
  self : FdmHestonSolver,
  s : Double,
  v : Double,
) -> Double raise {
  self.calculate()
  let x = @math.ln(s)
  let alpha = self.process.get().rho() * self.process.get().sigma() / s
  match self.solver {
    Some(solver) =>
      self.gammaAt(s, v) +
      solver.derivativeYY(x, v) * alpha * alpha +
      2.0 * solver.derivativeXY(x, v) * alpha / s
    None => @base.ql_fail("FdmHestonSolver was not calculated")
  }
}

///|
pub fn FdmHestonSolver::thetaAt(
  self : FdmHestonSolver,
  s : Double,
  v : Double,
) -> Double raise {
  self.calculate()
  match self.solver {
    Some(solver) => solver.thetaAt(@math.ln(s), v)
    None => @base.ql_fail("FdmHestonSolver was not calculated")
  }
}

///|
pub impl @observe.Observable for FdmHestonSolver with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for FdmHestonSolver with fn base(self) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for FdmHestonSolver with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}
