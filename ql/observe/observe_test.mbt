///|
test "diamond verification and coalesced changes" {
  let source = @observe.Node::new()
  let left = @observe.Node::new()
  let right = @observe.Node::new()
  let root = @observe.Node::new()
  left.register_with(source)
  right.register_with(source)
  root.register_with(left)
  root.register_with(right)
  let original = root.verify()
  assert_eq(root.verify(), original)
  assert_eq(source.verification_count(), 1UL)
  source.touch()
  source.touch()
  assert_eq(root.changed_at(), original)
  assert_eq(root.verify(), @observe.current_revision())
  assert_eq(root.verified_at(), @observe.current_revision())
  assert_eq(source.verification_count(), 2UL)
  assert_eq(left.verification_count(), 2UL)
  assert_eq(right.verification_count(), 2UL)
  assert_eq(root.verification_count(), 2UL)
  assert_true((Some(source.register_with(root)) catch { _ => None }) is None)
  let revision = @observe.current_revision()
  root.register_with(right)
  assert_eq(@observe.current_revision(), revision)
}

///|
test "handle relinks atomically and ignores its old dependency" {
  let first = @observe.Node::new()
  let second = @observe.Node::new()
  let independent = @observe.Node::new()
  let handle = @observe.Handle::new(fn(node : @observe.Node) { node })
  let handle_node = @observe.Observable::node(handle)
  let observer = @observe.Node::new()
  observer.register_with(handle_node)
  assert_true((Some(handle.get()) catch { _ => None }) is None)
  handle.link_to(Some(first))
  assert_true(physical_equal(handle.get(), first))
  handle_node.register_with(independent)
  handle.link_to(Some(second))
  let relinked = observer.verify()
  first.touch()
  assert_eq(observer.verify(), relinked)
  independent.touch()
  assert_eq(observer.verify(), @observe.current_revision())
  assert_true(
    (Some(handle.link_to(Some(observer))) catch { _ => None }) is None,
  )
  assert_true(physical_equal(handle.get(), second))
  second.touch()
  assert_eq(observer.verify(), @observe.current_revision())
  handle.link_to(None)
  assert_true((Some(handle.get()) catch { _ => None }) is None)
  let unlinked = observer.verify()
  second.touch()
  assert_eq(observer.verify(), unlinked)
  independent.touch()
  assert_eq(observer.verify(), @observe.current_revision())
}

///|
test "handle relinking preserves explicit registration of the old link" {
  for register_before_link in [true, false] {
    let first = @observe.Node::new()
    let second = @observe.Node::new()
    let value = Ref(100)
    let handle = @observe.Handle::new(fn(node : @observe.Node) { node })
    let handle_node = @observe.Observable::node(handle)
    if register_before_link {
      handle_node.register_with(first)
    }
    handle.link_to(Some(first))
    if !register_before_link {
      let revision = @observe.current_revision()
      handle_node.register_with(first)
      assert_eq(@observe.current_revision(), revision)
    }
    handle.link_to(Some(second))
    let cached = @observe.LazyObject::new(fn() raise {
      assert_true(physical_equal(handle.get(), second))
      value.val
    })
    @observe.Observable::node(cached).register_with(handle_node)
    assert_eq(cached.get(), 100)
    value.val = 101
    first.touch()
    assert_eq(cached.get(), 101)
    assert_eq(cached.calculation_count(), 2UL)
  }
}

///|
test "relinkable handles remain substitutable and shared with handle views" {
  let first = @observe.Node::new()
  let second = @observe.Node::new()
  let relinkable = @observe.RelinkableHandle::new(fn(node : @observe.Node) {
    node
  })
  let downstream : @observe.Handle[@observe.Node] = relinkable
  let observer = @observe.Node::new()
  observer.register_with(@observe.Observable::node(downstream))

  assert_true(downstream.empty())
  relinkable.link_to(Some(first))
  assert_true(physical_equal(downstream.get(), first))
  let first_revision = observer.verify()

  relinkable.link_to(Some(second))
  assert_true(physical_equal(downstream.get(), second))
  assert_true(observer.verify() > first_revision)
  let second_revision = observer.verify()
  second.touch()
  assert_true(observer.verify() > second_revision)

  relinkable.reset()
  assert_true(downstream.empty())
}

///|
test "observable value reads and copies own independent arrays" {
  let value = @observe.ObservableValue::new([1])
  let cached = @observe.LazyObject::new(fn() { value.value()[0] })
  @observe.Observable::node(cached).register_with(
    @observe.Observable::node(value),
  )
  assert_eq(cached.get(), 1)

  let extracted = value.value()
  extracted[0] = 2
  assert_eq(value.value()[0], 1)
  assert_eq(cached.get(), 1)

  let copied = @observe.ObservableValue::new_from(value)
  let assigned = @observe.ObservableValue::new([0])
  assigned.set_from(value)
  let copied_array = copied.value()
  let assigned_array = assigned.value()
  copied_array[0] = 3
  assigned_array[0] = 4
  assert_eq(value.value()[0], 1)
  assert_eq(copied.value()[0], 1)
  assert_eq(assigned.value()[0], 1)
}

///|
test "observable value supports immutable time dates" {
  let date = @time.Date::new(2026, 1, 2)
  let value = @observe.ObservableValue::new(date)
  assert_true(value.value() == date)
}

///|
test "failed cached calculation can be retried in the same revision" {
  let attempts = Ref(0)
  let cached = @observe.LazyObject::new(fn() raise {
    attempts.val += 1
    if attempts.val == 1 {
      @base.ql_fail("try again")
    }
    42
  })
  assert_true((Some(cached.get()) catch { _ => None }) is None)
  assert_eq(cached.get(), 42)
  assert_eq(cached.get(), 42)
  assert_eq(attempts.val, 2)
  assert_eq(cached.calculation_count(), 1UL)
  assert_eq(@observe.Observable::node(cached).verification_count(), 1UL)
}

///|
test "lazy recalculation can read its previous successful value" {
  let source = @observe.Node::new()
  let read_previous : Ref[() -> Int32 raise] = Ref(fn() { 100 })
  let cached = @observe.LazyObject::new(fn() raise { (read_previous.val)() })
  @observe.Observable::node(cached).register_with(source)
  assert_eq(cached.get(), 100)
  read_previous.val = fn() raise {
    let previous = cached.get()
    assert_eq(previous, 100)
    previous + 1
  }
  source.touch()
  assert_eq(cached.get(), 101)
  assert_eq(cached.get(), 101)
  assert_eq(cached.calculation_count(), 2UL)
}

///|
test "first lazy calculation can read its initial value" {
  let object : Ref[@observe.LazyObject[Int32]?] = Ref(None)
  let cached = @observe.LazyObject::new_with_initial(100, fn() raise {
    let previous = object.val.unwrap().get()
    assert_eq(previous, 100)
    previous + 1
  })
  object.val = Some(cached)
  assert_eq(cached.calculation_count(), 0UL)
  assert_eq(cached.get(), 101)
  assert_eq(cached.get(), 101)
  assert_eq(cached.calculation_count(), 1UL)
}

///|
test "settings restoration is nested and survives errors" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(
      evaluation_date=None,
      include_reference_date_events=false,
      include_todays_cash_flows=None,
      enforces_todays_historic_fixings=false,
    )
    let date = @time.Date::new(2026, 1, 1)
    let original = @observe.Settings::node().verify()
    let result : Result[Unit, Error] = Ok(
      @observe.with_saved_settings(fn() raise {
        @observe.Settings::set(
          evaluation_date=Some(date),
          include_reference_date_events=true,
          include_todays_cash_flows=Some(false),
          enforces_todays_historic_fixings=true,
        )
        @observe.with_saved_settings(fn() {
          @observe.Settings::set(evaluation_date=None)
        })
        let current = @observe.Settings::current()
        assert_true(current.evaluation_date() == Some(date))
        assert_true(current.include_reference_date_events())
        assert_eq(current.include_todays_cash_flows(), Some(false))
        assert_true(current.enforces_todays_historic_fixings())
        @base.ql_fail("restore settings")
      }),
    ) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.QlError::Failure(_)))
    let restored = @observe.Settings::current()
    assert_true(restored.evaluation_date() is None)
    assert_false(restored.include_reference_date_events())
    assert_eq(restored.include_todays_cash_flows(), None)
    assert_false(restored.enforces_todays_historic_fixings())
    assert_true(@observe.Settings::node().verify() > original)
  })
}
