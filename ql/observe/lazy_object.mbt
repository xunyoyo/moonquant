// Ported from QuantLib v1.44 `ql/patterns/lazyobject.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl

///|
struct LazyObject[T] {
  node : Node
  calculate : () -> T raise
  mut value : T?
  mut calculated_at : UInt64?
  mut calculating : Bool
  mut calculation_count : UInt64
}

///|
pub fn[T] LazyObject::new(calculate : () -> T raise) -> LazyObject[T] {
  {
    node: Node::new(),
    calculate,
    value: None,
    calculated_at: None,
    calculating: false,
    calculation_count: 0UL,
  }
}

///|
/// Creates a lazy object whose initial value is available to reentrant reads
/// during the first calculation.
pub fn[T] LazyObject::new_with_initial(
  initial : T,
  calculate : () -> T raise,
) -> LazyObject[T] {
  let self = LazyObject::new(calculate)
  self.value = Some(initial)
  self
}

///|
pub impl[T] Observable for LazyObject[T] with fn node(self) {
  self.node
}

///|
pub fn[T] LazyObject::calculation_count(self : LazyObject[T]) -> UInt64 {
  self.calculation_count
}

///|
pub fn[T] LazyObject::get(self : LazyObject[T]) -> T raise {
  // A bootstrap calculation can read the currently stored value.
  if self.calculating && self.value is Some(value) {
    return value
  }
  @base.ql_require(!self.calculating, "recursive lazy calculation")
  let changed_at = self.node.verify()
  if self.calculated_at is Some(cached_at) &&
    cached_at == changed_at &&
    self.value is Some(value) {
    return value
  }
  self.calculating = true
  defer {
    self.calculating = false
  }
  let value = (self.calculate)()
  self.value = Some(value)
  self.calculated_at = Some(changed_at)
  self.calculation_count += 1UL
  value
}
