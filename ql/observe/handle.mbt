// Ported from QuantLib v1.44 `ql/handle.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl

///|
struct Handle[T] {
  node : Node
  node_of : (T) -> Node
  mut link : T?
}

///|
pub fn[T] Handle::new(node_of : (T) -> Node) -> Handle[T] {
  { node: Node::new(), node_of, link: None, }
}

///|
pub impl[T] Observable for Handle[T] with fn node(self) {
  self.node
}

///|
pub fn[T] Handle::link_to(
  self : Handle[T],
  link : T?,
) -> Unit raise @base.QlError {
  match (self.link, link) {
    (None, None) => return
    (Some(old), Some(new)) if physical_equal(old, new) => return
    _ => ()
  }
  let dependency = link.map(self.node_of)
  if dependency is Some(node) {
    self.node.check_dependency(node)
  }
  if self.node.linked_dependency is Some(previous) &&
    !(dependency is Some(next) && physical_equal(previous, next)) &&
    !self.node.has_registration(previous) {
    ObservableSettings::unregister_deferred_observer(self.node)
  }
  self.node.linked_dependency = dependency
  self.link = link
  self.node.touch()
}

///|
pub fn[T] Handle::get(self : Handle[T]) -> T raise @base.QlError {
  ignore(self.node.verify())
  match self.link {
    Some(link) => link
    None => @base.ql_fail("empty handle")
  }
}
