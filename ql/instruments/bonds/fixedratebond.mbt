// Ported from QuantLib v1.44 ql/instruments/bonds/fixedratebond.hpp.
// Ported from QuantLib v1.44 ql/instruments/bonds/fixedratebond.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Jeff Yu
// Copyright (C) 2004 M-Dimension Consulting Inc.
// Copyright (C) 2005, 2006, 2007, 2008, 2010 StatPro Italia srl
// Copyright (C) 2007, 2008, 2009, 2010 Ferdinando Ametrano
// Copyright (C) 2009 Piter Dias

///|
/// Fixed-rate bond with simple annual compounding coupon rates.
pub struct FixedRateBond {
  priv bond : BondBase
  priv frequency_ : @time.Frequency
  priv day_counter_ : @time.DayCounter
  priv first_period_day_counter_ : @time.DayCounter
}

///|
pub fn FixedRateBond::new(
  settlement_days : Int32,
  face_amount : Double,
  schedule : @schedules.Schedule,
  coupons : Array[Double],
  accrual_day_counter : @time.DayCounter,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  redemption~ : Double = 100.0,
  issue_date~ : @time.Date = @base.null(),
  payment_calendar? : @time.Calendar,
  ex_coupon_period~ : @time.Period = @time.Period::new(0, @time.Days),
  ex_coupon_calendar? : @time.Calendar,
  ex_coupon_convention~ : @time.BusinessDayConvention = @time.Unadjusted,
  ex_coupon_end_of_month~ : Bool = false,
  first_period_day_counter~ : @time.DayCounter = @time.DayCounter::new(),
) -> Self raise @base.QlError {
  let calendar = match payment_calendar {
    Some(value) if !value.empty() => value
    Some(_) => schedule.calendar()
    None => schedule.calendar()
  }
  let frequency = if schedule.has_tenor() {
    schedule.tenor().frequency()
  } else {
    @time.NoFrequency
  }
  let flows = @core.FixedRateLeg::new(schedule)
    .with_notionals([face_amount])
    .with_coupon_rates(coupons, accrual_day_counter)
    .with_first_period_day_counter(first_period_day_counter)
    .with_payment_calendar(calendar)
    .with_payment_adjustment(payment_convention)
    .with_ex_coupon_period(
      ex_coupon_period,
      ex_coupon_calendar.unwrap_or(@time.Calendar::new()),
      ex_coupon_convention,
      end_of_month=ex_coupon_end_of_month,
    )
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
  {
    bond,
    frequency_: frequency,
    day_counter_: accrual_day_counter,
    first_period_day_counter_: first_period_day_counter,
  }
}

///|
pub fn FixedRateBond::frequency(self : Self) -> @time.Frequency {
  self.frequency_
}

///|
pub fn FixedRateBond::dayCounter(self : Self) -> @time.DayCounter {
  self.day_counter_
}

///|
pub fn FixedRateBond::firstPeriodDayCounter(self : Self) -> @time.DayCounter {
  self.first_period_day_counter_
}

///|
pub impl Bond for FixedRateBond with fn bond_base(self) {
  self.bond
}

///|
pub impl @observe.Observable for FixedRateBond with fn node(self) {
  self.bond.instrument().node()
}

///|
pub impl @valuation.Instrument for FixedRateBond with fn base(self) {
  self.bond.instrument()
}

///|
pub impl @valuation.Instrument for FixedRateBond with fn is_expired(self) raise {
  Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for FixedRateBond with fn setup_expired(self) {
  Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for FixedRateBond with fn deep_update(self) {
  Bond::deep_update_bond(self)
}
