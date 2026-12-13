// Ported from QuantLib v1.44 ql/experimental/credit/defaultprobabilitykey.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/defaultprobabilitykey.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 StatPro Italia srl
// Copyright (C) 2009 Jose Aparicio

///|
pub struct DefaultProbKey {
  priv event_types_ : Array[DefaultType]
  priv obligation_currency_ : @currency.Currency
  priv seniority_ : Seniority
}

///|
pub fn DefaultProbKey::new(
  event_types : Array[DefaultType],
  currency : @currency.Currency,
  seniority : Seniority,
) -> DefaultProbKey raise @base.QlError {
  for i in 0..<event_types.length() {
    for j in 0..<i {
      @base.ql_require(
        event_types[i].default_type() != event_types[j].default_type(),
        "Duplicated event type in contract definition",
      )
    }
  }
  {
    event_types_: event_types.copy(),
    obligation_currency_: currency,
    seniority_: seniority,
  }
}

///|
pub fn DefaultProbKey::empty() -> DefaultProbKey {
  {
    event_types_: [],
    obligation_currency_: Default::default(),
    seniority_: NoSeniority,
  }
}

///|
pub fn DefaultProbKey::currency(self : DefaultProbKey) -> @currency.Currency {
  self.obligation_currency_
}

///|
pub fn DefaultProbKey::seniority(self : DefaultProbKey) -> Seniority {
  self.seniority_
}

///|
/// Returns a copy of the protected C++ event vector, following K0033.
pub fn DefaultProbKey::event_types(self : DefaultProbKey) -> Array[DefaultType] {
  self.event_types_.copy()
}

///|
pub fn DefaultProbKey::size(self : DefaultProbKey) -> Int32 {
  self.event_types_.length()
}

///|
pub impl Eq for DefaultProbKey with fn equal(self, other) {
  if self.seniority_ != other.seniority_ ||
    self.obligation_currency_ != other.obligation_currency_ ||
    self.event_types_.length() != other.event_types_.length() {
    return false
  }
  for event in other.event_types_ {
    let mut found = false
    for candidate in self.event_types_ {
      if candidate == event {
        found = true
      }
    }
    if !found {
      return false
    }
  }
  true
}

///|
pub struct NorthAmericaCorpDefaultKey {
  priv key : DefaultProbKey
}

///|
pub fn NorthAmericaCorpDefaultKey::new(
  currency : @currency.Currency,
  seniority : Seniority,
  grace_failure_to_pay? : @time.Period,
  amount_failure? : Double,
  restructuring_type? : Restructuring,
) -> NorthAmericaCorpDefaultKey raise @base.QlError {
  let event_types = [
    FailureToPay::new(
      grace_failure_to_pay.unwrap_or(@time.Period::new(30, @time.Days)),
      amount_required=amount_failure.unwrap_or(1.0e6),
    ).as_default_type(),
    DefaultType::new(
      default_type=Bankruptcy,
      restructuring_type=NoRestructuring,
    ),
  ]
  let restructuring_type = restructuring_type.unwrap_or(FullRestructuring)
  if restructuring_type != NoRestructuring {
    event_types.push(
      DefaultType::new(default_type=Restructuring, restructuring_type~),
    )
  }
  { key: DefaultProbKey::new(event_types, currency, seniority), }
}

///|
/// Returns the underlying key for APIs that take a DefaultProbKey.
pub fn NorthAmericaCorpDefaultKey::as_default_prob_key(
  self : NorthAmericaCorpDefaultKey,
) -> DefaultProbKey {
  self.key
}

///|
pub fn NorthAmericaCorpDefaultKey::currency(
  self : NorthAmericaCorpDefaultKey,
) -> @currency.Currency {
  self.key.currency()
}

///|
pub fn NorthAmericaCorpDefaultKey::seniority(
  self : NorthAmericaCorpDefaultKey,
) -> Seniority {
  self.key.seniority()
}

///|
/// Returns a copy of the inherited C++ event vector, following K0033.
pub fn NorthAmericaCorpDefaultKey::event_types(
  self : NorthAmericaCorpDefaultKey,
) -> Array[DefaultType] {
  self.key.event_types()
}

///|
pub fn NorthAmericaCorpDefaultKey::size(
  self : NorthAmericaCorpDefaultKey,
) -> Int32 {
  self.key.size()
}

///|
pub impl Eq for NorthAmericaCorpDefaultKey with fn equal(self, other) {
  self.key == other.key
}
