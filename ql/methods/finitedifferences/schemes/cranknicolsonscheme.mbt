// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/cranknicolsonscheme.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/cranknicolsonscheme.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2019 Klaus Spanderen

///|
/// Crank–Nicolson scheme for a composite finite-difference operator.
pub struct CrankNicolsonScheme {
  priv mut dt : Double
  priv theta : Double
  priv mut iterations : Int32
  priv rel_tol : Double
  priv map : &@grid.FdmLinearOpComposite
  priv bc_set : BoundaryConditionSchemeHelper
  priv solver_type : SolverType
}

///|
pub fn CrankNicolsonScheme::new(
  theta : Double,
  map : &@grid.FdmLinearOpComposite,
  bc_set~ : @grid.FdmBoundaryConditionSet = [],
  rel_tol~ : Double = 1.0e-8,
  solver_type~ : SolverType = BiCGstab,
) -> CrankNicolsonScheme {
  {
    dt: @base.null(),
    theta,
    iterations: 0,
    rel_tol,
    map,
    bc_set: BoundaryConditionSchemeHelper::new(bc_set),
    solver_type,
  }
}

///|
pub fn CrankNicolsonScheme::set_step(
  self : CrankNicolsonScheme,
  dt : Double,
) -> Unit {
  self.dt = dt
}

///|
pub fn CrankNicolsonScheme::number_of_iterations(
  self : CrankNicolsonScheme,
) -> Int32 {
  self.iterations
}

///|
fn CrankNicolsonScheme::implicit_apply(
  self : CrankNicolsonScheme,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise {
  values -
  @grid.FdmLinearOp::apply(self.map, values).mul_scalar(self.theta * self.dt)
}

///|
pub fn CrankNicolsonScheme::step(
  self : CrankNicolsonScheme,
  a : @linear_algebra.QlArray,
  t : Double,
) -> Unit raise {
  @base.ql_require(
    t - self.dt > -0.00000001,
    "a step towards negative time given",
  )
  let start = (t - self.dt).max(0.0)
  if self.theta != 1.0 {
    self.map.set_time(start, t)
    self.bc_set.set_time(start)
    self.bc_set.apply_before_applying(self.map)
    a.add_assign(
      @grid.FdmLinearOp::apply(self.map, a).mul_scalar(
        (1.0 - self.theta) * self.dt,
      ),
    )
    self.bc_set.apply_after_applying(a)
  }
  if self.theta != 0.0 {
    self.map.set_time(start, t)
    self.bc_set.set_time(start)
    self.bc_set.apply_before_solving(self.map, a)
    if self.map.size() == 1 {
      let solved = self.map.solve_splitting(0, a, -self.theta * self.dt)
      for i in 0..<a.length() {
        a.set(i, solved[i])
      }
    } else {
      let apply : @linear_algebra.MatrixMult = values => {
        self.implicit_apply(values)
      }
      let precondition : @linear_algebra.MatrixMult = values => {
        self.map.preconditioner(values, -self.theta * self.dt)
      }
      match self.solver_type {
        BiCGstab => {
          let solver = @linear_algebra.BiCGstab::new(
            apply,
            a.length().max(10),
            self.rel_tol,
            preconditioner=precondition,
          )
          let result = solver.solve(a, x0=a)
          self.iterations += result.iterations()
          let solved = result.x()
          for i in 0..<a.length() {
            a.set(i, solved[i])
          }
        }
        GMRES => {
          let solver = @linear_algebra.GMRES::new(
            apply,
            (a.length() / 10).max(10),
            self.rel_tol,
            preconditioner=precondition,
          )
          let result = solver.solve(a, x0=a)
          self.iterations += result.errors().length()
          let solved = result.x()
          for i in 0..<a.length() {
            a.set(i, solved[i])
          }
        }
      }
    }
    self.bc_set.apply_after_solving(a)
  }
}

///|
pub impl TrapezoidalScheme for CrankNicolsonScheme with fn set_step(self, dt) {
  CrankNicolsonScheme::set_step(self, dt)
}

///|
pub impl TrapezoidalScheme for CrankNicolsonScheme with fn step(self, values, t) {
  CrankNicolsonScheme::step(self, values, t)
}
