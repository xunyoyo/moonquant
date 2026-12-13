// Ported from QuantLib v1.44 test-suite/observable.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Klaus Spanderen
// Copyright (C) 2026 Kyrylo Protsenko

///|
test "observable.cpp::testDeepUpdate" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    defer @observe.ObservableSettings::enable_updates()
    @observe.ObservableSettings::disable_updates(deferred=true)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days_rate(
      0, calendar, 0.02, dc,
    )
    let forwarding = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    forwarding.link_to(Some(curve))
    let index = @ibor.Euribor3M::new(forwarding~).as_ibor_index()
    let quote = @quotes.SimpleQuote::new(Some(0.20))
    let source = @optionlet_stripping.StrippedOptionlet::new(
      0U,
      calendar,
      @time.Unadjusted,
      index,
      [today.add_days(90), today.add_days(180)],
      [0.01, 0.02],
      [
        [@quotes.quote_handle(quote), @quotes.quote_handle(quote)],
        [@quotes.quote_handle(quote), @quotes.quote_handle(quote)],
      ],
      dc,
    )
    let adapter = @optionlet_stripping.StrippedOptionletAdapter::new(source)
    let vol : &@optionlet.OptionletVolatilityStructure = adapter
    let query_date = today.add_days(100)
    let v1 = vol.volatility_date(query_date, 0.01)
    quote.set_value(0.21)
    let v2 = vol.volatility_date(query_date, 0.01)
    @curvebase.TermStructure::update(vol)
    let v3 = vol.volatility_date(query_date, 0.01)
    @observe.LazyObjectBehavior::deep_update(adapter)
    let v4 = vol.volatility_date(query_date, 0.01)
    @testkit.assert_close_percent(v1, 0.20, 1.0e-10)
    @testkit.assert_close_percent(v2, 0.20, 1.0e-10)
    @testkit.assert_close_percent(v3, 0.20, 1.0e-10)
    @testkit.assert_close_percent(v4, 0.21, 1.0e-10)
  })
}

///|
/// Counts publications between pulls. Only the quote publishes in each
/// measurement interval, so ten publications advance the stamp by ten.
priv struct RevisionCounter {
  node : @observe.Node
  mut revision : UInt64
  mut count : Int32
}

///|
fn RevisionCounter::new(
  source : @observe.Node,
) -> RevisionCounter raise @base.QlError {
  let node = @observe.Node::new()
  // register_with touches the registering node. Exclude that bookkeeping
  // from the publication count, preserving already queued quote changes.
  let deferred = @observe.ObservableSettings::updates_deferred()
  let enabled = @observe.ObservableSettings::updates_enabled()
  @observe.ObservableSettings::disable_updates()
  defer (if deferred {
    @observe.ObservableSettings::disable_updates(deferred=true)
  } else if enabled {
    @observe.ObservableSettings::enable_updates()
  })
  node.register_with(source)
  { node, revision: node.verify(), count: 0, }
}

///|
fn RevisionCounter::updates(self : RevisionCounter) -> Int32 {
  let revision = self.node.verify()
  if revision > self.revision {
    self.count += (revision - self.revision).to_int()
  }
  self.revision = @observe.current_revision()
  self.count
}

///|
test "observable.cpp::testObservableSettings" {
  @observe.with_saved_settings(() => {
    @observe.ObservableSettings::enable_updates()
    defer @observe.ObservableSettings::enable_updates()
    let quote = @quotes.SimpleQuote::new(Some(100.0))
    let source = @observe.Observable::node(quote)
    let counter = RevisionCounter::new(source)
    assert_eq(counter.updates(), 0)
    quote.set_value(1.0)
    assert_eq(counter.updates(), 1)
    @observe.ObservableSettings::disable_updates(deferred=false)
    quote.set_value(2.0)
    assert_eq(counter.updates(), 1)
    @observe.ObservableSettings::enable_updates()
    assert_eq(counter.updates(), 1)
    @observe.ObservableSettings::disable_updates(deferred=true)
    quote.set_value(3.0)
    assert_eq(counter.updates(), 1)
    @observe.ObservableSettings::enable_updates()
    assert_eq(counter.updates(), 2)
    let second = RevisionCounter::new(source)
    @observe.ObservableSettings::disable_updates(deferred=true)
    for i in 0..<10 {
      quote.set_value(i.to_double())
    }
    assert_eq(counter.updates(), 2)
    @observe.ObservableSettings::enable_updates()
    assert_eq(counter.updates(), 3)
    assert_eq(second.updates(), 1)
    // The same ten changes published immediately must all count on one pull.
    for i in 0..<10 {
      quote.set_value(i.to_double())
    }
    assert_eq(counter.updates(), 13)
    assert_eq(second.updates(), 11)
  })
}

///|
test "observable.cpp::testDuplicateRegistration" {
  @observe.ObservableSettings::enable_updates()
  let source = @observe.Node::new()
  let node = @observe.Node::new()
  let initial = node.verify()
  node.register_with(source)
  let registered = node.verify()
  assert_true(registered > initial)
  node.register_with(source)
  assert_eq(node.verify(), registered)
  let first = RevisionCounter::{ node, revision: registered, count: 0, }
  let second = RevisionCounter::new(source)
  source.touch()
  assert_eq(first.updates(), 1)
  assert_eq(second.updates(), 1)
  assert_eq(first.node.unregister_with(source), 1)
  source.touch()
  assert_eq(first.updates(), 1)
  assert_eq(second.updates(), 2)
  let detached = first.node.verify()
  first.node.register_with(source)
  first.revision = first.node.verify()
  assert_true(first.revision > detached)
  assert_eq(second.updates(), 2)
  source.touch()
  assert_eq(first.updates(), 2)
  assert_eq(second.updates(), 3)
}

///|
test "observable.cpp::testEmptyObserverList" {
  let observer = @observe.Node::new()
  let quote = @quotes.SimpleQuote::new(Some(10.0))
  assert_eq(observer.unregister_with(@observe.Observable::node(quote)), 0)
}

///|
/// The single-threaded observer releases registrations explicitly. Drain the
/// collector at the same queue threshold and probe the detached nodes.
test "observable.cpp::testAsyncGarbagCollector" {
  @observe.with_saved_settings(() => {
    @observe.ObservableSettings::enable_updates()
    let quote = @quotes.SimpleQuote::new(Some(-1.0))
    let source = @observe.Observable::node(quote)
    let pending : Array[@observe.Node] = []
    let detached : Array[(@observe.Node, UInt64)] = []
    for i in 0..<10000 {
      let node = @observe.Node::new()
      node.register_with(source)
      pending.push(node)
      for j in 0..<10 {
        quote.set_value(j.to_double())
      }
      if pending.length() > 20 || i == 9999 {
        for observer in pending {
          ignore(observer.verify())
          assert_eq(observer.unregister_with(source), 1)
          detached.push((observer, observer.verify()))
        }
        pending.clear()
      }
    }
    quote.set_value(-1.0)
    assert_eq(detached.length(), 10000)
    for (observer, revision) in detached {
      assert_eq(observer.verify(), revision)
    }
  })
}

///|
/// Keep every fourth registration alive while the other observers detach
/// under deferred updates, then deliver the coalesced change to each survivor.
test "observable.cpp::testMultiThreadingGlobalSettings" {
  @observe.with_saved_settings(() => {
    @observe.ObservableSettings::enable_updates()
    defer @observe.ObservableSettings::enable_updates()
    let quote = @quotes.SimpleQuote::new(Some(-1.0))
    let source = @observe.Observable::node(quote)
    @observe.ObservableSettings::disable_updates(deferred=true)
    let survivors : Array[RevisionCounter] = []
    let mut removed = 0
    for i in 0..<4000 {
      let observer = RevisionCounter::new(source)
      if i % 4 == 0 {
        survivors.push(observer)
        for j in 0..<5 {
          quote.set_value(j.to_double())
        }
      } else {
        removed += observer.node.unregister_with(source)
      }
    }
    assert_eq(survivors.length(), 4000 - removed)
    for observer in survivors {
      assert_eq(observer.updates(), 0)
    }
    @observe.ObservableSettings::enable_updates()
    for observer in survivors {
      assert_eq(observer.updates(), 1)
    }
  })
}

///|
test "observable.cpp::testAddAndDeleteObserverDuringNotifyObservers" {
  @observe.ObservableSettings::enable_updates()
  let rng = @randomnumbers.MersenneTwisterUniformRng::new()
  let initial_count = 20
  for _ in 0..<100 {
    let source = @observe.Node::new()
    let observers = Array::makei(initial_count, _ => {
      RevisionCounter::new(source)
    })
    let expected = Array::makei(initial_count, i => i)
    let additional : Array[RevisionCounter] = []
    source.touch()
    // Pull the original observers in registration order, allowing each special
    // observer to change the registrations before the next observer pulls.
    for i, observer in observers {
      if !expected.contains(i) {
        continue
      }
      let updates = observer.updates()
      if updates > 0 && (i == initial_count / 3 || i == initial_count / 2) {
        for _ in 0..<100 {
          additional.push(RevisionCounter::new(source))
        }
        for _ in 0..<5 {
          let j = (rng.nextInt32() % expected.length().reinterpret_as_uint()).reinterpret_as_int()
          if expected[j] != i {
            let removed = expected.remove(j)
            assert_eq(observers[removed].node.unregister_with(source), 1)
          }
        }
      }
    }
    for i in expected {
      assert_true(observers[i].count > 0)
    }
  }
}

///|
test "observable.cpp::testDeferredObserverLifetime" {
  @observe.with_saved_settings(() => {
    @observe.ObservableSettings::enable_updates()
    defer @observe.ObservableSettings::enable_updates()
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 12, 24)))
    let quote = @quotes.make_quote_handle(0.02)
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let helper = @inflation_curves.ZeroCouponInflationSwapHelper::new(
      quote,
      @time.Period::new(3, @time.Months),
      @time.Date::new(2026, 12, 29),
      calendar,
      @time.ModifiedFollowing,
      @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter(),
      @inflation_indexes.EUHICPXT::new().as_zero_inflation_index(),
      @inflation.Flat,
    )
    let next_date = @time.Date::new(2025, 12, 29)
    @observe.ObservableSettings::disable_updates(deferred=true)
    @observe.Settings::set(evaluation_date=Some(next_date))
    @observe.ObservableSettings::enable_updates()
    assert_eq(helper.swap().start_date(), next_date)
  })
}
