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
struct Node {
  dependencies : Array[Node]
  mut linked_dependency : Node?
  mut changed_at : UInt64
  mut verified_at : UInt64
  mut verification_count : UInt64
}

///|
pub fn Node::new() -> Node {
  {
    dependencies: [],
    linked_dependency: None,
    changed_at: current_revision(),
    verified_at: 0UL,
    verification_count: 0UL,
  }
}

///|
pub fn Node::touch(self : Node) -> Unit {
  revision.val += 1UL
  self.changed_at = current_revision()
}

///|
pub fn Node::changed_at(self : Node) -> UInt64 {
  self.changed_at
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
pub fn Node::register_with(
  self : Node,
  dependency : Node,
) -> Unit raise @base.QlError {
  if self.dependencies.any(fn(node) { physical_equal(node, dependency) }) {
    return
  }
  // Keep the explicit registration when the handle is later relinked.
  if self.linked_dependency is Some(linked) &&
    physical_equal(linked, dependency) {
    self.dependencies.push(dependency)
    return
  }
  self.check_dependency(dependency)
  self.dependencies.push(dependency)
  self.touch()
}

///|
pub fn Node::verify(self : Node) -> UInt64 {
  let now = current_revision()
  if self.verified_at != now {
    if self.linked_dependency is Some(dependency) {
      let changed_at = dependency.verify()
      if changed_at > self.changed_at {
        self.changed_at = changed_at
      }
    }
    for dependency in self.dependencies {
      let changed_at = dependency.verify()
      if changed_at > self.changed_at {
        self.changed_at = changed_at
      }
    }
    self.verified_at = now
    self.verification_count += 1UL
  }
  self.changed_at
}

///|
pub(open) trait Observable {
  fn node(Self) -> Node
}
