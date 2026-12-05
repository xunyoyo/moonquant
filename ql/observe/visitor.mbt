// Ported from QuantLib v1.44 ql/patterns/visitor.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl

///|
/// Marker for visitors in the acyclic visitor pattern.
/// MoonBit has no dynamic cross-cast from this marker to `Visitor[T]`.
/// Accepting APIs therefore take the concrete `Visitor[T]` directly.
pub(open) trait AcyclicVisitor {}

///|
/// A visitor callback for values of a specific type.
pub struct Visitor[T] {
  visit : (T) -> Unit raise
}

///|
/// Wrap a callback that visits a value of type `T` and can raise an error.
///
/// ```mbt check
/// test {
///   let seen = []
///   let visitor = @observe.Visitor::new(fn(value : Int32) { seen.push(value) })
///   (visitor.visit)(42)
///   assert_eq(seen, [42])
/// }
/// ```
pub fn[T] Visitor::new(visit : (T) -> Unit raise) -> Visitor[T] {
  { visit, }
}
