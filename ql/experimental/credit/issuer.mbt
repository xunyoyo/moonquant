// Ported from QuantLib v1.44 ql/experimental/credit/issuer.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/issuer.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2009 StatPro Italia srl
// Copyright (C) 2009 Jose Aparicio

///|
pub type IssuerKeyCurvePair = (
  DefaultProbKey,
  @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure],
)

///|
/// Read-only access to an issuer's probability curve handle.
pub struct IssuerProbabilityHandle {
  priv handle : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure]
}

///|
pub fn IssuerProbabilityHandle::empty(self : IssuerProbabilityHandle) -> Bool {
  self.handle.empty()
}

///|
pub fn IssuerProbabilityHandle::get(
  self : IssuerProbabilityHandle,
) -> &@credit_ts.DefaultProbabilityTermStructure raise @base.QlError {
  self.handle.get()
}

///|
/// Keep the underlying handle's observer identity while hiding its mutators.
pub impl @observe.Observable for IssuerProbabilityHandle with fn node(self) {
  @observe.Observable::node(self.handle)
}

///|
/// Events are ordered by date, matching QuantLib's earlier_than comparator.
pub struct DefaultEventSet {
  priv events : Array[&DefaultEventBehavior]
}

///|
pub fn DefaultEventSet::new(
  events? : ArrayView[&DefaultEventBehavior],
) -> DefaultEventSet {
  let ordered = []
  let event_view = events.unwrap_or([])
  for event_index in 0..<event_view.length() {
    let event = event_view[event_index]
    let mut insertion_index = 0
    while insertion_index < ordered.length() &&
          earlier_than_default_event(ordered[insertion_index], event) {
      insertion_index = insertion_index + 1
    }
    if insertion_index == ordered.length() {
      ordered.push(event)
    } else if earlier_than_default_event(event, ordered[insertion_index]) {
      ordered.insert(insertion_index, event)
    }
  }
  { events: ordered, }
}

///|
pub fn DefaultEventSet::events(
  self : DefaultEventSet,
) -> Array[&DefaultEventBehavior] {
  self.events.copy()
}

///|
pub struct Issuer {
  priv probabilities : Array[IssuerKeyCurvePair]
  priv events : DefaultEventSet
}

///|
pub fn Issuer::new(
  probabilities? : ArrayView[IssuerKeyCurvePair],
  events? : DefaultEventSet,
) -> Issuer {
  let probability_list = []
  let probability_view = probabilities.unwrap_or([])
  for probability_index in 0..<probability_view.length() {
    probability_list.push(probability_view[probability_index])
  }
  {
    probabilities: probability_list,
    events: events.unwrap_or(DefaultEventSet::new()),
  }
}

///|
pub fn Issuer::from_event_types(
  event_types : ArrayView[Array[DefaultType]],
  currencies : ArrayView[@currency.Currency],
  seniorities : ArrayView[Seniority],
  curves : ArrayView[
    @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure],
  ],
  events? : DefaultEventSet,
) -> Issuer raise @base.QlError {
  @base.ql_require(
    event_types.length() == curves.length() &&
    curves.length() == currencies.length() &&
    currencies.length() == seniorities.length(),
    "Incompatible size of Issuer parameters.",
  )
  let probabilities = []
  for i in 0..<event_types.length() {
    let key = DefaultProbKey::new(event_types[i], currencies[i], seniorities[i])
    probabilities.push((key, curves[i]))
  }
  Issuer::new(probabilities~, events?)
}

///|
pub fn Issuer::defaultProbability(
  self : Issuer,
  key : DefaultProbKey,
) -> IssuerProbabilityHandle raise @base.QlError {
  for probability in self.probabilities {
    if key == probability.0 {
      return { handle: probability.1, }
    }
  }
  @base.ql_fail("Probability curve not available.")
}

///|
pub fn Issuer::defaultedBetween(
  self : Issuer,
  start : @time.Date,
  end : @time.Date,
  key : DefaultProbKey,
  include_ref_date? : Bool,
) -> &DefaultEventBehavior? raise @base.QlError {
  let include_ref_date = include_ref_date.unwrap_or(false)
  for event in self.events.events {
    if event.matchesDefaultKey(key) &&
      !@observe.Event::has_occurred(
        event,
        ref_date=start,
        include_ref_date=Some(include_ref_date),
      ) &&
      @observe.Event::has_occurred(
        event,
        ref_date=end,
        include_ref_date=Some(include_ref_date),
      ) {
      return Some(event)
    }
  }
  None
}

///|
pub fn Issuer::defaultsBetween(
  self : Issuer,
  start : @time.Date,
  end : @time.Date,
  contract_key : DefaultProbKey,
  include_ref_date : Bool,
) -> Array[&DefaultEventBehavior] raise @base.QlError {
  let defaults = []
  for event in self.events.events {
    if event.matchesDefaultKey(contract_key) &&
      !@observe.Event::has_occurred(
        event,
        ref_date=start,
        include_ref_date=Some(include_ref_date),
      ) &&
      @observe.Event::has_occurred(
        event,
        ref_date=end,
        include_ref_date=Some(include_ref_date),
      ) {
      defaults.push(event)
    }
  }
  defaults
}
