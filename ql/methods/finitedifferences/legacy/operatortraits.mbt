// Ported from QuantLib v1.44 ql/methods/finitedifferences/operatortraits.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Joseph Wang

///|
/// C++ OperatorTraits::operator_type is represented directly by the O type
/// parameter wherever OperatorTraits is specialized. The remaining aliases
/// are specialized to this package's tridiagonal and QlArray APIs.
/// The marker carries O as the operator_type parameter without runtime state.
pub struct OperatorTraits[O] {
  marker : (O) -> O
}

///|
pub fn[O] OperatorTraits::new() -> OperatorTraits[O] {
  { marker: fn(operator) { operator }, }
}

///|
/// Operations required by the legacy finite-difference evolvers.
///
/// C++ gets these operations from `Operator` and `OperatorTraits<Operator>`.
/// MoonBit exposes them as an open trait so downstream operator types can
/// preserve their own type through the scheme API.
pub(open) trait FiniteDifferenceOperator {
  fn size(Self) -> Int32
  fn identity(Self) -> Self raise @base.QlError
  fn is_time_dependent(Self) -> Bool
  fn set_time(Self, @base.Time) -> Unit raise
  fn mul_scalar(Self, Double) -> Self raise @base.QlError
  fn add(Self, Self) -> Self
  fn sub(Self, Self) -> Self
  fn apply_to(Self, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError
  fn solve_for_into(Self, @linear_algebra.QlArray, @linear_algebra.QlArray) -> Unit raise @base.QlError
  fn apply_boundary_before_applying(Self, BCType) -> Unit raise @base.QlError
  fn apply_boundary_after_applying(Self, BCType, @linear_algebra.QlArray) -> Unit raise @base.QlError
  fn apply_boundary_before_solving(Self, BCType, @linear_algebra.QlArray) -> Unit raise @base.QlError
  fn apply_boundary_after_solving(Self, BCType, @linear_algebra.QlArray) -> Unit raise @base.QlError
}

///|
pub impl FiniteDifferenceOperator for @tridiagonal.TridiagonalOperator with fn size(
  self,
) {
  self.size()
}

///|
pub impl FiniteDifferenceOperator for @tridiagonal.TridiagonalOperator with fn identity(
  self,
) {
  @tridiagonal.TridiagonalOperator::identity(self.size())
}

///|
pub impl FiniteDifferenceOperator for @tridiagonal.TridiagonalOperator with fn is_time_dependent(
  self,
) {
  self.is_time_dependent()
}

///|
pub impl FiniteDifferenceOperator for @tridiagonal.TridiagonalOperator with fn set_time(
  self,
  time,
) {
  self.set_time(time)
}

///|
pub impl FiniteDifferenceOperator for @tridiagonal.TridiagonalOperator with fn mul_scalar(
  self,
  scalar,
) {
  self.mul_scalar(scalar)
}

///|
pub impl FiniteDifferenceOperator for @tridiagonal.TridiagonalOperator with fn add(
  self,
  other,
) {
  self + other
}

///|
pub impl FiniteDifferenceOperator for @tridiagonal.TridiagonalOperator with fn sub(
  self,
  other,
) {
  self - other
}

///|
pub impl FiniteDifferenceOperator for @tridiagonal.TridiagonalOperator with fn apply_to(
  self,
  values,
) {
  self.apply_to(values)
}

///|
pub impl FiniteDifferenceOperator for @tridiagonal.TridiagonalOperator with fn solve_for_into(
  self,
  rhs,
  result,
) {
  self.solve_for_into(rhs, result)
}

///|
pub impl FiniteDifferenceOperator for @tridiagonal.TridiagonalOperator with fn apply_boundary_before_applying(
  self,
  boundary,
) {
  boundary.apply_before_applying(self)
}

///|
pub impl FiniteDifferenceOperator for @tridiagonal.TridiagonalOperator with fn apply_boundary_after_applying(
  self,
  boundary,
  values,
) {
  boundary.apply_after_applying(values)
}

///|
pub impl FiniteDifferenceOperator for @tridiagonal.TridiagonalOperator with fn apply_boundary_before_solving(
  self,
  boundary,
  rhs,
) {
  boundary.apply_before_solving(self, rhs)
}

///|
pub impl FiniteDifferenceOperator for @tridiagonal.TridiagonalOperator with fn apply_boundary_after_solving(
  self,
  boundary,
  values,
) {
  boundary.apply_after_solving(values)
}

///|
/// C++ OperatorTraits::array_type, specialized to QuantLib's QlArray mapping.
pub type ArrayType = @linear_algebra.QlArray

///|
/// C++ OperatorTraits::bc_type, specialized to this package's boundary trait.
pub type BCType = &BoundaryCondition

///|
/// C++ OperatorTraits::bc_set, specialized to this package's boundary trait.
pub type BCSet = Array[&BoundaryCondition]

///|
/// C++ OperatorTraits::condition_type, specialized to QlArray step conditions.
pub type ConditionType = StepCondition[@linear_algebra.QlArray]
