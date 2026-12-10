// Ported from QuantLib v1.44 ql/experimental/credit/defaulttype.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/defaulttype.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 StatPro Italia srl
// Copyright (C) 2009 Jose Aparicio

///|
#derive(Eq)
pub(all) enum Seniority {
  SecDom
  SnrFor
  SubLT2
  JrSubT2
  PrefT1
  NoSeniority
}

///|
#derive(Eq)
pub(all) enum AtomicDefault {
  Restructuring
  Bankruptcy
  FailureToPay
  RepudiationMoratorium
  Acceleration
  Default
  Downgrade
  MergerEvent
}

///|
#derive(Eq)
pub(all) enum Restructuring {
  NoRestructuring
  ModifiedRestructuring
  ModifiedModifiedRestructuring
  FullRestructuring
  AnyRestructuring
}

///|
// The C++ enum synonyms share the same value as the canonical variants.
pub fn Seniority::senior_sec() -> Seniority {
  SecDom
}

///|
pub fn Seniority::senior_un_sec() -> Seniority {
  SnrFor
}

///|
pub fn Seniority::sub_tier1() -> Seniority {
  PrefT1
}

///|
pub fn Seniority::sub_upper_tier2() -> Seniority {
  JrSubT2
}

///|
pub fn Seniority::sub_lowe_tier2() -> Seniority {
  SubLT2
}

///|
pub fn AtomicDefault::obligation_acceleration() -> AtomicDefault {
  Acceleration
}

///|
pub fn AtomicDefault::obligation_default() -> AtomicDefault {
  Default
}

///|
pub fn AtomicDefault::cross_default() -> AtomicDefault {
  Default
}

///|
pub fn Restructuring::xr() -> Restructuring {
  NoRestructuring
}

///|
pub fn Restructuring::mr() -> Restructuring {
  ModifiedRestructuring
}

///|
pub fn Restructuring::mm() -> Restructuring {
  ModifiedModifiedRestructuring
}

///|
pub fn Restructuring::cr() -> Restructuring {
  FullRestructuring
}

///|
pub struct DefaultType {
  priv default_type_ : AtomicDefault
  priv restructuring_type_ : Restructuring
  priv failure_to_pay_ : FailureToPay?
}

///|
pub fn DefaultType::new(
  default_type? : AtomicDefault,
  restructuring_type? : Restructuring,
) -> DefaultType raise @base.QlError {
  let default_type = default_type.unwrap_or(Bankruptcy)
  let restructuring_type = restructuring_type.unwrap_or(NoRestructuring)
  @base.ql_require(
    (default_type == Restructuring) != (restructuring_type == NoRestructuring),
    "Incoherent credit event type definition.",
  )
  {
    default_type_: default_type,
    restructuring_type_: restructuring_type,
    failure_to_pay_: None,
  }
}

///|
/// Recovers the contractual event retained by the base view. This corresponds
/// to the C++ downcast from DefaultType to FailureToPay (K0053).
pub fn DefaultType::as_failure_to_pay(self : DefaultType) -> FailureToPay? {
  self.failure_to_pay_
}

///|
pub fn DefaultType::default_type(self : DefaultType) -> AtomicDefault {
  self.default_type_
}

///|
pub fn DefaultType::restructuring_type(self : DefaultType) -> Restructuring {
  self.restructuring_type_
}

///|
pub fn DefaultType::is_restructuring(self : DefaultType) -> Bool {
  self.restructuring_type_ != NoRestructuring
}

///|
pub fn DefaultType::contains_default_type(
  self : DefaultType,
  default_type : AtomicDefault,
) -> Bool {
  self.default_type_ == default_type
}

///|
pub fn DefaultType::contains_restructuring_type(
  self : DefaultType,
  restructuring_type : Restructuring,
) -> Bool {
  self.restructuring_type_ == restructuring_type ||
  restructuring_type == AnyRestructuring
}

///|
pub impl Eq for DefaultType with fn equal(self, other) {
  self.default_type_ == other.default_type_ &&
  self.restructuring_type_ == other.restructuring_type_
}

///|
pub struct FailureToPay {
  priv default_type_ : DefaultType
  priv grace_period_ : @time.Period
  priv amount_required_ : Double
}

///|
pub fn FailureToPay::new(
  grace_period : @time.Period,
  amount_required? : Double,
) -> FailureToPay {
  {
    default_type_: {
      default_type_: FailureToPay,
      restructuring_type_: NoRestructuring,
      failure_to_pay_: None,
    },
    grace_period_: grace_period.copy(),
    amount_required_: amount_required.unwrap_or(1.0e6),
  }
}

///|
pub fn FailureToPay::as_default_type(self : FailureToPay) -> DefaultType {
  { ..self.default_type_, failure_to_pay_: Some(self), }
}

///|
pub fn FailureToPay::default_type(self : FailureToPay) -> AtomicDefault {
  self.default_type_.default_type()
}

///|
pub fn FailureToPay::restructuring_type(self : FailureToPay) -> Restructuring {
  self.default_type_.restructuring_type()
}

///|
pub fn FailureToPay::is_restructuring(self : FailureToPay) -> Bool {
  self.default_type_.is_restructuring()
}

///|
pub fn FailureToPay::contains_default_type(
  self : FailureToPay,
  event : AtomicDefault,
) -> Bool {
  self.default_type_.contains_default_type(event)
}

///|
pub fn FailureToPay::contains_restructuring_type(
  self : FailureToPay,
  event : Restructuring,
) -> Bool {
  self.default_type_.contains_restructuring_type(event)
}

///|
pub impl Eq for FailureToPay with fn equal(self, other) {
  self.default_type_ == other.default_type_
}

///|
pub fn FailureToPay::amount_required(self : FailureToPay) -> Double {
  self.amount_required_
}

///|
pub fn FailureToPay::grace_period(self : FailureToPay) -> @time.Period {
  self.grace_period_.copy()
}
