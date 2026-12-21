// Ported from QuantLib v1.44 ql/instruments/claim.hpp.
// Ported from QuantLib v1.44 ql/instruments/claim.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 StatPro Italia srl

///|
/// State shared by Claim implementations, including the observer node.
pub struct ClaimBase {
  priv node_ : @observe.Node
}

///|
pub fn ClaimBase::new() -> Self {
  { node_: @observe.Node::new(), }
}

///|
pub fn ClaimBase::node(self : Self) -> @observe.Node {
  self.node_
}

///|
/// Claim behavior shared by standalone claims and derived claims.
pub(open) trait Claim: @observe.Observable {
  fn claim_base(Self) -> ClaimBase
  fn amount(Self, @time.Date, Double, Double) -> Double raise @base.QlError
  fn as_face_value_claim(Self) -> FaceValueClaim? = _
  fn update(Self) -> Unit = _
}

///|
impl Claim with fn update(self) {
  @observe.Observable::node(self).touch()
}

///|
impl Claim with fn as_face_value_claim(_) {
  None
}

///|
/// Claim on a notional.
pub struct FaceValueClaim {
  priv claim_base_ : ClaimBase
}

///|
pub fn FaceValueClaim::new() -> Self {
  { claim_base_: ClaimBase::new(), }
}

///|
pub impl Claim for FaceValueClaim with fn claim_base(self) {
  self.claim_base_
}

///|
pub impl Claim for FaceValueClaim with fn amount(_, _, notional, recovery_rate) {
  notional * (1.0 - recovery_rate)
}

///|
pub impl Claim for FaceValueClaim with fn as_face_value_claim(self) {
  Some(self)
}

///|
pub impl @observe.Observable for FaceValueClaim with fn node(self) {
  self.claim_base_.node()
}

///|
/// Claim on a reference security's notional, including accrued interest.
pub struct FaceValueAccrualClaim {
  priv claim_base_ : ClaimBase
  priv reference_security_ : &@bonds.Bond
}

///|
pub fn FaceValueAccrualClaim::new(
  reference_security : &@bonds.Bond,
) -> Self raise @base.QlError {
  let claim = {
    claim_base_: ClaimBase::new(),
    reference_security_: reference_security,
  }
  claim.claim_base_
  .node()
  .register_with(@observe.Observable::node(reference_security))
  claim
}

///|
pub impl Claim for FaceValueAccrualClaim with fn claim_base(self) {
  self.claim_base_
}

///|
pub impl Claim for FaceValueAccrualClaim with fn amount(
  self,
  date,
  notional,
  recovery_rate,
) raise {
  let accrual = @bonds.Bond::accrued_amount(self.reference_security_, date~) /
    @bonds.Bond::notional(self.reference_security_, date~)
  notional * (1.0 - recovery_rate - accrual)
}

///|
pub impl @observe.Observable for FaceValueAccrualClaim with fn node(self) {
  self.claim_base_.node()
}
