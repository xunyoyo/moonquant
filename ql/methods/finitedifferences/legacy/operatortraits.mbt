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
