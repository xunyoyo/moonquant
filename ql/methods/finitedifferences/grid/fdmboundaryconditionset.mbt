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
}

///|
/// C++'s vector of shared boundary-condition pointers maps to an array of trait objects.
pub type FdmBoundaryConditionSet = Array[&FdmBoundaryCondition]
