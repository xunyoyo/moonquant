// Ported from QuantLib v1.44 ql/methods/finitedifferences/boundarycondition.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/boundarycondition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Boundary side from the deprecated finite-difference framework.
pub(all) enum Side {
  None
  Upper
  Lower
}

///|
/// Boundary condition operations for a tridiagonal operator and its array.
pub(open) trait BoundaryCondition {
  fn apply_before_applying(Self, @tridiagonal.TridiagonalOperator) -> Unit raise @base.QlError
  fn apply_after_applying(Self, @linear_algebra.QlArray) -> Unit raise @base.QlError
  fn apply_before_solving(
    Self,
    @tridiagonal.TridiagonalOperator,
    @linear_algebra.QlArray,
  ) -> Unit raise @base.QlError
  fn apply_after_solving(Self, @linear_algebra.QlArray) -> Unit raise @base.QlError
  fn set_time(Self, @base.Time) -> Unit raise
}

///|
/// Neumann boundary condition from the deprecated FD framework.
pub struct NeumannBC {
  value : Double
  side : Side
}

///|
pub fn NeumannBC::new(value : Double, side : Side) -> NeumannBC {
  { value, side, }
}

///|
pub impl BoundaryCondition for NeumannBC with fn apply_before_applying(self, op) {
  match self.side {
    Lower => op.set_first_row(-1.0, 1.0)
    Upper => op.set_last_row(-1.0, 1.0)
    None => @base.ql_fail("unknown side for Neumann boundary condition")
  }
}

///|
pub impl BoundaryCondition for NeumannBC with fn apply_after_applying(
  self,
  values,
) {
  match self.side {
    Lower => values[0] = values[1] - self.value
    Upper =>
      values[values.length() - 1] = values[values.length() - 2] + self.value
    None => @base.ql_fail("unknown side for Neumann boundary condition")
  }
}

///|
pub impl BoundaryCondition for NeumannBC with fn apply_before_solving(
  self,
  op,
  rhs,
) {
  match self.side {
    Lower => {
      op.set_first_row(-1.0, 1.0)
      rhs[0] = self.value
    }
    Upper => {
      op.set_last_row(-1.0, 1.0)
      rhs[rhs.length() - 1] = self.value
    }
    None => @base.ql_fail("unknown side for Neumann boundary condition")
  }
}

///|
pub impl BoundaryCondition for NeumannBC with fn apply_after_solving(_, _) {
  ()
}

///|
pub impl BoundaryCondition for NeumannBC with fn set_time(_, _) {
  ()
}

///|
/// Dirichlet boundary condition from the deprecated FD framework.
pub struct DirichletBC {
  value : Double
  side : Side
}

///|
pub fn DirichletBC::new(value : Double, side : Side) -> DirichletBC {
  { value, side, }
}

///|
pub impl BoundaryCondition for DirichletBC with fn apply_before_applying(
  self,
  op,
) {
  match self.side {
    Lower => op.set_first_row(1.0, 0.0)
    Upper => op.set_last_row(0.0, 1.0)
    None => @base.ql_fail("unknown side for Neumann boundary condition")
  }
}

///|
pub impl BoundaryCondition for DirichletBC with fn apply_after_applying(
  self,
  values,
) {
  match self.side {
    Lower => values[0] = self.value
    Upper => values[values.length() - 1] = self.value
    None => @base.ql_fail("unknown side for Neumann boundary condition")
  }
}

///|
pub impl BoundaryCondition for DirichletBC with fn apply_before_solving(
  self,
  op,
  rhs,
) {
  match self.side {
    Lower => {
      op.set_first_row(1.0, 0.0)
      rhs[0] = self.value
    }
    Upper => {
      op.set_last_row(0.0, 1.0)
      rhs[rhs.length() - 1] = self.value
    }
    None => @base.ql_fail("unknown side for Neumann boundary condition")
  }
}

///|
pub impl BoundaryCondition for DirichletBC with fn apply_after_solving(_, _) {
  ()
}

///|
pub impl BoundaryCondition for DirichletBC with fn set_time(_, _) {
  ()
}
