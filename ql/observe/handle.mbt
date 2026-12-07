// Ported from QuantLib v1.44 `ql/handle.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl

///|
/// Shared link state corresponding to the protected nested C++ Handle::Link.
priv struct Link[T] {
  node : Node
  node_of : (T) -> Node
  mut link : T?
  mut register_as_observer : Bool
  mut on_relink : Array[(Bool) -> Unit]?
}

///|
struct Handle[T] {
  link : Link[T]
}

///|
/// D0051 approves using one shared type for Handle and RelinkableHandle so
/// the existing SimpleQuote caller can keep using Handle::new and link_to.
/// This allows C++ Handle to relink. Move that caller to RelinkableHandle and
/// split the public types in a separate task.
pub type RelinkableHandle[T] = Handle[T]

///|
pub fn[T] Handle::new(node_of : (T) -> Node) -> Handle[T] {
  {
    link: {
      node: Node::new(),
      node_of,
      link: None,
      register_as_observer: true,
      on_relink: None,
    },
  }
}

///|
pub impl[T] Observable for Handle[T] with fn node(self) {
  self.link.node
}

///|
/// Relinks the handle. Passing `register_as_observer=false` disables change
/// propagation from the linked object, matching QuantLib's non-owning escape.
pub fn[T] Handle::link_to(
  self : Handle[T],
  link : T?,
  register_as_observer~ : Bool = true,
) -> Unit raise @base.QlError {
  self.link.link_to(link, register_as_observer)
}

///|
pub fn[T] RelinkableHandle::reset(
  self : RelinkableHandle[T],
) -> Unit raise @base.QlError {
  self.link.link_to(None, true)
}

///|
pub fn[T] Handle::get(self : Handle[T]) -> T raise @base.QlError {
  self.link.get()
}

///|
pub fn[T] Handle::empty(self : Handle[T]) -> Bool {
  self.link.link is None
}

///|
/// Adds a callback for a committed relink and returns the current observer
/// flag. Each invocation receives the committed flag. Callbacks live with
/// the shared handle and must avoid relinking that handle recursively.
pub fn[T] Handle::add_on_relink(
  self : Handle[T],
  callback : (Bool) -> Unit,
) -> Bool {
  match self.link.on_relink {
    Some(callbacks) => callbacks.push(callback)
    None => self.link.on_relink = Some([callback])
  }
  self.link.register_as_observer
}

///|
pub fn[T] Handle::clear_on_relink(self : Handle[T]) -> Unit {
  self.link.on_relink = None
}

///|
fn[T] Link::get(self : Link[T]) -> T raise @base.QlError {
  ignore(self.node.verify())
  match self.link {
    Some(link) => link
    None => @base.ql_fail("empty handle")
  }
}

///|
fn[T] Link::link_to(
  self : Link[T],
  link : T?,
  register_as_observer : Bool,
) -> Unit raise @base.QlError {
  let same_link = match (self.link, link) {
    (None, None) => true
    (Some(old), Some(new)) => physical_equal(old, new)
    _ => false
  }
  if same_link && self.register_as_observer == register_as_observer {
    return
  }
  let dependency = if register_as_observer {
    link.map(self.node_of)
  } else {
    None
  }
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
  self.register_as_observer = register_as_observer
  if self.on_relink is Some(callbacks) {
    for callback in callbacks.copy() {
      callback(register_as_observer)
    }
  }
  self.node.touch()
}
