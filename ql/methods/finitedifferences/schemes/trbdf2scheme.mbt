// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/trbdf2scheme.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Klaus Spanderen

///|
/// Time stepping interface required for the intermediate trapezoidal step.
pub(open) trait TrapezoidalScheme {
  fn set_step(Self, Double) -> Unit
  fn step(Self, @linear_algebra.QlArray, Double) -> Unit raise
}

///|
/// Trapezoidal BDF2 scheme using an intermediate trapezoidal scheme.
pub struct TrBDF2Scheme[S] {
  priv mut dt : Double
  priv mut beta : Double
  priv mut iterations : Int32
  priv alpha : Double
  priv map : &@grid.FdmLinearOpComposite
  priv trapezoidal_scheme : S
  priv bc_set : BoundaryConditionSchemeHelper
  priv rel_tol : Double
  priv solver_type : SolverType
}

///|
pub fn[S : TrapezoidalScheme] TrBDF2Scheme::new(
  alpha : Double,
  map : &@grid.FdmLinearOpComposite,
  trapezoidal_scheme : S,
  bc_set~ : @grid.FdmBoundaryConditionSet = [],
  rel_tol~ : Double = 1.0e-8,
  solver_type~ : SolverType = BiCGstab,
) -> TrBDF2Scheme[S] {
  {
    dt: @base.null(),
    beta: @base.null(),
    iterations: 0,
    alpha,
    map,
    trapezoidal_scheme,
    bc_set: BoundaryConditionSchemeHelper::new(bc_set),
    rel_tol,
    solver_type,
  }
}

///|
pub fn[S : TrapezoidalScheme] TrBDF2Scheme::set_step(
  self : TrBDF2Scheme[S],
  dt : Double,
) -> Unit {
  self.dt = dt
  self.beta = (1.0 - self.alpha) / (2.0 - self.alpha) * dt
}

///|
pub fn[S : TrapezoidalScheme] TrBDF2Scheme::number_of_iterations(
  self : TrBDF2Scheme[S],
) -> Int32 {
  self.iterations
}

///|
fn[S : TrapezoidalScheme] TrBDF2Scheme::apply(
  self : TrBDF2Scheme[S],
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise {
  values - @grid.FdmLinearOp::apply(self.map, values).mul_scalar(self.beta)
}

///|
pub fn[S : TrapezoidalScheme] TrBDF2Scheme::step(
  self : TrBDF2Scheme[S],
  fn_values : @linear_algebra.QlArray,
  t : Double,
) -> Unit raise {
  @base.ql_require(
    t - self.dt > -0.00000001,
    "a step towards negative time given",
  )
  let intermediate_step = self.dt * self.alpha
  let f_star = fn_values.copy()
  self.trapezoidal_scheme.set_step(intermediate_step)
  self.trapezoidal_scheme.step(f_star, t)
  let start = (t - self.dt).max(0.0)
  self.bc_set.set_time(start)
  self.bc_set.apply_before_solving(self.map, fn_values)
  let f = (f_star.mul_scalar(1.0 / self.alpha) -
  fn_values.mul_scalar((1.0 - self.alpha) * (1.0 - self.alpha) / self.alpha)).mul_scalar(
    1.0 / (2.0 - self.alpha),
  )
  let solved = if self.map.size() == 1 {
    self.map.solve_splitting(0, f, -self.beta)
  } else {
    let apply : @linear_algebra.MatrixMult = values => self.apply(values)
    let precondition : @linear_algebra.MatrixMult = values => {
      self.map.preconditioner(values, -self.beta)
    }
    match self.solver_type {
      BiCGstab => {
        let solver = @linear_algebra.BiCGstab::new(
          apply,
          fn_values.length().max(10),
          self.rel_tol,
          preconditioner=precondition,
        )
        let result = solver.solve(f, x0=f)
        self.iterations += result.iterations()
        result.x()
      }
      GMRES => {
        let solver = @linear_algebra.GMRES::new(
          apply,
          (fn_values.length() / 10).max(10),
          self.rel_tol,
          preconditioner=precondition,
        )
        let result = solver.solve(f, x0=f)
        self.iterations += result.errors().length()
        result.x()
      }
    }
  }
  self.bc_set.apply_after_solving(solved)
  for i in 0..<fn_values.length() {
    fn_values.set(i, solved[i])
  }
}
