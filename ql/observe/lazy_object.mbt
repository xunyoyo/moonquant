// Ported from QuantLib v1.44 ql/patterns/lazyobject.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl

///|
/// Shared state for a lazy calculation. This is the protected state of the
/// C++ abstract base class, exposed for implementations in other packages.
pub struct LazyObjectBase {
  priv node : Node
  priv mut calculated_at : UInt64?
  priv mut calculating : Bool
  priv mut calculated : Bool
  priv mut frozen : Bool
  priv mut failed : Bool
  priv mut always_forward : Bool
  priv mut updating : Bool
  priv mut calculation_count : UInt64
}

///|
/// Per-session defaults for newly created lazy objects.
pub struct LazyObjectDefaults {
  forwards_all_notifications : Ref[Bool]
}

///|
let lazy_object_defaults : LazyObjectDefaults = {
  // QL_FASTER_LAZY_OBJECTS is enabled by default in QuantLib v1.44.
  forwards_all_notifications: Ref(false),
}

///|
pub fn LazyObjectDefaults::instance() -> LazyObjectDefaults {
  lazy_object_defaults
}

///|
pub fn LazyObjectDefaults::forward_first_notification_only(
  self : LazyObjectDefaults,
) -> Unit {
  self.forwards_all_notifications.val = false
}

///|
pub fn LazyObjectDefaults::always_forward_notifications(
  self : LazyObjectDefaults,
) -> Unit {
  self.forwards_all_notifications.val = true
}

///|
pub fn LazyObjectDefaults::forwards_all_notifications(
  self : LazyObjectDefaults,
) -> Bool {
  self.forwards_all_notifications.val
}

///|
/// Creates shared lazy-object state.
pub fn LazyObjectBase::new() -> LazyObjectBase {
  {
    node: Node::new(),
    calculated_at: None,
    calculating: false,
    calculated: false,
    frozen: false,
    failed: false,
    always_forward: LazyObjectDefaults::instance().forwards_all_notifications(),
    updating: false,
    calculation_count: 0UL,
  }
}

///|
/// Returns the node used for observable registration.
pub fn LazyObjectBase::node(self : LazyObjectBase) -> Node {
  self.node
}

///|
/// Reports whether the cache is valid against registered dependencies and
/// explicit revisions published by this object's own node.
pub fn LazyObjectBase::is_calculated(self : LazyObjectBase) -> Bool {
  if self.calculated &&
    self.calculated_at is Some(cached_at) &&
    self.node.verify() > cached_at {
    self.calculated = false
  }
  self.calculated
}

///|
/// Sets the calculated status. A true status applies to the current observed
/// revision, including an explicit update to this object's own node.
pub fn LazyObjectBase::set_calculated(
  self : LazyObjectBase,
  calculated : Bool,
) -> Unit {
  self.calculated = calculated
  if calculated {
    self.calculated_at = Some(self.node.verify())
  }
}

///|
/// Marks this object frozen. Downstream observers then see only this object's
/// own revision until it is unfrozen.
pub fn LazyObjectBase::freeze(self : LazyObjectBase) -> Unit {
  self.frozen = true
  self.node.suppress_forwarding(true)
}

///|
/// Clears the frozen state and notifies downstream observers once.
pub fn LazyObjectBase::unfreeze(self : LazyObjectBase) -> Unit {
  if self.frozen {
    self.frozen = false
    self.node.suppress_forwarding(false)
    let was_calculated = self.is_calculated()
    self.node.notify()
    if was_calculated {
      self.calculated_at = Some(self.node.verify())
    }
  }
}

///|
/// Selects first-notification forwarding for this object.
pub fn LazyObjectBase::forward_first_notification_only(
  self : LazyObjectBase,
) -> Unit {
  self.always_forward = false
}

///|
/// Selects forwarding of every notification for this object.
pub fn LazyObjectBase::always_forward_notifications(
  self : LazyObjectBase,
) -> Unit {
  self.always_forward = true
}

///|
/// Handles an upstream update. Recursive notification loops are ignored by
/// default, matching the default-disabled QL_THROW_IN_CYCLES setting.
pub fn LazyObjectBase::update(self : LazyObjectBase) -> Unit {
  if self.updating {
    return
  }
  self.updating = true
  defer {
    self.updating = false
  }
  if self.calculated || self.failed || self.always_forward {
    self.calculated = false
    self.failed = false
    if !self.frozen {
      self.node.notify()
    }
  }
}

///|
/// Executes the C++ protected `calculate` routine around a concrete
/// calculation callback.
pub fn LazyObjectBase::calculate(
  self : LazyObjectBase,
  perform_calculations : () -> Unit raise,
) -> Unit raise {
  if self.calculating {
    return
  }
  let observed_revision = self.node.verify()
  if self.calculated &&
    self.calculated_at is Some(cached_at) &&
    observed_revision > cached_at {
    self.calculated = false
  }
  if self.calculated || self.frozen {
    return
  }
  self.calculated = true
  self.calculating = true
  self.calculated_at = Some(observed_revision)
  defer {
    self.calculating = false
  }
  try {
    perform_calculations()
    self.failed = false
  } catch {
    error => {
      self.calculated = false
      self.failed = true
      raise error
    }
  }
  self.calculation_count += 1UL
}

///|
/// Recalculates and publishes a notification. The callback is supplied by
/// the implementation so trait overrides remain dynamically dispatched.
pub fn LazyObjectBase::recalculate(
  self : LazyObjectBase,
  calculate : () -> Unit raise,
) -> Unit raise {
  let was_frozen = self.frozen
  // A bond helper can explicitly reprice the bond during curve fitting.
  // Its nested calculation has its own reentry guard and revision snapshot.
  let was_calculating = self.calculating
  let outer_revision = self.calculated_at
  self.calculating = false
  defer {
    self.calculating = was_calculating
    if was_calculating {
      self.calculated_at = outer_revision
    }
  }
  self.calculated = false
  self.frozen = false
  self.node.suppress_forwarding(false)
  self.failed = false
  calculate() catch {
    error => {
      self.frozen = was_frozen
      self.node.suppress_forwarding(was_frozen)
      self.node.notify()
      raise error
    }
  }
  self.frozen = was_frozen
  self.node.suppress_forwarding(was_frozen)
  let was_calculated = self.is_calculated()
  self.node.notify()
  if was_calculated {
    self.calculated_at = Some(self.node.verify())
  }
}

///|
/// Abstract lazy calculation interface. `base` stores the C++ protected
/// state, `perform_calculations` supplies the pure virtual calculation, and
/// `calculate` is overridable before delegating to `base().calculate(...)`.
pub(open) trait LazyObjectBehavior: Observable {
  fn base(self : Self) -> LazyObjectBase
  fn perform_calculations(self : Self) -> Unit raise
  fn calculate(self : Self) -> Unit raise = _
  fn recalculate(self : Self) -> Unit raise = _
  fn is_calculated(self : Self) -> Bool = _
  fn set_calculated(self : Self, calculated : Bool) -> Unit = _
  fn freeze(self : Self) -> Unit = _
  fn unfreeze(self : Self) -> Unit = _
  fn forward_first_notification_only(self : Self) -> Unit = _
  fn always_forward_notifications(self : Self) -> Unit = _
  fn update(self : Self) -> Unit = _
  // QuantLib Observer::deepUpdate is virtual and defaults to update().
  fn deep_update(self : Self) -> Unit = _
}

///|
impl LazyObjectBehavior with fn calculate(self) {
  self.base().calculate(fn() raise { self.perform_calculations() })
}

///|
impl LazyObjectBehavior with fn recalculate(self) {
  self.base().recalculate(fn() raise { self.calculate() })
}

///|
impl LazyObjectBehavior with fn is_calculated(self) {
  self.base().is_calculated()
}

///|
impl LazyObjectBehavior with fn set_calculated(self, calculated) {
  self.base().set_calculated(calculated)
}

///|
impl LazyObjectBehavior with fn freeze(self) {
  self.base().freeze()
}

///|
impl LazyObjectBehavior with fn unfreeze(self) {
  self.base().unfreeze()
}

///|
impl LazyObjectBehavior with fn forward_first_notification_only(self) {
  self.base().forward_first_notification_only()
}

///|
impl LazyObjectBehavior with fn always_forward_notifications(self) {
  self.base().always_forward_notifications()
}

///|
impl LazyObjectBehavior with fn update(self) {
  self.base().update()
}

///|
impl LazyObjectBehavior with fn deep_update(self) {
  self.update()
}

///|
struct LazyObject[T] {
  base : LazyObjectBase
  mut value : T?
  perform_calculations : () -> T raise
}

///|
pub fn[T] LazyObject::new(
  perform_calculations : () -> T raise,
) -> LazyObject[T] {
  { base: LazyObjectBase::new(), value: None, perform_calculations, }
}

///|
pub fn[T] LazyObject::new_with_initial(
  initial : T,
  perform_calculations : () -> T raise,
) -> LazyObject[T] {
  { base: LazyObjectBase::new(), value: Some(initial), perform_calculations, }
}

///|
pub impl[T] Observable for LazyObject[T] with fn node(self) {
  self.base.node()
}

///|
pub impl[T] LazyObjectBehavior for LazyObject[T] with fn base(self) {
  self.base
}

///|
pub impl[T] LazyObjectBehavior for LazyObject[T] with fn perform_calculations(
  self,
) {
  self.value = Some((self.perform_calculations)())
}

///|
pub fn[T] LazyObject::calculation_count(self : LazyObject[T]) -> UInt64 {
  self.base.calculation_count
}

///|
pub fn[T] LazyObject::get(self : LazyObject[T]) -> T raise {
  if self.base.calculating {
    match self.value {
      Some(value) => return value
      None => @base.ql_fail("reentrant lazy read has no initial value")
    }
  }
  let _ = self.base.node.dependency_revision()
  if self.base.frozen {
    match self.value {
      Some(value) => return value
      None => @base.ql_fail("frozen lazy object has no cached value")
    }
  }
  if !self.base.is_calculated() {
    self.calculate()
  }
  match self.value {
    Some(value) => value
    None => @base.ql_fail("lazy calculation produced no cached value")
  }
}

///|
pub fn[T] LazyObject::calculate(self : LazyObject[T]) -> Unit raise {
  self.base.calculate(fn() raise {
    self.value = Some((self.perform_calculations)())
  })
}

///|
pub fn[T] LazyObject::is_calculated(self : LazyObject[T]) -> Bool {
  self.base.is_calculated()
}

///|
pub fn[T] LazyObject::set_calculated(
  self : LazyObject[T],
  calculated : Bool,
) -> Unit {
  self.base.set_calculated(calculated)
}

///|
pub fn[T] LazyObject::freeze(self : LazyObject[T]) -> Unit {
  self.base.freeze()
}

///|
pub fn[T] LazyObject::unfreeze(self : LazyObject[T]) -> Unit {
  self.base.unfreeze()
}

///|
pub fn[T] LazyObject::forward_first_notification_only(
  self : LazyObject[T],
) -> Unit {
  self.base.forward_first_notification_only()
}

///|
pub fn[T] LazyObject::always_forward_notifications(
  self : LazyObject[T],
) -> Unit {
  self.base.always_forward_notifications()
}

///|
pub fn[T] LazyObject::update(self : LazyObject[T]) -> Unit {
  self.base.update()
}

///|
pub fn[T] LazyObject::recalculate(self : LazyObject[T]) -> Unit raise {
  self.base.recalculate(fn() raise { self.calculate() })
}
