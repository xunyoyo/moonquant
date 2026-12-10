// Ported from QuantLib v1.44 ql/instruments/bonds/cmsratebond.hpp.
// Ported from QuantLib v1.44 ql/instruments/bonds/cmsratebond.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2006, 2007 Chiara Fornarola

///|
pub struct CmsRateBond {
  priv bond : BondBase
}

///|
pub fn CmsRateBond::new(
  settlement_days : Int32,
  face_amount : Double,
  schedule : @schedules.Schedule,
  index : &@coupons_swaps.SwapIndex,
  payment_day_counter : @time.DayCounter,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  fixing_days~ : Int32 = @base.null(),
  gearings~ : Array[Double] = [1.0],
  spreads~ : Array[Double] = [0.0],
  caps~ : Array[Double] = [],
  floors~ : Array[Double] = [],
  in_arrears~ : Bool = false,
  redemption~ : Double = 100.0,
  issue_date~ : @time.Date = @base.null(),
) -> Self raise @base.QlError {
  let fixing_days = if @base.is_null(fixing_days) {
    @indexes.InterestRateIndex::fixing_days(index)
  } else {
    fixing_days
  }
  let bond = BondBase::new(settlement_days, schedule.calendar(), issue_date~)
  bond.maturity_date_ = schedule.end_date()
  bond.cashflows_ = @coupons_swaps.CmsLeg::new(schedule, index)
    .with_notional(face_amount)
    .with_payment_day_counter(payment_day_counter)
    .with_payment_adjustment(payment_convention)
    .with_fixing_days([fixing_days])
    .with_gearings(gearings)
    .with_spreads(spreads)
    .with_caps(caps)
    .with_floors(floors)
    .in_arrears(flag=in_arrears)
    .build()
  bond.add_redemptions_to_cashflows(redemption_percentages=[redemption])
  @base.ql_require(!bond.cashflows_.is_empty(), "bond with no cashflows!")
  @base.ql_require(
    bond.redemptions_.length() == 1,
    "multiple redemptions created",
  )
  @observe.Observable::node(bond).register_with(
    @observe.Observable::node(index),
  )
  { bond, }
}

///|
pub impl Bond for CmsRateBond with fn bond_base(self) {
  self.bond
}

///|
pub impl @observe.Observable for CmsRateBond with fn node(self) {
  self.bond.instrument().node()
}

///|
pub impl @valuation.Instrument for CmsRateBond with fn base(self) {
  self.bond.instrument()
}

///|
pub impl @valuation.Instrument for CmsRateBond with fn is_expired(self) raise {
  Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for CmsRateBond with fn setup_expired(self) {
  Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for CmsRateBond with fn deep_update(self) {
  Bond::deep_update_bond(self)
}
