// Ported from QuantLib v1.44 ql/math/functional.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl

///|
/// Returns the product of a value with itself.
pub fn[T : Mul] squared(x : T) -> T {
  x * x
}
