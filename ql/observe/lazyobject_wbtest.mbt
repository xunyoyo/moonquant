///|
struct LazyObjectOverrideTest {
  base : LazyObjectBase
  mut value : Int32
  mut override_count : Int32
  mut update_count : Int32
}

///|
impl Observable for LazyObjectOverrideTest with fn node(self) {
  self.base.node()
}

///|
impl LazyObjectBehavior for LazyObjectOverrideTest with fn base(self) {
  self.base
}

///|
impl LazyObjectBehavior for LazyObjectOverrideTest with fn perform_calculations(
  self,
) {
  self.value += 1
}

///|
impl LazyObjectBehavior for LazyObjectOverrideTest with fn calculate(self) {
  self.override_count += 1
  self.base.calculate(fn() { LazyObjectBehavior::perform_calculations(self) })
}

///|
impl LazyObjectBehavior for LazyObjectOverrideTest with fn update(self) {
  self.update_count += 1
  self.base.update()
}

///|
struct LazyObjectDeepUpdateOverrideTest {
  base : LazyObjectBase
  mut deep_update_count : Int32
}

///|
impl Observable for LazyObjectDeepUpdateOverrideTest with fn node(self) {
  self.base.node()
}

///|
impl LazyObjectBehavior for LazyObjectDeepUpdateOverrideTest with fn base(self) {
  self.base
}

///|
impl LazyObjectBehavior for LazyObjectDeepUpdateOverrideTest with fn perform_calculations(
  _self,
) {

}

///|
impl LazyObjectBehavior for LazyObjectDeepUpdateOverrideTest with fn deep_update(
  self,
) {
  self.deep_update_count += 1
}

///|
test "lazy calculate is reentrant before a first result exists" {
  let object : Ref[LazyObject[Int32]?] = Ref(None)
  let calls = Ref(0)
  let cached = LazyObject::new(fn() raise {
    calls.val += 1
    object.val.unwrap().calculate()
    42
  })
  object.val = Some(cached)
  cached.calculate()
  assert_eq(calls.val, 1)
  assert_eq(cached.get(), 42)
}

///|
test "lazy calculate checks dependencies and records the pre-calculation revision" {
  let source = ObservableValue::new(1)
  let first_run = Ref(true)
  let cached = LazyObject::new(fn() {
    let value = source.value()
    if first_run.val {
      first_run.val = false
      source.set(2)
    }
    value
  })
  Observable::node(cached).register_with(Observable::node(source))
  cached.calculate()
  assert_eq(cached.get(), 2)
  assert_eq(cached.calculation_count(), 2UL)
  source.set(3)
  cached.calculate()
  assert_eq(cached.get(), 3)
  assert_eq(cached.calculation_count(), 3UL)
}

///|
test "lazy calculate ignores reentry and recalculates after an in-flight dependency update" {
  let source = ObservableValue::new(1)
  let first_run = Ref(true)
  let object : Ref[LazyObject[Int32]?] = Ref(None)
  let cached = LazyObject::new(fn() {
    let value = source.value()
    if first_run.val {
      first_run.val = false
      source.set(2)
      object.val.unwrap().calculate()
    }
    value
  })
  object.val = Some(cached)
  Observable::node(cached).register_with(Observable::node(source))

  cached.calculate()
  assert_eq(cached.calculation_count(), 1UL)
  assert_false(cached.is_calculated())
  cached.calculate()
  assert_eq(cached.get(), 2)
  assert_eq(cached.calculation_count(), 2UL)
}

///|
test "freezing before the first calculation keeps it uncalculated" {
  let calls = Ref(0)
  let cached = LazyObject::new(fn() {
    calls.val += 1
    42
  })
  cached.freeze()
  cached.calculate()
  assert_eq(calls.val, 0)
  assert_false(cached.is_calculated())
}

///|
test "frozen lazy objects suppress downstream revisions and retain caches after notifications" {
  let source = ObservableValue::new(1)
  let middle_count = Ref(0)
  let downstream_count = Ref(0)
  let middle = LazyObject::new(fn() {
    middle_count.val += 1
    source.value()
  })
  let downstream = LazyObject::new(fn() {
    downstream_count.val += 1
    middle.get() * 2
  })
  Observable::node(middle).register_with(Observable::node(source))
  Observable::node(downstream).register_with(Observable::node(middle))
  assert_eq(downstream.get(), 2)
  middle.freeze()
  source.set(2)
  assert_eq(downstream.get(), 2)
  assert_eq(middle_count.val, 1)
  assert_eq(downstream_count.val, 1)
  middle.unfreeze()
  assert_eq(downstream.get(), 4)
  assert_eq(middle_count.val, 2)
  assert_eq(downstream_count.val, 2)
}

///|
test "freezing preserves dependency revisions observed before the freeze" {
  let source = ObservableValue::new(1)
  let middle = LazyObject::new(fn() { source.value() })
  let downstream = LazyObject::new(fn() { middle.get() })
  Observable::node(middle).register_with(Observable::node(source))
  Observable::node(downstream).register_with(Observable::node(middle))

  assert_eq(downstream.get(), 1)
  source.set(2)
  assert_eq(middle.get(), 2)
  middle.freeze()
  assert_eq(downstream.get(), 2)
}

///|
test "recalculating a frozen lazy object notifies downstream observers" {
  let calculations = Ref(0)
  let upstream = LazyObject::new(fn() {
    calculations.val += 1
    calculations.val
  })
  let downstream = LazyObject::new(fn() { upstream.get() })
  Observable::node(downstream).register_with(Observable::node(upstream))

  assert_eq(downstream.get(), 1)
  upstream.freeze()
  upstream.recalculate()
  assert_eq(downstream.get(), 2)
}

///|
test "lazy recalculation and unfreezing keep the calculated cache valid" {
  let calls = Ref(0)
  let cached = LazyObject::new(fn() {
    calls.val += 1
    calls.val
  })
  cached.recalculate()
  assert_true(cached.is_calculated())
  assert_eq(cached.get(), 1)
  cached.freeze()
  cached.unfreeze()
  assert_true(cached.is_calculated())
  assert_eq(cached.get(), 1)
  assert_eq(calls.val, 1)
}

///|
test "set calculated restores the cached state after an update" {
  let calls = Ref(0)
  let cached = LazyObject::new(fn() {
    calls.val += 1
    calls.val
  })
  assert_eq(cached.get(), 1)
  cached.update()
  cached.set_calculated(true)
  assert_true(cached.is_calculated())
  assert_eq(cached.get(), 1)
  assert_eq(calls.val, 1)
}

///|
test "lazy behavior recalculate dispatches through an overridden calculate" {
  let custom : LazyObjectOverrideTest = {
    base: LazyObjectBase::new(),
    value: 0,
    override_count: 0,
    update_count: 0,
  }
  LazyObjectBehavior::recalculate(custom)
  assert_eq(custom.override_count, 1)
  assert_eq(custom.value, 1)
  assert_true(LazyObjectBehavior::is_calculated(custom))
}

///|
test "lazy behavior deep update dispatches through an overridden update" {
  let custom : LazyObjectOverrideTest = {
    base: LazyObjectBase::new(),
    value: 0,
    override_count: 0,
    update_count: 0,
  }
  let behavior : &LazyObjectBehavior = custom

  LazyObjectBehavior::deep_update(behavior)

  assert_eq(custom.update_count, 1)
}

///|
test "lazy behavior deep update dispatches through an override" {
  let custom : LazyObjectDeepUpdateOverrideTest = {
    base: LazyObjectBase::new(),
    deep_update_count: 0,
  }
  let behavior : &LazyObjectBehavior = custom

  LazyObjectBehavior::deep_update(behavior)

  assert_eq(custom.deep_update_count, 1)
}

///|
test "explicit nested recalculation restores the outer guard and revision" {
  let state = LazyObjectBase::new()
  let source = ObservableValue::new(1)
  state.node().register_with(Observable::node(source))
  let nested_calls = Ref(0)
  state.calculate(fn() {
    source.set(2)
    state.recalculate(fn() { state.calculate(fn() { nested_calls.val += 1 }) })
    state.calculate(fn() { fail("ordinary reentry after nested recalculation") })
  })
  assert_eq(nested_calls.val, 1)
  assert_false(state.is_calculated())
  state.calculate(fn() { nested_calls.val += 1 })
  assert_eq(nested_calls.val, 2)
  assert_true(state.is_calculated())
}

///|
test "failed nested recalculation releases both guards for a retry" {
  let state = LazyObjectBase::new()
  let result = Ok(
    state.calculate(fn() {
      state.recalculate(fn() {
        state.calculate(fn() { @base.ql_fail("nested price unavailable") })
      })
    }),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Failure("nested price unavailable")))
  assert_false(state.is_calculated())
  state.calculate(fn() { () })
  assert_true(state.is_calculated())
}
