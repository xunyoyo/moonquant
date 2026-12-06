// Ported from QuantLib v1.44 test-suite/lazyobject.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 StatPro Italia srl

///|
fn restore_lazy_defaults(
  defaults : @observe.LazyObjectDefaults,
  forwarding : Bool,
) -> Unit {
  if forwarding {
    defaults.always_forward_notifications()
  } else {
    defaults.forward_first_notification_only()
  }
}

///|
fn lazy_notification_stock() -> (@quotes.SimpleQuote, @base.Stock) raise {
  let quote = @quotes.SimpleQuote::new(Some(0.0))
  (quote, @base.Stock::new(@quotes.quote_handle(quote)))
}

///|
test "lazyobject.cpp::testDiscardingNotifications" {
  let defaults = @observe.LazyObjectDefaults::instance()
  let was_forwarding = defaults.forwards_all_notifications()
  defaults.always_forward_notifications()
  defer restore_lazy_defaults(defaults, was_forwarding)
  let (quote, object) = lazy_notification_stock()
  @valuation.Instrument::forward_first_notification_only(object)
  let node = @observe.Observable::node(object)
  ignore(@valuation.Instrument::npv(object))
  let initial = node.changed_at()
  quote.set_value(1.0)
  // Deliver the update explicitly to observe the push forwarding policy.
  @valuation.Instrument::update(object)
  let first = node.changed_at()
  assert_true(first > initial)
  quote.set_value(2.0)
  @valuation.Instrument::update(object)
  assert_eq(node.changed_at(), first)
  ignore(@valuation.Instrument::npv(object))
  quote.set_value(3.0)
  @valuation.Instrument::update(object)
  assert_true(node.changed_at() > first)
}

///|
test "lazyobject.cpp::testDiscardingNotificationsByDefault" {
  let defaults = @observe.LazyObjectDefaults::instance()
  let was_forwarding = defaults.forwards_all_notifications()
  defaults.forward_first_notification_only()
  defer restore_lazy_defaults(defaults, was_forwarding)
  let (quote, object) = lazy_notification_stock()
  let node = @observe.Observable::node(object)
  ignore(@valuation.Instrument::npv(object))
  let initial = node.changed_at()
  quote.set_value(1.0)
  @valuation.Instrument::update(object)
  let first = node.changed_at()
  assert_true(first > initial)
  quote.set_value(2.0)
  @valuation.Instrument::update(object)
  assert_eq(node.changed_at(), first)
  ignore(@valuation.Instrument::npv(object))
  quote.set_value(3.0)
  @valuation.Instrument::update(object)
  assert_true(node.changed_at() > first)
}

///|
test "lazyobject.cpp::testForwardingNotifications" {
  let defaults = @observe.LazyObjectDefaults::instance()
  let was_forwarding = defaults.forwards_all_notifications()
  defaults.forward_first_notification_only()
  defer restore_lazy_defaults(defaults, was_forwarding)
  let (quote, object) = lazy_notification_stock()
  @valuation.Instrument::always_forward_notifications(object)
  let node = @observe.Observable::node(object)
  ignore(@valuation.Instrument::npv(object))
  let initial = node.changed_at()
  quote.set_value(1.0)
  @valuation.Instrument::update(object)
  let first = node.changed_at()
  assert_true(first > initial)
  quote.set_value(2.0)
  @valuation.Instrument::update(object)
  assert_true(node.changed_at() > first)
}

///|
test "lazyobject.cpp::testForwardingNotificationsByDefault" {
  let defaults = @observe.LazyObjectDefaults::instance()
  let was_forwarding = defaults.forwards_all_notifications()
  defaults.always_forward_notifications()
  defer restore_lazy_defaults(defaults, was_forwarding)
  let (quote, object) = lazy_notification_stock()
  let node = @observe.Observable::node(object)
  ignore(@valuation.Instrument::npv(object))
  let initial = node.changed_at()
  quote.set_value(1.0)
  @valuation.Instrument::update(object)
  let first = node.changed_at()
  assert_true(first > initial)
  quote.set_value(2.0)
  @valuation.Instrument::update(object)
  assert_true(node.changed_at() > first)
}

///|
test "lazyobject.cpp::testNotificationLoop" {
  let defaults = @observe.LazyObjectDefaults::instance()
  let was_forwarding = defaults.forwards_all_notifications()
  defaults.always_forward_notifications()
  defer restore_lazy_defaults(defaults, was_forwarding)
  let (quote, stock) = lazy_notification_stock()
  let empty = @observe.Handle::new(fn(quote : &@quotes.Quote) {
    @observe.Observable::node(quote)
  })
  let first = @observe.Observable::node(stock)
  let second = @observe.Observable::node(@base.Stock::new(empty))
  let third = @observe.Observable::node(@base.Stock::new(empty))
  defer {
    first.unregister_with_all()
    second.unregister_with_all()
    third.unregister_with_all()
  }
  second.register_with(first)
  third.register_with(second)
  // Node::register_with rejects cycles in this port, so verify the cycle guard
  // and notification propagation through the already connected dependency chain.
  let cycle = Ok(first.register_with(third)) catch { error => Err(error) }
  assert_true(
    cycle is Err(@qlbase.QlError::Requirement("observable dependency cycle")),
  )
  let observer = @observe.Node::new()
  observer.register_with(third)
  let before = observer.verify()
  quote.set_value(2.0)
  assert_true(observer.verify() > before)
}

///|
test "lazyobject.cpp::testNotificationAfterFailedCalculation" {
  let defaults = @observe.LazyObjectDefaults::instance()
  let was_forwarding = defaults.forwards_all_notifications()
  defaults.forward_first_notification_only()
  defer restore_lazy_defaults(defaults, was_forwarding)
  let quote = @quotes.SimpleQuote::new(Some(0.0))
  let mut should_fail = false
  let object = @observe.LazyObject::new(fn() raise {
    if should_fail {
      @qlbase.ql_fail("intentional failure")
    }
  })
  let node = @observe.Observable::node(object)
  node.register_with(@observe.Observable::node(quote))
  object.calculate()
  let initial = node.changed_at()
  quote.set_value(1.0)
  object.update()
  let first = node.changed_at()
  assert_true(first > initial)
  should_fail = true
  let failure = Ok(object.calculate()) catch { error => Err(error) }
  assert_true(failure is Err(@qlbase.QlError::Failure("intentional failure")))
  assert_eq(node.changed_at(), first)
  should_fail = false
  quote.set_value(2.0)
  object.update()
  let after_recovery = node.changed_at()
  assert_true(after_recovery > first)
  object.calculate()
  assert_eq(node.changed_at(), after_recovery)
  quote.set_value(3.0)
  object.update()
  let recovered = node.changed_at()
  assert_true(recovered > after_recovery)
  quote.set_value(4.0)
  object.update()
  assert_eq(node.changed_at(), recovered)
}
