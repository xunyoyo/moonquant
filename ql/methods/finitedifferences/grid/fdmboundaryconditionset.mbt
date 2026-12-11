// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmboundaryconditionset.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Peter Caspers

///|
/// Boundary condition operations for an FDM linear operator.
pub(open) trait FdmBoundaryCondition {
  fn apply_before_applying(Self, &FdmLinearOp) -> Unit raise @base.QlError
  fn apply_after_applying(Self, @linear_algebra.QlArray) -> Unit raise @base.QlError
  fn apply_before_solving(Self, &FdmLinearOp, @linear_algebra.QlArray) -> Unit raise @base.QlError
  fn apply_after_solving(Self, @linear_algebra.QlArray) -> Unit raise @base.QlError
  fn set_time(Self, Double) -> Unit raise
  // QuantLib's dynamic_pointer_cast in fdmbatesop.cpp:75 (K0053, D0337).
  fn as_fdm_dirichlet_boundary(Self) -> FdmDirichletBoundary? = _
}

///|
impl FdmBoundaryCondition with fn as_fdm_dirichlet_boundary(_) {
  None
}

///|
/// C++'s vector of shared boundary-condition pointers maps to an array of trait objects.
pub type FdmBoundaryConditionSet = Array[&FdmBoundaryCondition]
