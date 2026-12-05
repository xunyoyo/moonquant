// Ported from QuantLib v1.44 ql/methods/montecarlo/sample.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// A weighted sample whose value type is `T` (QuantLib's `value_type`).
pub(all) struct Sample[T] {
  mut value : T
  mut weight : @base.Real
}

///|
/// Store a value and its weight. Copy a mutable payload before passing it
/// when the sample needs its own copy.
///
/// ```mbt check
/// test {
///   let sample = @randomnumbers.Sample::new(42, 0.5)
///   assert_eq(sample.value, 42)
///   assert_eq(sample.weight, 0.5)
/// }
/// ```
pub fn[T] Sample::new(value : T, weight : @base.Real) -> Sample[T] {
  { value, weight, }
}
