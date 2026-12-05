// Ported from QuantLib v1.44 ql/utilities/null.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004 StatPro Italia srl
// Copyright (C) 2010 Kakhkhor Abdijalilov

///|
/// Supplies the value used to represent a null value for a type.
pub(open) trait QlNull {
  fn ql_null() -> Self
}

///|
/// Returns the null sentinel for a type that implements `QlNull`.
pub fn[T : QlNull] null() -> T {
  T::ql_null()
}

///|
/// Reports whether a value equals its type's null sentinel.
pub fn[T : QlNull + Eq] is_null(value : T) -> Bool {
  value == null()
}

///|
pub impl QlNull for Double with fn ql_null() -> Double {
  3.4028234663852886e38
}

///|
pub impl QlNull for Float with fn ql_null() -> Float {
  3.4028234663852886e38
}

///|
pub impl QlNull for Int32 with fn ql_null() -> Int32 {
  2147483647
}

///|
pub impl QlNull for Int64 with fn ql_null() -> Int64 {
  2147483647L
}

///|
pub impl QlNull for UInt32 with fn ql_null() -> UInt32 {
  2147483647U
}

///|
pub impl QlNull for UInt64 with fn ql_null() -> UInt64 {
  2147483647UL
}
