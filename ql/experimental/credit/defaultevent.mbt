// Ported from QuantLib v1.44 ql/experimental/credit/defaultevent.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/defaultevent.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 StatPro Italia srl
// Copyright (C) 2009 Jose Aparicio

///|
/// A realized settlement date and the recovery rates for affected seniorities.
pub struct DefaultSettlement {
  priv settlement_date : @time.Date
  priv recovery_rates : @sorted_map.SortedMap[Seniority, Double]
  priv node : @observe.Node
}

///|
pub fn DefaultSettlement::date(self : DefaultSettlement) -> @time.Date {
  self.settlement_date
}

///|
pub fn DefaultSettlement::recoveryRate(
  self : DefaultSettlement,
  seniority : Seniority,
) -> Double raise @base.QlError {
  @base.ql_require(
    seniority != NoSeniority,
    "NoSeniority is not valid for recovery rate request.",
  )
  match self.recovery_rates.get(seniority) {
    Some(rate) => rate
    None => @base.null()
  }
}

///|
pub fn DefaultSettlement::accept(
  self : DefaultSettlement,
  visitor : @observe.Visitor[DefaultSettlement],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for DefaultSettlement with fn node(self) {
  self.node
}

///|
pub impl @observe.Event for DefaultSettlement with fn date(self) {
  self.settlement_date
}

///|
/// A credit event affecting bonds with a given currency and seniority.
pub struct DefaultEvent {
  priv bonds_currency : @currency.Currency
  priv default_date : @time.Date
  priv event_type : DefaultType
  priv bonds_seniority : Seniority
  priv def_settlement : DefaultSettlement
  priv node : @observe.Node
}

///|
/// Common interface for default events, including events implemented downstream.
pub(open) trait DefaultEventBehavior: @observe.Event {
  fn default_event_base(Self) -> DefaultEvent
  fn matchesEventType(Self, DefaultType) -> Bool raise @base.QlError = _
  fn matchesDefaultKey(Self, DefaultProbKey) -> Bool raise @base.QlError = _
  fn recoveryRate(Self, Seniority) -> Double raise @base.QlError = _
  fn accept_default_event(Self, @observe.Visitor[&DefaultEventBehavior]) -> Unit raise = _
}

///|
/// C++ protected member exposed for derived event implementations.
pub fn DefaultEvent::bonds_currency(self : DefaultEvent) -> @currency.Currency {
  self.bonds_currency
}

///|
/// C++ protected member exposed for derived event implementations.
pub fn DefaultEvent::default_date(self : DefaultEvent) -> @time.Date {
  self.default_date
}

///|
/// C++ protected member exposed for derived event implementations.
pub fn DefaultEvent::event_type(self : DefaultEvent) -> DefaultType {
  self.event_type
}

///|
/// C++ protected member exposed for derived event implementations.
pub fn DefaultEvent::bonds_seniority(self : DefaultEvent) -> Seniority {
  self.bonds_seniority
}

///|
/// C++ protected member exposed for derived event implementations.
pub fn DefaultEvent::default_settlement(
  self : DefaultEvent,
) -> DefaultSettlement {
  self.def_settlement
}

///|
/// Public equivalent of QuantLib's earlier_than<DefaultEvent> specialization.
pub fn earlier_than_default_event(
  first : &DefaultEventBehavior,
  second : &DefaultEventBehavior,
) -> Bool {
  @observe.Event::date(first) < @observe.Event::date(second)
}

///|
/// Compares event identity using virtual dates, as C++ operator== does.
pub fn equal_default_events(
  first : &DefaultEventBehavior,
  second : &DefaultEventBehavior,
) -> Bool {
  let first_base = first.default_event_base()
  let second_base = second.default_event_base()
  first_base.currency() == second_base.currency() &&
  first_base.defaultType() == second_base.defaultType() &&
  @observe.Event::date(first) == @observe.Event::date(second) &&
  first_base.eventSeniority() == second_base.eventSeniority()
}

///|
fn default_settlement_from_rates(
  date : @time.Date,
  rates : @sorted_map.SortedMap[Seniority, Double],
) -> DefaultSettlement raise @base.QlError {
  @base.ql_require(
    rates.get(NoSeniority) is None,
    "NoSeniority is not a valid realized seniority.",
  )
  let recovery_rates = @sorted_map.SortedMap::new()
  for seniority, rate in rates.iter2() {
    recovery_rates.set(seniority, rate)
  }
  { settlement_date: date, recovery_rates, node: @observe.Node::new(), }
}

///|
fn default_settlement_for_seniority(
  date : @time.Date,
  seniority : Seniority,
  recovery_rate : Double,
) -> DefaultSettlement {
  let recovery_rates = make_isda_conv_map()
  if seniority == NoSeniority {
    for key, _ in recovery_rates.iter2() {
      recovery_rates.set(key, recovery_rate)
    }
  } else {
    recovery_rates.set(seniority, recovery_rate)
  }
  { settlement_date: date, recovery_rates, node: @observe.Node::new(), }
}

///|
/// Creates a default event with a recovery-rate map settlement.
pub fn DefaultEvent::new(
  credit_event_date : @time.Date,
  atomic_event_type : DefaultType,
  currency : @currency.Currency,
  bonds_seniority : Seniority,
  settle_date? : @time.Date,
  recovery_rates? : @sorted_map.SortedMap[Seniority, Double],
) -> DefaultEvent raise @base.QlError {
  let settle_date = settle_date.unwrap_or(@base.null())
  let recovery_rates = recovery_rates.unwrap_or(@sorted_map.SortedMap::new())
  let settlement_rates = if recovery_rates.is_empty() {
    make_isda_conv_map()
  } else {
    recovery_rates
  }
  let settlement = default_settlement_from_rates(settle_date, settlement_rates)
  if !@base.is_null(settle_date) {
    @base.ql_require(
      settle_date >= credit_event_date,
      "Settlement date should be after default date.",
    )
    @base.ql_require(
      recovery_rates.get(bonds_seniority) is Some(_),
      "Settled events must contain the seniority of the default",
    )
  }
  {
    bonds_currency: currency,
    default_date: credit_event_date,
    event_type: atomic_event_type,
    bonds_seniority,
    def_settlement: settlement,
    node: @observe.Node::new(),
  }
}

///|
/// Creates a default event with one recovery rate.
pub fn DefaultEvent::with_recovery_rate(
  credit_event_date : @time.Date,
  atomic_event_type : DefaultType,
  currency : @currency.Currency,
  bonds_seniority : Seniority,
  settle_date : @time.Date,
  recovery_rate : Double,
) -> DefaultEvent raise @base.QlError {
  if !@base.is_null(settle_date) {
    @base.ql_require(
      settle_date >= credit_event_date,
      "Settlement date should be after default date.",
    )
  }
  {
    bonds_currency: currency,
    default_date: credit_event_date,
    event_type: atomic_event_type,
    bonds_seniority,
    def_settlement: default_settlement_for_seniority(
      settle_date, bonds_seniority, recovery_rate,
    ),
    node: @observe.Node::new(),
  }
}

///|
pub fn DefaultEvent::date(self : DefaultEvent) -> @time.Date {
  self.default_date
}

///|
pub fn DefaultEvent::isRestructuring(self : DefaultEvent) -> Bool {
  self.event_type.is_restructuring()
}

///|
pub fn DefaultEvent::isDefault(self : DefaultEvent) -> Bool {
  !self.isRestructuring()
}

///|
pub fn DefaultEvent::hasSettled(self : DefaultEvent) -> Bool {
  !@base.is_null(self.def_settlement.date())
}

///|
pub fn DefaultEvent::settlement(self : DefaultEvent) -> DefaultSettlement {
  self.def_settlement
}

///|
pub fn DefaultEvent::defaultType(self : DefaultEvent) -> DefaultType {
  self.event_type
}

///|
pub fn DefaultEvent::currency(self : DefaultEvent) -> @currency.Currency {
  self.bonds_currency
}

///|
pub fn DefaultEvent::eventSeniority(self : DefaultEvent) -> Seniority {
  self.bonds_seniority
}

///|
pub fn DefaultEvent::recoveryRate(
  self : DefaultEvent,
  seniority : Seniority,
) -> Double raise @base.QlError {
  if self.hasSettled() {
    self.def_settlement.recoveryRate(seniority)
  } else {
    @base.null()
  }
}

///|
pub fn DefaultEvent::matchesEventType(
  self : DefaultEvent,
  contract_event_type : DefaultType,
) -> Bool {
  contract_event_type.contains_restructuring_type(
    self.event_type.restructuring_type(),
  ) &&
  contract_event_type.contains_default_type(self.event_type.default_type())
}

///|
fn default_event_matches_key(
  currency : @currency.Currency,
  seniority : Seniority,
  key : DefaultProbKey,
  matches_event_type : (DefaultType) -> Bool raise @base.QlError,
) -> Bool raise @base.QlError {
  if currency != key.currency() {
    return false
  }
  if seniority != key.seniority() && key.seniority() != NoSeniority {
    return false
  }
  for contract_type in key.event_types() {
    if matches_event_type(contract_type) {
      return true
    }
  }
  false
}

///|
impl DefaultEventBehavior with fn matchesEventType(self, contract_event_type) {
  let base = self.default_event_base()
  contract_event_type.contains_restructuring_type(
    base.event_type().restructuring_type(),
  ) &&
  contract_event_type.contains_default_type(base.event_type().default_type())
}

///|
impl DefaultEventBehavior with fn matchesDefaultKey(self, contract_key) raise @base.QlError {
  let base = self.default_event_base()
  default_event_matches_key(
    base.currency(),
    base.eventSeniority(),
    contract_key,
    fn(event_type) raise @base.QlError { self.matchesEventType(event_type) },
  )
}

///|
impl DefaultEventBehavior with fn recoveryRate(self, seniority) raise @base.QlError {
  self.default_event_base().recoveryRate(seniority)
}

///|
impl DefaultEventBehavior with fn accept_default_event(self, visitor) raise {
  (visitor.visit)(self)
}

///|
pub fn DefaultEvent::matchesDefaultKey(
  self : DefaultEvent,
  contract_key : DefaultProbKey,
) -> Bool raise @base.QlError {
  default_event_matches_key(
    self.bonds_currency,
    self.bonds_seniority,
    contract_key,
    fn(event_type) raise @base.QlError { self.matchesEventType(event_type) },
  )
}

///|
pub fn DefaultEvent::accept(
  self : DefaultEvent,
  visitor : @observe.Visitor[DefaultEvent],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for DefaultEvent with fn node(self) {
  self.node
}

///|
pub impl @observe.Event for DefaultEvent with fn date(self) {
  self.default_date
}

///|
pub impl DefaultEventBehavior for DefaultEvent with fn default_event_base(self) {
  self
}

///|
pub impl Eq for DefaultEvent with fn equal(self, other) {
  equal_default_events(self, other)
}

///|
/// A failure-to-pay event with an amount threshold and grace period.
pub struct FailureToPayEvent {
  priv base : DefaultEvent
  priv defaulted_amount : Double
}

///|
pub fn FailureToPayEvent::new(
  credit_event_date : @time.Date,
  currency : @currency.Currency,
  bonds_seniority : Seniority,
  defaulted_amount : Double,
  settle_date : @time.Date,
  recovery_rates : @sorted_map.SortedMap[Seniority, Double],
) -> FailureToPayEvent raise @base.QlError {
  {
    base: DefaultEvent::new(
      credit_event_date,
      DefaultType::new(
        default_type=FailureToPay,
        restructuring_type=NoRestructuring,
      ),
      currency,
      bonds_seniority,
      settle_date~,
      recovery_rates~,
    ),
    defaulted_amount,
  }
}

///|
pub fn FailureToPayEvent::with_recovery_rate(
  credit_event_date : @time.Date,
  currency : @currency.Currency,
  bonds_seniority : Seniority,
  defaulted_amount : Double,
  settle_date : @time.Date,
  recovery_rate : Double,
) -> FailureToPayEvent raise @base.QlError {
  {
    base: DefaultEvent::with_recovery_rate(
      credit_event_date,
      DefaultType::new(
        default_type=FailureToPay,
        restructuring_type=NoRestructuring,
      ),
      currency,
      bonds_seniority,
      settle_date,
      recovery_rate,
    ),
    defaulted_amount,
  }
}

///|
pub fn FailureToPayEvent::amountDefaulted(self : FailureToPayEvent) -> Double {
  self.defaulted_amount
}

///|
pub fn FailureToPayEvent::date(self : FailureToPayEvent) -> @time.Date {
  self.base.date()
}

///|
pub fn FailureToPayEvent::isRestructuring(self : FailureToPayEvent) -> Bool {
  self.base.isRestructuring()
}

///|
pub fn FailureToPayEvent::isDefault(self : FailureToPayEvent) -> Bool {
  self.base.isDefault()
}

///|
pub fn FailureToPayEvent::hasSettled(self : FailureToPayEvent) -> Bool {
  self.base.hasSettled()
}

///|
pub fn FailureToPayEvent::settlement(
  self : FailureToPayEvent,
) -> DefaultSettlement {
  self.base.settlement()
}

///|
pub fn FailureToPayEvent::defaultType(self : FailureToPayEvent) -> DefaultType {
  self.base.defaultType()
}

///|
pub fn FailureToPayEvent::currency(
  self : FailureToPayEvent,
) -> @currency.Currency {
  self.base.currency()
}

///|
pub fn FailureToPayEvent::eventSeniority(self : FailureToPayEvent) -> Seniority {
  self.base.eventSeniority()
}

///|
pub fn FailureToPayEvent::recoveryRate(
  self : FailureToPayEvent,
  seniority : Seniority,
) -> Double raise @base.QlError {
  self.base.recoveryRate(seniority)
}

///|
pub fn FailureToPayEvent::matchesEventType(
  self : FailureToPayEvent,
  contract_event_type : DefaultType,
) -> Bool raise @base.QlError {
  let failure_to_pay = match contract_event_type.as_failure_to_pay() {
    Some(value) => value
    None => return false
  }
  if self.defaulted_amount < failure_to_pay.amount_required() {
    return false
  }
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  @observe.Event::has_occurred(
    self.base,
    ref_date=today.sub_period(failure_to_pay.grace_period()),
    include_ref_date=Some(true),
  )
}

///|
pub fn FailureToPayEvent::matchesDefaultKey(
  self : FailureToPayEvent,
  contract_key : DefaultProbKey,
) -> Bool raise @base.QlError {
  default_event_matches_key(
    self.base.currency(),
    self.base.eventSeniority(),
    contract_key,
    fn(event_type) { self.matchesEventType(event_type) },
  )
}

///|
pub fn FailureToPayEvent::accept(
  self : FailureToPayEvent,
  visitor : @observe.Visitor[FailureToPayEvent],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for FailureToPayEvent with fn node(self) {
  self.base.node
}

///|
pub impl @observe.Event for FailureToPayEvent with fn date(self) {
  self.base.date()
}

///|
pub impl DefaultEventBehavior for FailureToPayEvent with fn default_event_base(
  self,
) {
  self.base
}

///|
pub impl DefaultEventBehavior for FailureToPayEvent with fn matchesEventType(
  self,
  event_type,
) raise @base.QlError {
  self.matchesEventType(event_type)
}

///|
/// A bankruptcy event triggers all contractual credit-event types.
pub struct BankruptcyEvent {
  priv base : DefaultEvent
}

///|
pub fn BankruptcyEvent::new(
  credit_event_date : @time.Date,
  currency : @currency.Currency,
  bonds_seniority : Seniority,
  settle_date : @time.Date,
  recovery_rates : @sorted_map.SortedMap[Seniority, Double],
) -> BankruptcyEvent raise @base.QlError {
  let event = DefaultEvent::new(
    credit_event_date,
    DefaultType::new(
      default_type=Bankruptcy,
      restructuring_type=NoRestructuring,
    ),
    currency,
    bonds_seniority,
    settle_date~,
    recovery_rates~,
  )
  if event.hasSettled() {
    @base.ql_require(
      recovery_rates.size() == make_isda_conv_map().size(),
      "Bankruptcy event should have settled for all seniorities.",
    )
  }
  { base: event, }
}

///|
pub fn BankruptcyEvent::with_recovery_rate(
  credit_event_date : @time.Date,
  currency : @currency.Currency,
  bonds_seniority : Seniority,
  settle_date : @time.Date,
  recovery_rate : Double,
) -> BankruptcyEvent raise @base.QlError {
  {
    base: DefaultEvent::with_recovery_rate(
      credit_event_date,
      DefaultType::new(
        default_type=Bankruptcy,
        restructuring_type=NoRestructuring,
      ),
      currency,
      bonds_seniority,
      settle_date,
      recovery_rate,
    ),
  }
}

///|
pub fn BankruptcyEvent::date(self : BankruptcyEvent) -> @time.Date {
  self.base.date()
}

///|
pub fn BankruptcyEvent::isRestructuring(self : BankruptcyEvent) -> Bool {
  self.base.isRestructuring()
}

///|
pub fn BankruptcyEvent::isDefault(self : BankruptcyEvent) -> Bool {
  self.base.isDefault()
}

///|
pub fn BankruptcyEvent::hasSettled(self : BankruptcyEvent) -> Bool {
  self.base.hasSettled()
}

///|
pub fn BankruptcyEvent::settlement(self : BankruptcyEvent) -> DefaultSettlement {
  self.base.settlement()
}

///|
pub fn BankruptcyEvent::defaultType(self : BankruptcyEvent) -> DefaultType {
  self.base.defaultType()
}

///|
pub fn BankruptcyEvent::currency(self : BankruptcyEvent) -> @currency.Currency {
  self.base.currency()
}

///|
pub fn BankruptcyEvent::eventSeniority(self : BankruptcyEvent) -> Seniority {
  self.base.eventSeniority()
}

///|
pub fn BankruptcyEvent::recoveryRate(
  self : BankruptcyEvent,
  seniority : Seniority,
) -> Double raise @base.QlError {
  self.base.recoveryRate(seniority)
}

///|
pub fn BankruptcyEvent::matchesEventType(
  _self : BankruptcyEvent,
  _contract_event_type : DefaultType,
) -> Bool {
  true
}

///|
pub fn BankruptcyEvent::matchesDefaultKey(
  self : BankruptcyEvent,
  contract_key : DefaultProbKey,
) -> Bool raise @base.QlError {
  default_event_matches_key(
    self.base.currency(),
    self.base.eventSeniority(),
    contract_key,
    fn(event_type) raise @base.QlError { self.matchesEventType(event_type) },
  )
}

///|
pub fn BankruptcyEvent::accept(
  self : BankruptcyEvent,
  visitor : @observe.Visitor[BankruptcyEvent],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for BankruptcyEvent with fn node(self) {
  self.base.node
}

///|
pub impl @observe.Event for BankruptcyEvent with fn date(self) {
  self.base.date()
}

///|
pub impl DefaultEventBehavior for BankruptcyEvent with fn default_event_base(
  self,
) {
  self.base
}

///|
pub impl DefaultEventBehavior for BankruptcyEvent with fn matchesEventType(
  self,
  event_type,
) {
  self.matchesEventType(event_type)
}
