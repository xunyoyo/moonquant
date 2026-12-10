// Ported from QuantLib v1.44 ql/instruments/bonds/zerocouponbond.hpp.
// Ported from QuantLib v1.44 ql/instruments/bonds/zerocouponbond.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2008 StatPro Italia srl
// Copyright (C) 2007 Ferdinando Ametrano

///|
/// Zero-coupon bond.
pub struct ZeroCouponBond {
  bond : BondBase
}

///|
pub fn ZeroCouponBond::new(
  settlement_days : Int32,
  calendar : @time.Calendar,
  face_amount : Double,
  maturity_date : @time.Date,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  redemption~ : Double = 100.0,
  issue_date~ : @time.Date = @base.null(),
) -> Self raise @base.QlError {
  let bond = BondBase::new(settlement_days, calendar, issue_date~)
  bond.maturity_date_ = maturity_date
  let redemption_date = calendar.adjust(
    maturity_date,
    convention=payment_convention,
  )
  bond.set_single_redemption(face_amount, redemption, redemption_date)
  { bond, }
}

///|
pub impl Bond for ZeroCouponBond with fn bond_base(self) {
  self.bond
}

///|
pub impl @observe.Observable for ZeroCouponBond with fn node(self) {
  self.bond.instrument().node()
}

///|
pub impl @valuation.Instrument for ZeroCouponBond with fn base(self) {
  self.bond.instrument()
}

///|
pub impl @valuation.Instrument for ZeroCouponBond with fn is_expired(self) raise {
  Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for ZeroCouponBond with fn setup_expired(self) {
  Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for ZeroCouponBond with fn deep_update(self) {
  Bond::deep_update_bond(self)
}
