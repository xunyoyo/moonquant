///|
struct DerivedDefaultEventFixture {
  base : @credit.DefaultEvent
  event_date : @time.Date
  recovery_rate : Double
}

///|
impl @observe.Observable for DerivedDefaultEventFixture with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
impl @observe.Event for DerivedDefaultEventFixture with fn date(self) {
  self.event_date
}

///|
impl @credit.DefaultEventBehavior for DerivedDefaultEventFixture with fn default_event_base(
  self,
) {
  self.base
}

///|
impl @credit.DefaultEventBehavior for DerivedDefaultEventFixture with fn matchesDefaultKey(
  _self,
  _key,
) {
  false
}

///|
impl @credit.DefaultEventBehavior for DerivedDefaultEventFixture with fn recoveryRate(
  self,
  seniority,
) raise @base.QlError {
  @base.ql_require(
    seniority == @credit.SnrFor,
    "unexpected seniority requested",
  )
  self.recovery_rate
}

///|
fn make_default_event_fixture(
  event_date : @time.Date,
) -> DerivedDefaultEventFixture raise @base.QlError {
  {
    base: @credit.DefaultEvent::new(
      event_date,
      @credit.DefaultType::new(default_type=@credit.AtomicDefault::Bankruptcy),
      Default::default(),
      @credit.SnrFor,
    ),
    event_date,
    recovery_rate: 0.25,
  }
}

///|
test "default event ordering and equality use virtual dates" {
  let first = make_default_event_fixture(@time.Date::new(2024, 1, 2))
  let second = make_default_event_fixture(@time.Date::new(2024, 1, 3))
  let same_day = make_default_event_fixture(@time.Date::new(2024, 1, 2))
  assert_true(@credit.earlier_than_default_event(first, second))
  assert_false(@credit.earlier_than_default_event(second, first))
  assert_false(@credit.earlier_than_default_event(first, same_day))
  assert_false(@credit.equal_default_events(first, second))
  assert_true(@credit.equal_default_events(first, same_day))
}

///|
test "default event behavior dispatches key, recovery, and visitor overrides" {
  let event = make_default_event_fixture(@time.Date::new(2024, 1, 2))
  let key = @credit.DefaultProbKey::new(
    [@credit.DefaultType::new(default_type=@credit.AtomicDefault::Bankruptcy)],
    Default::default(),
    @credit.SnrFor,
  )
  assert_false(@credit.DefaultEventBehavior::matchesDefaultKey(event, key))
  assert_eq(
    @credit.DefaultEventBehavior::recoveryRate(event, @credit.SnrFor),
    0.25,
  )
  let mut visitor_matches = true
  let visitor = @observe.Visitor::new(fn(
    visited : &@credit.DefaultEventBehavior,
  ) {
    visitor_matches = @credit.DefaultEventBehavior::matchesDefaultKey(
      visited, key,
    )
  })
  @credit.DefaultEventBehavior::accept_default_event(event, visitor)
  assert_false(visitor_matches)

  let bankruptcy = @credit.BankruptcyEvent::new(
    @time.Date::new(2024, 1, 2),
    Default::default(),
    @credit.SnrFor,
    @base.null(),
    @sorted_map.SortedMap::new(),
  )
  let failure_to_pay_key = @credit.DefaultProbKey::new(
    [
      @credit.FailureToPay::new(
        @time.Period::new(0, @time.Days),
        amount_required=1.0,
      ).as_default_type(),
    ],
    Default::default(),
    @credit.SnrFor,
  )
  let mut bankruptcy_matches = false
  let bankruptcy_visitor = @observe.Visitor::new(fn(
    visited : &@credit.DefaultEventBehavior,
  ) {
    bankruptcy_matches = @credit.DefaultEventBehavior::matchesDefaultKey(
      visited, failure_to_pay_key,
    )
  })
  @credit.DefaultEventBehavior::accept_default_event(
    bankruptcy, bankruptcy_visitor,
  )
  assert_true(bankruptcy_matches)
}

///|
test "default event trait supplies standard event type matching" {
  let event = make_default_event_fixture(@time.Date::new(2024, 1, 2))
  let contract_type = @credit.DefaultType::new(
    default_type=@credit.AtomicDefault::Bankruptcy,
  )
  assert_true(
    @credit.DefaultEventBehavior::matchesEventType(event, contract_type),
  )
}
