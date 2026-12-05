// Ported from QuantLib v1.44 `ql/utilities/observablevalue.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 StatPro Italia srl

///|
/// Supplies C++-style value copying for values stored in ObservableValue.
pub(open) trait ObservableValueCopy {
  fn copy_value(Self) -> Self
}

///|
pub impl[T : ObservableValueCopy] ObservableValueCopy for Array[T] with fn copy_value(
  self,
) {
  self.map(fn(value) { value.copy_value() })
}

///|
pub impl ObservableValueCopy for Bool with fn copy_value(self) {
  self
}

///|
pub impl ObservableValueCopy for Byte with fn copy_value(self) {
  self
}

///|
pub impl ObservableValueCopy for Char with fn copy_value(self) {
  self
}

///|
pub impl ObservableValueCopy for Int16 with fn copy_value(self) {
  self
}

///|
pub impl ObservableValueCopy for Int32 with fn copy_value(self) {
  self
}

///|
pub impl ObservableValueCopy for Int64 with fn copy_value(self) {
  self
}

///|
pub impl ObservableValueCopy for UInt16 with fn copy_value(self) {
  self
}

///|
pub impl ObservableValueCopy for UInt32 with fn copy_value(self) {
  self
}

///|
pub impl ObservableValueCopy for UInt64 with fn copy_value(self) {
  self
}

///|
pub impl ObservableValueCopy for Float with fn copy_value(self) {
  self
}

///|
pub impl ObservableValueCopy for Double with fn copy_value(self) {
  self
}

///|
pub impl ObservableValueCopy for String with fn copy_value(self) {
  self
}

///|
/// Date is an immutable value type, so copying its value preserves value semantics.
pub impl ObservableValueCopy for @time.Date with fn copy_value(self) {
  self
}

///|
/// Observable storage for a value. Each instance has an independent node,
/// including instances initialized from another ObservableValue.
struct ObservableValueImpl[T] {
  mut value : T
  node : Node
}

///|
pub type ObservableValue[T] = ObservableValueImpl[T]

///|
pub fn[T : ObservableValueCopy] ObservableValue::new(
  value : T,
) -> ObservableValue[T] {
  { value: value.copy_value(), node: Node::new(), }
}

///|
pub fn[T : Default + ObservableValueCopy] ObservableValue::new_default() -> ObservableValue[
  T,
] {
  ObservableValue::new(Default::default())
}

///|
pub fn[T : ObservableValueCopy] ObservableValue::new_from(
  other : ObservableValue[T],
) -> ObservableValue[T] {
  ObservableValue::new(other.value)
}

///|
pub impl[T] Observable for ObservableValue[T] with fn node(self) {
  self.node
}

///|
/// Assigns a value and publishes a change even when it compares equal,
/// matching the C++ assignment operators.
pub fn[T : ObservableValueCopy] ObservableValue::set(
  self : ObservableValue[T],
  value : T,
) -> Unit {
  self.value = value.copy_value()
  self.node.touch()
}

///|
pub fn[T : ObservableValueCopy] ObservableValue::set_from(
  self : ObservableValue[T],
  other : ObservableValue[T],
) -> Unit {
  self.set(other.value)
}

///|
pub fn[T : ObservableValueCopy] ObservableValue::value(
  self : ObservableValue[T],
) -> T {
  self.value.copy_value()
}
