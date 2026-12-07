// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/impliciteulerscheme.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/impliciteulerscheme.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Klaus Spanderen

///|
/// Linear solver used by implicit finite-difference schemes.
#derive(Eq)
pub(all) enum SolverType {
  BiCGstab
  GMRES
}

///|
/// Implicit Euler scheme for a composite finite-difference operator.
pub struct ImplicitEulerScheme {
  priv mut dt : Double
  priv mut iterations : Int32
  priv rel_tol : Double
  priv map : &@grid.FdmLinearOpComposite
  priv bc_set : BoundaryConditionSchemeHelper
  priv solver_type : SolverType
}

///|
pub fn ImplicitEulerScheme::new(
  map : &@grid.FdmLinearOpComposite,
  bc_set~ : @grid.FdmBoundaryConditionSet = [],
  rel_tol~ : Double = 1.0e-8,
  solver_type~ : SolverType = BiCGstab,
) -> ImplicitEulerScheme {
  {
    dt: @base.null(),
    iterations: 0,
    rel_tol,
    map,
    bc_set: BoundaryConditionSchemeHelper::new(bc_set),
    solver_type,
  }
}

///|
pub fn ImplicitEulerScheme::set_step(
  self : ImplicitEulerScheme,
  dt : Double,
) -> Unit {
  self.dt = dt
}

///|
pub fn ImplicitEulerScheme::number_of_iterations(
  self : ImplicitEulerScheme,
) -> Int32 {
  self.iterations
}

///|
fn ImplicitEulerScheme::implicit_euler_apply(
  self : ImplicitEulerScheme,
  values : @linear_algebra.QlArray,
  theta : Double,
) -> @linear_algebra.QlArray raise {
  values -
  @grid.FdmLinearOp::apply(self.map, values).mul_scalar(theta * self.dt)
}

///|
pub fn ImplicitEulerScheme::step(
  self : ImplicitEulerScheme,
  a : @linear_algebra.QlArray,
  t : Double,
) -> Unit raise {
  @base.ql_require(
    t - self.dt > -0.00000001,
    "a step towards negative time given",
  )
  let start = (t - self.dt).max(0.0)
  self.map.set_time(start, t)
  self.bc_set.set_time(start)
  self.bc_set.apply_before_solving(self.map, a)
  if self.map.size() == 1 {
    let solved = self.map.solve_splitting(0, a, -self.dt)
    for i in 0..<a.length() {
      a.set(i, solved[i])
    }
  } else {
    let apply : @linear_algebra.MatrixMult = values => {
      self.implicit_euler_apply(values, 1.0)
    }
    let precondition : @linear_algebra.MatrixMult = values => {
      self.map.preconditioner(values, -self.dt)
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
