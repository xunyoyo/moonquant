///|
test "copy direct registrations without subscribing to the other observer" {
  let input = @observe.Node::new()
  let another_input = @observe.Node::new()
  let other = @observe.Node::new()
  let observer = @observe.Node::new()
  other.register_with(input)
  other.register_with(another_input)
  observer.register_with(input)
  observer.register_with_observables(other)
  let copied = observer.verify()
  observer.register_with_observables(other)
  observer.register_with_observables(observer)
  assert_eq(@observe.current_revision(), copied)
  other.unregister_with_all()
  assert_eq(observer.verify(), copied)
  for dependency in [input, another_input] {
    dependency.touch()
    assert_eq(observer.verify(), @observe.current_revision())
  }
}

///|
test "bulk registration rejects a cycle before adding any dependency" {
  let input = @observe.Node::new()
  let observer = @observe.Node::new()
  let dependent = @observe.Node::new()
  let other = @observe.Node::new()
  dependent.register_with(observer)
  other.register_with(input)
  other.register_with(dependent)
  let before = @observe.current_revision()
  let result = Ok(observer.register_with_observables(other)) catch {
    error => Err(error)
  }
  assert_true(
    result is Err(@base.QlError::Requirement("observable dependency cycle")),
  )
  assert_eq(@observe.current_revision(), before)
  assert_eq(observer.unregister_with(input), 0)
  assert_eq(observer.unregister_with(dependent), 0)
}

///|
test "unregistering dependencies leaves the observer revision unchanged" {
  let first = @observe.Node::new()
  let second = @observe.Node::new()
  let observer = @observe.Node::new()
  let downstream = @observe.Node::new()
  observer.register_with(first)
  observer.register_with(second)
  downstream.register_with(observer)
  let before = downstream.verify()
  assert_eq(observer.unregister_with(first), 1)
  let removed = downstream.verify()
  assert_eq(removed, before)
  assert_eq(observer.unregister_with(first), 0)
  assert_eq(@observe.current_revision(), removed)
  first.touch()
  assert_eq(downstream.verify(), removed)
  second.touch()
  assert_eq(downstream.verify(), @observe.current_revision())
  let before_all = @observe.current_revision()
  observer.unregister_with_all()
  let removed_all = downstream.verify()
  assert_eq(removed_all, before_all)
  observer.unregister_with_all()
  assert_eq(@observe.current_revision(), removed_all)
  second.touch()
  assert_eq(downstream.verify(), removed_all)
}

///|
test "lazy cache survives unregistering an upstream dependency" {
  let source = @observe.Node::new()
  let calculations = Ref(0)
  let cached = @observe.LazyObject::new(fn() {
    calculations.val += 1
    100
  })
  let node = @observe.Observable::node(cached)
  node.register_with(source)
  assert_eq(cached.get(), 100)
  assert_eq(cached.calculation_count(), 1UL)
  assert_eq(node.unregister_with(source), 1)
  assert_eq(cached.get(), 100)
  assert_eq(cached.calculation_count(), 1UL)
  assert_eq(calculations.val, 1)

  let other_source = @observe.Node::new()
  let other_cached = @observe.LazyObject::new(fn() {
    calculations.val += 1
    200
  })
  let other_node = @observe.Observable::node(other_cached)
  other_node.register_with(other_source)
  assert_eq(other_cached.get(), 200)
  other_node.unregister_with_all()
  assert_eq(other_cached.get(), 200)
  assert_eq(other_cached.calculation_count(), 1UL)
  assert_eq(calculations.val, 2)
}

///|
test "observable updates can be deferred or discarded" {
  @observe.ObservableSettings::enable_updates()
  defer @observe.ObservableSettings::enable_updates()
  let value = Ref(100)
  let source = @observe.Node::new()
  let cached = @observe.LazyObject::new(fn() { value.val })
  @observe.Observable::node(cached).register_with(source)
  assert_eq(cached.get(), 100)

  @observe.ObservableSettings::disable_updates(deferred=true)
  assert_false(@observe.ObservableSettings::updates_enabled())
  assert_true(@observe.ObservableSettings::updates_deferred())
  value.val = 101
  source.touch()
  assert_eq(cached.get(), 100)
  @observe.ObservableSettings::enable_updates()
  assert_eq(cached.get(), 101)

  value.val = 102
  source.touch()
  assert_eq(cached.get(), 102)
  @observe.ObservableSettings::disable_updates()
  assert_false(@observe.ObservableSettings::updates_enabled())
  assert_false(@observe.ObservableSettings::updates_deferred())
  value.val = 103
  source.touch()
  assert_eq(cached.get(), 102)
  @observe.ObservableSettings::enable_updates()
  assert_eq(cached.get(), 102)
  assert_true(@observe.ObservableSettings::updates_enabled())
  assert_false(@observe.ObservableSettings::updates_deferred())
}

///|
test "switching from deferred to disabled preserves pending changes" {
  @observe.ObservableSettings::enable_updates()
  defer @observe.ObservableSettings::enable_updates()
  let pending = @observe.Node::new()
  let discarded = @observe.Node::new()
  let start = @observe.current_revision()
  @observe.ObservableSettings::disable_updates(deferred=true)
  pending.touch()
  pending.touch()
  @observe.ObservableSettings::disable_updates(deferred=false)
  discarded.touch()
  assert_eq(@observe.current_revision(), start)
  @observe.ObservableSettings::enable_updates()
  assert_eq(pending.changed_at(), start + 1UL)
  assert_eq(discarded.changed_at(), start)
  assert_eq(@observe.current_revision(), start + 1UL)

  @observe.ObservableSettings::disable_updates(deferred=true)
  pending.touch()
  pending.touch()
  @observe.ObservableSettings::enable_updates()
  assert_eq(pending.changed_at(), start + 2UL)
  assert_eq(discarded.changed_at(), start)
  @observe.ObservableSettings::enable_updates()
  assert_eq(@observe.current_revision(), start + 2UL)
}

///|
test "detaching an upstream source before enabling updates stops propagation" {
  @observe.ObservableSettings::enable_updates()
  defer @observe.ObservableSettings::enable_updates()
  let source = @observe.Node::new()
  let detached = @observe.Node::new()
  let attached = @observe.Node::new()
  detached.register_with(source)
  attached.register_with(source)
  let detached_at = detached.verify()
  let attached_at = attached.verify()

  @observe.ObservableSettings::disable_updates(deferred=true)
  source.touch()
  assert_eq(detached.unregister_with(source), 1)
  assert_eq(attached.verify(), attached_at)
  @observe.ObservableSettings::enable_updates()
  assert_eq(detached.verify(), detached_at)
  assert_true(attached.verify() > attached_at)
  assert_eq(attached.changed_at(), source.changed_at())
}

///|
test "unregistering during deferred updates cancels the observer notification" {
  @observe.ObservableSettings::enable_updates()
  defer @observe.ObservableSettings::enable_updates()
  let value = Ref(100)
  let source_a = @observe.Node::new()
  let source_b = @observe.Node::new()
  let cached = @observe.LazyObject::new(fn() { value.val })
  let node = @observe.Observable::node(cached)
  node.register_with(source_a)
  node.register_with(source_b)
  assert_eq(cached.get(), 100)

  @observe.ObservableSettings::disable_updates(deferred=true)
  value.val = 101
  source_a.touch()
  assert_eq(node.unregister_with(source_b), 1)
  @observe.ObservableSettings::enable_updates()
  assert_eq(cached.get(), 100)
  assert_eq(cached.calculation_count(), 1UL)

  value.val = 102
  source_a.touch()
  assert_eq(cached.get(), 102)
  assert_eq(cached.calculation_count(), 2UL)
}

///|
test "deferred update still recalculates when the observer remains registered" {
  @observe.ObservableSettings::enable_updates()
  defer @observe.ObservableSettings::enable_updates()
  let value = Ref(100)
  let source = @observe.Node::new()
  let cached = @observe.LazyObject::new(fn() { value.val })
  let node = @observe.Observable::node(cached)
  node.register_with(source)
  assert_eq(cached.get(), 100)

  @observe.ObservableSettings::disable_updates(deferred=true)
  value.val = 101
  source.touch()
  @observe.ObservableSettings::enable_updates()
  assert_eq(cached.get(), 101)
  assert_eq(cached.calculation_count(), 2UL)
}

///|
test "deferred notification after unregistering another source is retained" {
  @observe.ObservableSettings::enable_updates()
  defer @observe.ObservableSettings::enable_updates()
  let value = Ref(100)
  let source_a = @observe.Node::new()
  let source_b = @observe.Node::new()
  let cached = @observe.LazyObject::new(fn() { value.val })
  let node = @observe.Observable::node(cached)
  node.register_with(source_a)
  node.register_with(source_b)
  assert_eq(cached.get(), 100)

  @observe.ObservableSettings::disable_updates(deferred=true)
  assert_eq(node.unregister_with(source_b), 1)
  value.val = 101
  source_a.touch()
  @observe.ObservableSettings::enable_updates()
  assert_eq(cached.get(), 101)
  assert_eq(cached.calculation_count(), 2UL)
}

///|
test "unrelated revisions do not deliver a cancelled deferred notification" {
  @observe.ObservableSettings::enable_updates()
  defer @observe.ObservableSettings::enable_updates()
  let value = Ref(100)
  let source_a = @observe.Node::new()
  let source_b = @observe.Node::new()
  let unrelated = @observe.Node::new()
  let cached = @observe.LazyObject::new(fn() { value.val })
  let node = @observe.Observable::node(cached)
  node.register_with(source_a)
  node.register_with(source_b)
  assert_eq(cached.get(), 100)

  @observe.ObservableSettings::disable_updates(deferred=true)
  value.val = 101
  source_a.touch()
  assert_eq(node.unregister_with(source_b), 1)
  @observe.ObservableSettings::enable_updates()
  assert_eq(cached.get(), 100)

  unrelated.touch()
  assert_eq(cached.get(), 100)
  assert_eq(cached.calculation_count(), 1UL)
}

///|
test "cancelling deferred notification preserves an already published change" {
  @observe.ObservableSettings::enable_updates()
  defer @observe.ObservableSettings::enable_updates()
  let value = Ref(100)
  let source = @observe.Node::new()
  let removed = @observe.Node::new()
  let cached = @observe.LazyObject::new(fn() { value.val })
  let node = @observe.Observable::node(cached)
  node.register_with(source)
  node.register_with(removed)
  assert_eq(cached.get(), 100)

  value.val = 101
  source.touch()
  @observe.ObservableSettings::disable_updates(deferred=true)
  assert_eq(node.unregister_with(removed), 1)
  @observe.ObservableSettings::enable_updates()
  assert_eq(cached.get(), 101)
  assert_eq(cached.calculation_count(), 2UL)
}

///|
test "an unrelated change cannot restore a cancelled handle link notification" {
  @observe.ObservableSettings::enable_updates()
  defer @observe.ObservableSettings::enable_updates()
  let value = Ref(100)
  let source = @observe.Node::new()
  let removed = @observe.Node::new()
  let unrelated = @observe.Node::new()
  let handle = @observe.Handle::new(fn(node : @observe.Node) { node })
  let link = @observe.Observable::node(handle)
  handle.link_to(Some(source))
  link.register_with(removed)
  let cached = @observe.LazyObject::new(fn() { value.val })
  @observe.Observable::node(cached).register_with(link)
  assert_eq(cached.get(), 100)

  @observe.ObservableSettings::disable_updates(deferred=true)
  value.val = 101
  source.touch()
  assert_eq(link.unregister_with(removed), 1)
  @observe.ObservableSettings::enable_updates()
  assert_eq(cached.get(), 100)
  unrelated.touch()
  assert_eq(cached.get(), 100)
  assert_eq(cached.calculation_count(), 1UL)

  value.val = 102
  source.touch()
  assert_eq(cached.get(), 102)
  assert_eq(cached.calculation_count(), 2UL)
}

///|
test "a node can forward a deferred change after its own update is cancelled" {
  @observe.ObservableSettings::enable_updates()
  defer @observe.ObservableSettings::enable_updates()
  let value = Ref(100)
  let source = @observe.Node::new()
  let intermediate = @observe.Node::new()
  let removed = @observe.Node::new()
  let cached = @observe.LazyObject::new(fn() { value.val })
  let node = @observe.Observable::node(cached)
  intermediate.register_with(source)
  node.register_with(intermediate)
  node.register_with(removed)
  assert_eq(cached.get(), 100)

  @observe.ObservableSettings::disable_updates(deferred=true)
  value.val = 101
  source.touch()
  intermediate.touch()
  assert_eq(node.unregister_with(removed), 1)
  @observe.ObservableSettings::enable_updates()
  assert_eq(cached.get(), 101)
  assert_eq(cached.calculation_count(), 2UL)
}

///|
test "an explicit deep update invalidates a lazy object while updates are disabled" {
  @observe.ObservableSettings::enable_updates()
  defer @observe.ObservableSettings::enable_updates()
  let value = Ref(100)
  let cached = @observe.LazyObject::new(fn() { value.val })
  let node = @observe.Observable::node(cached)
  assert_eq(cached.get(), 100)
  @observe.ObservableSettings::disable_updates()
  value.val = 101
  node.touch()
  assert_eq(cached.get(), 100)
  node.deep_update()
  assert_eq(cached.get(), 101)
  assert_false(@observe.ObservableSettings::updates_enabled())
}

///|
test "copied handle links and explicit registrations have independent lifetimes" {
  let input = @observe.Node::new()
  let replacement = @observe.Node::new()
  let handle = @observe.Handle::new(fn(node : @observe.Node) { node })
  let node = @observe.Observable::node(handle)
  let observer = @observe.Node::new()
  handle.link_to(Some(input))
  observer.register_with_observables(node)
  node.register_with(input)
  let before = @observe.current_revision()
  assert_eq(node.unregister_with(input), 1)
  assert_eq(@observe.current_revision(), before)
  node.register_with(input)
  node.unregister_with_all()
  assert_eq(node.unregister_with(input), 0)
  assert_eq(@observe.current_revision(), before)
  input.touch()
  assert_eq(node.verify(), @observe.current_revision())
  assert_eq(observer.verify(), @observe.current_revision())
  handle.link_to(Some(replacement))
  let relinked = node.verify()
  input.touch()
  assert_eq(node.verify(), relinked)
  assert_eq(observer.verify(), @observe.current_revision())
  assert_true(physical_equal(handle.get(), replacement))
}
