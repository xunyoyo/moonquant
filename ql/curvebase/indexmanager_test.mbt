///|
test "index manager is a process-wide singleton" {
  let first = @curvebase.IndexManager::instance()
  let second = @curvebase.IndexManager::instance()
  assert_true(physical_equal(first, second))
  assert_eq(first.histories(), [])
  first.clear_histories()
  assert_eq(second.histories(), [])
}

///|
test "index fixing histories are shared case insensitively and notify on clear" {
  let manager = @curvebase.IndexManager::instance()
  manager.clear_histories()
  let date = @time.Date::new(2024, 6, 17)
  manager.add_fixing("USD-LIBOR", date, 0.05)
  assert_eq(manager.histories(), ["USD-LIBOR"])
  assert_eq(manager.get_history("usd-libor")[date], 0.05)

  let observer = @observe.Node::new()
  observer.register_with(manager.notifier("USD-LIBOR"))
  let revision = @observe.current_revision()
  manager.clear_histories()
  assert_eq(manager.histories(), [])
  assert_eq(observer.verify(), @observe.current_revision())
  assert_true(@observe.current_revision() > revision)
}

///|
test "index histories are sorted without regard to case" {
  let manager = @curvebase.IndexManager::instance()
  manager.clear_histories()
  let date = @time.Date::new(2024, 6, 17)
  manager.add_fixing("USD-SOFR", date, 0.05)
  manager.add_fixing("EUR-ESTR", date, 0.04)
  assert_eq(manager.histories(), ["EUR-ESTR", "USD-SOFR"])
  manager.clear_histories()
}

///|
test "notifiers keep exact names independent" {
  let manager = @curvebase.IndexManager::instance()
  manager.clear_histories()
  let lowercase_observer = @observe.Node::new()
  let uppercase_observer = @observe.Node::new()
  lowercase_observer.register_with(manager.notifier("sofr"))
  uppercase_observer.register_with(manager.notifier("SOFR"))
  let lowercase_revision = lowercase_observer.verify()
  let uppercase_revision = uppercase_observer.verify()
  manager.add_fixing("SOFR", @time.Date::new(2024, 6, 17), 0.05)
  assert_eq(lowercase_observer.verify(), lowercase_revision)
  assert_true(uppercase_observer.verify() > uppercase_revision)
  manager.clear_histories()
}

///|
test "set_history stores an independent time series" {
  let manager = @curvebase.IndexManager::instance()
  manager.clear_histories()
  let date = @time.Date::new(2024, 6, 17)
  let original = @fixings.TimeSeries::new()
  original[date] = 0.05
  manager.set_history("SOFR", original)
  original[date] = 0.06
  assert_eq(manager.get_history("SOFR")[date], 0.05)
  manager.clear_histories()
}
