// Ported from QuantLib v1.44 ql/instruments/bonds/floatingratebond.hpp.
// Ported from QuantLib v1.44 ql/instruments/bonds/floatingratebond.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Chiara Fornarola

///|
/// Floating-rate bond, possibly capped and/or floored.
pub struct FloatingRateBond {
  priv bond : BondBase
}

///|
pub fn FloatingRateBond::new(
  settlement_days : Int32,
  face_amount : Double,
  schedule : @schedules.Schedule,
  ibor_index : @indexes.IborIndex,
  accrual_day_counter : @time.DayCounter,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  fixing_days~ : Int32 = @base.null(),
  gearings~ : Array[Double] = [1.0],
  spreads~ : Array[Double] = [0.0],
  caps~ : Array[Double] = [],
  floors~ : Array[Double] = [],
  in_arrears~ : Bool = false,
  redemption~ : Double = 100.0,
  issue_date~ : @time.Date = @base.null(),
  ex_coupon_period~ : @time.Period = @time.Period::new(0, @time.Days),
  ex_coupon_calendar? : @time.Calendar,
  ex_coupon_convention~ : @time.BusinessDayConvention = @time.Unadjusted,
  ex_coupon_end_of_month~ : Bool = false,
  fixing_convention~ : @time.BusinessDayConvention = @time.Preceding,
) -> Self raise @base.QlError {
  let calendar = schedule.calendar()
  let fixing_days = if @base.is_null(fixing_days) {
    @indexes.InterestRateIndex::fixing_days(ibor_index)
  } else {
    fixing_days
  }
  let flows = @coupons_swaps.IborLeg::new(schedule, ibor_index)
    .with_notionals([face_amount])
    .with_payment_day_counter(accrual_day_counter)
    .with_payment_adjustment(payment_convention)
    .with_fixing_days(fixing_days)
    .with_gearings(gearings)
    .with_spreads(spreads)
    .with_caps(caps)
    .with_floors(floors)
    .in_arrears(flag=in_arrears)
    .with_ex_coupon_period(
      ex_coupon_period,
      ex_coupon_calendar.unwrap_or(@time.Calendar::new()),
      ex_coupon_convention,
      end_of_month=ex_coupon_end_of_month,
    )
    .with_fixing_convention(fixing_convention)
    .build()
  let bond = BondBase::new(settlement_days, calendar, issue_date~)
  bond.maturity_date_ = schedule.end_date()
  bond.cashflows_ = flows
  bond.add_redemptions_to_cashflows(redemption_percentages=[redemption])
  @base.ql_require(!bond.cashflows_.is_empty(), "bond with no cashflows!")
  @base.ql_require(
    bond.redemptions_.length() == 1,
    "multiple redemptions created",
  )
  @observe.Observable::node(bond).register_with(
    @observe.Observable::node(ibor_index),
  )
  { bond, }
}

///|
pub impl Bond for FloatingRateBond with fn bond_base(self) {
  self.bond
}

///|
pub impl @observe.Observable for FloatingRateBond with fn node(self) {
  self.bond.instrument().node()
}

///|
pub impl @valuation.Instrument for FloatingRateBond with fn base(self) {
  self.bond.instrument()
}

///|
pub impl @valuation.Instrument for FloatingRateBond with fn is_expired(self) raise {
  Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for FloatingRateBond with fn setup_expired(self) {
  Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for FloatingRateBond with fn deep_update(self) {
  Bond::deep_update_bond(self)
}
