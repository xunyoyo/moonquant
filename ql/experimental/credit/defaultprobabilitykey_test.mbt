///|
test "DefaultProbKey protects its event set behind copied inputs and accessors" {
  let input_events = [
    DefaultType::new(default_type=Bankruptcy),
    DefaultType::new(default_type=Default),
  ]
  let key = DefaultProbKey::new(input_events, Default::default(), NoSeniority)
  input_events[0] = DefaultType::new(default_type=Downgrade)
  let exposed_events = key.event_types()
  exposed_events[1] = DefaultType::new(default_type=MergerEvent)
  assert_eq(key.size(), 2)
  assert_true(key.event_types()[0].default_type() == Bankruptcy)
  assert_true(key.event_types()[1].default_type() == Default)
}
