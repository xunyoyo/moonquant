// Ported from QuantLib v1.44 ql/methods/finitedifferences/schemes/boundaryconditionschemehelper.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Klaus Spanderen

///|
/// Applies the configured boundary conditions around finite-difference steps.
pub struct BoundaryConditionSchemeHelper {
  priv bc_set : @grid.FdmBoundaryConditionSet
}

///|
pub fn BoundaryConditionSchemeHelper::new(
  bc_set : @grid.FdmBoundaryConditionSet,
) -> BoundaryConditionSchemeHelper {
  { bc_set: bc_set.copy(), }
}

///|
pub fn BoundaryConditionSchemeHelper::apply_before_applying(
  self : BoundaryConditionSchemeHelper,
  operator : &@grid.FdmLinearOp,
) -> Unit raise @base.QlError {
  for boundary_condition in self.bc_set {
    boundary_condition.apply_before_applying(operator)
  }
}

///|
pub fn BoundaryConditionSchemeHelper::apply_before_solving(
  self : BoundaryConditionSchemeHelper,
  operator : &@grid.FdmLinearOp,
  values : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  for boundary_condition in self.bc_set {
    boundary_condition.apply_before_solving(operator, values)
  }
}

///|
pub fn BoundaryConditionSchemeHelper::apply_after_applying(
  self : BoundaryConditionSchemeHelper,
  values : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  for boundary_condition in self.bc_set {
    boundary_condition.apply_after_applying(values)
  }
}

///|
pub fn BoundaryConditionSchemeHelper::apply_after_solving(
  self : BoundaryConditionSchemeHelper,
  values : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  for boundary_condition in self.bc_set {
    boundary_condition.apply_after_solving(values)
  }
}

///|
pub fn BoundaryConditionSchemeHelper::set_time(
  self : BoundaryConditionSchemeHelper,
  time : Double,
) -> Unit raise {
  for boundary_condition in self.bc_set {
    boundary_condition.set_time(time)
  }
}
