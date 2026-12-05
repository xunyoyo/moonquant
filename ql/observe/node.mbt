// Ported from QuantLib v1.44 `ql/patterns/observable.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2011, 2012 Ferdinando Ametrano
// Copyright (C) 2013 Chris Higgs
// Copyright (C) 2015 Klaus Spanderen

///|
let revision : Ref[UInt64] = Ref(1UL)

///|
pub fn current_revision() -> UInt64 {
  revision.val
}

///|
/// Stores an observer's upstream registrations and cached revision stamps.
struct Node {
  mut dependencies : Array[Node]
  mut linked_dependency : Node?
  mut immediate_at : UInt64
  mut deferred_update : DeferredUpdate?
  mut pending_update_order : UInt64
  mut cancelled_deferred_through : UInt64
  mut verified_at : UInt64
  mut verification_count : UInt64
}

///|
/// Observer state is represented by its pull node in this port.
pub type Observer = Node

///|
pub fn Node::new() -> Node {
  {
    dependencies: [],
    linked_dependency: None,
    immediate_at: current_revision(),
    deferred_update: None,
    pending_update_order: 0UL,
    cancelled_deferred_through: 0UL,
    verified_at: 0UL,
    verification_count: 0UL,
  }
}

///|
/// Publishes a change for the next pull, subject to the current update mode.
/// This is the graph equivalent of `Observable::notifyObservers`.
pub fn Node::touch(self : Node) -> Unit {
  publish_update(self)
}

///|
/// Explicitly invalidates this node even when ordinary updates are disabled.
/// Dependents see the new revision on their next read.
pub fn Node::deep_update(self : Node) -> Unit {
  revision.val += 1UL
  self.immediate_at = current_revision()
}

///|
pub fn Node::changed_at(self : Node) -> UInt64 {
  match self.deferred_update {
    Some(update) => self.immediate_at.max(update.revision)
    None => self.immediate_at
  }
}

///|
pub fn Node::verified_at(self : Node) -> UInt64 {
  self.verified_at
}

///|
pub fn Node::verification_count(self : Node) -> UInt64 {
  self.verification_count
}

///|
fn Node::check_dependency(
  self : Node,
  dependency : Node,
) -> Unit raise @base.QlError {
  let pending = [dependency]
  let visited : Array[Node] = []
  while pending.pop() is Some(node) {
    @base.ql_require(!physical_equal(node, self), "observable dependency cycle")
    if !visited.any(fn(prior) { physical_equal(prior, node) }) {
      visited.push(node)
      for upstream in node.dependencies {
        pending.push(upstream)
      }
      if node.linked_dependency is Some(upstream) {
        pending.push(upstream)
      }
    }
  }
}

///|
fn Node::has_registration(self : Node, dependency : Node) -> Bool {
  self.dependencies.any(fn(node) { physical_equal(node, dependency) })
}

///|
fn Node::is_linked_to(self : Node, dependency : Node) -> Bool {
  self.linked_dependency is Some(linked) && physical_equal(linked, dependency)
}

///|
/// Registers an upstream dependency by identity. Duplicate registrations
/// leave the revision unchanged. A cycle raises `QlError::Requirement`.
pub fn Node::register_with(
  self : Node,
  dependency : Node,
) -> Unit raise @base.QlError {
  if self.has_registration(dependency) {
    return
  }
  // Keep the explicit registration when the handle is later relinked.
  if self.is_linked_to(dependency) {
    self.dependencies.push(dependency)
    return
  }
  self.check_dependency(dependency)
  self.dependencies.push(dependency)
  self.touch()
}

///|
/// Registers with the other node's current direct dependencies, including its
/// current handle link if present. If any registration would create a cycle,
/// the entire operation raises `QlError::Requirement` before changing the graph.
///
/// ```mbt check
/// test {
///   let quote = @observe.Node::new()
///   let curve = @observe.Node::new()
///   let instrument = @observe.Node::new()
///   curve.register_with(quote)
///   instrument.register_with_observables(curve)
///   quote.touch()
///   assert_eq(instrument.verify(), @observe.current_revision())
///   assert_eq(instrument.unregister_with(quote), 1)
///   instrument.unregister_with_all()
/// }
/// ```
pub fn Node::register_with_observables(
  self : Node,
  other : Node,
) -> Unit raise @base.QlError {
  if physical_equal(self, other) {
    return
  }
  let additions = other.dependencies.filter(fn(dependency) {
    !self.has_registration(dependency)
  })
  if other.linked_dependency is Some(linked) &&
    !other.has_registration(linked) &&
    !self.has_registration(linked) {
    additions.push(linked)
  }
  for dependency in additions {
    self.check_dependency(dependency)
  }
  self.dependencies.append(additions)
  if additions.any(fn(dependency) { !self.is_linked_to(dependency) }) {
    self.touch()
  }
}

///|
/// Removes an explicit registration and returns 1 if it existed or 0 otherwise.
/// A handle's current link is managed separately by `Handle::link_to`.
pub fn Node::unregister_with(self : Node, dependency : Node) -> Int32 {
  ObservableSettings::unregister_deferred_observer(self)
  for index, node in self.dependencies {
    if physical_equal(node, dependency) {
      ignore(self.dependencies.remove(index))
      // The unused array slots can still hold upstream references.
      self.dependencies.shrink_to_fit()
      return 1
    }
  }
  0
}

///|
/// Removes all explicit registrations. A handle keeps its current link.
pub fn Node::unregister_with_all(self : Node) -> Unit {
  if self.dependencies.length() > 0 {
    ObservableSettings::unregister_deferred_observer(self)
  }
  self.dependencies = []
}

///|
fn Node::commit_deferred_update(self : Node) -> Unit {
  revision.val += 1UL
  self.deferred_update = Some({
    order: self.pending_update_order,
    revision: current_revision(),
  })
  self.pending_update_order = 0UL
}

///|
/// A deferred update received from upstream is forwarded immediately once
/// updates are enabled. Only this source's own queued update can be cancelled
/// by one of its observers.
fn Node::revision_for_observer(
  self : Node,
  cancelled_through : UInt64,
) -> UInt64 {
  let latest = self.verify()
  if self.deferred_update is Some(update) && update.order <= cancelled_through {
    self.immediate_at
  } else {
    latest
  }
}

///|
/// Pulls the newest upstream revision once per global revision.
pub fn Node::verify(self : Node) -> UInt64 {
  let now = current_revision()
  if self.verified_at != now {
    if self.linked_dependency is Some(dependency) {
      let changed_at = dependency.revision_for_observer(
        self.cancelled_deferred_through,
      )
      self.immediate_at = self.immediate_at.max(changed_at)
    }
    for dependency in self.dependencies {
      let changed_at = dependency.revision_for_observer(
        self.cancelled_deferred_through,
      )
      self.immediate_at = self.immediate_at.max(changed_at)
    }
    self.verified_at = now
    self.verification_count += 1UL
  }
  self.changed_at()
}

///|
pub(open) trait Observable {
  fn node(Self) -> Node
}
