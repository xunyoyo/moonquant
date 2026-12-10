// Ported from QuantLib v1.44 ql/instruments/bonds/amortizingfloatingratebond.hpp.
// Ported from QuantLib v1.44 ql/instruments/bonds/amortizingfloatingratebond.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Simon Ibbotson

///|
pub struct AmortizingFloatingRateBond {
  priv bond : BondBase
}

///|
pub fn AmortizingFloatingRateBond::new(
  settlement_days : Int32,
  notionals : Array[Double],
  schedule : @schedules.Schedule,
  index : @indexes.IborIndex,
  accrual_day_counter : @time.DayCounter,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  fixing_days~ : Int32 = @base.null(),
  gearings~ : Array[Double] = [1.0],
  spreads~ : Array[Double] = [0.0],
  caps~ : Array[Double] = [],
  floors~ : Array[Double] = [],
  in_arrears~ : Bool = false,
  issue_date~ : @time.Date = @base.null(),
  ex_coupon_period~ : @time.Period = @time.Period::new(0, @time.Days),
  ex_coupon_calendar? : @time.Calendar,
  ex_coupon_convention~ : @time.BusinessDayConvention = @time.Unadjusted,
  ex_coupon_end_of_month~ : Bool = false,
  redemptions~ : Array[Double] = [100.0],
  payment_lag~ : Int32 = 0,
) -> Self raise @base.QlError {
  let fixing_days = if @base.is_null(fixing_days) {
    @indexes.InterestRateIndex::fixing_days(index)
  } else {
    fixing_days
  }
  let bond = BondBase::new(settlement_days, schedule.calendar(), issue_date~)
  bond.maturity_date_ = schedule.end_date()
  bond.cashflows_ = @coupons_swaps.IborLeg::new(schedule, index)
    .with_notionals(notionals)
    .with_payment_day_counter(accrual_day_counter)
    .with_payment_adjustment(payment_convention)
    .with_fixing_days_array([fixing_days])
    .with_payment_lag(payment_lag)
    .with_gearings(gearings)
    .with_spreads(spreads)
    .with_caps(caps)
    .with_floors(floors)
    .with_ex_coupon_period(
      ex_coupon_period,
      ex_coupon_calendar.unwrap_or(@time.Calendar::new()),
      ex_coupon_convention,
      end_of_month=ex_coupon_end_of_month,
    )
    .in_arrears(flag=in_arrears)
    .build()
  bond.add_redemptions_to_cashflows(redemption_percentages=redemptions)
  @base.ql_require(!bond.cashflows_.is_empty(), "bond with no cashflows!")
  @observe.Observable::node(bond).register_with(
    @observe.Observable::node(index),
  )
  { bond, }
}

///|
pub impl Bond for AmortizingFloatingRateBond with fn bond_base(self) {
  self.bond
}

///|
pub impl @observe.Observable for AmortizingFloatingRateBond with fn node(self) {
  self.bond.instrument().node()
}

///|
pub impl @valuation.Instrument for AmortizingFloatingRateBond with fn base(self) {
  self.bond.instrument()
}

///|
pub impl @valuation.Instrument for AmortizingFloatingRateBond with fn is_expired(
  self,
) raise {
  Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for AmortizingFloatingRateBond with fn setup_expired(
  self,
) {
  Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for AmortizingFloatingRateBond with fn deep_update(
  self,
) {
  Bond::deep_update_bond(self)
}
