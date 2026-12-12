// Ported from QuantLib v1.44 ql/instruments/bonds/amortizingfixedratebond.hpp.
// Ported from QuantLib v1.44 ql/instruments/bonds/amortizingfixedratebond.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Simon Ibbotson

///|
pub struct AmortizingFixedRateBond {
  priv bond : BondBase
  priv frequency_ : @time.Frequency
  priv day_counter_ : @time.DayCounter
}

///|
pub fn AmortizingFixedRateBond::new(
  settlement_days : Int32,
  notionals : Array[Double],
  schedule : @schedules.Schedule,
  coupons : Array[Double],
  accrual_day_counter : @time.DayCounter,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  issue_date~ : @time.Date = @base.null(),
  ex_coupon_period~ : @time.Period = @time.Period::new(0, @time.Days),
  ex_coupon_calendar? : @time.Calendar,
  ex_coupon_convention~ : @time.BusinessDayConvention = @time.Unadjusted,
  ex_coupon_end_of_month~ : Bool = false,
  redemptions~ : Array[Double] = [100.0],
  payment_lag~ : Int32 = 0,
) -> Self raise @base.QlError {
  let frequency = schedule.tenor().frequency()
  let bond = BondBase::new(settlement_days, schedule.calendar(), issue_date~)
  bond.maturity_date_ = schedule.end_date()
  bond.cashflows_ = @core.FixedRateLeg::new(schedule)
    .with_notionals(notionals)
    .with_coupon_rates(coupons, accrual_day_counter)
    .with_payment_adjustment(payment_convention)
    .with_payment_lag(payment_lag)
    .with_ex_coupon_period(
      ex_coupon_period,
      ex_coupon_calendar.unwrap_or(@time.Calendar::new()),
      ex_coupon_convention,
      end_of_month=ex_coupon_end_of_month,
    )
    .build()
  bond.add_redemptions_to_cashflows(redemption_percentages=redemptions)
  @base.ql_require(!bond.cashflows_.is_empty(), "bond with no cashflows!")
  { bond, frequency_: frequency, day_counter_: accrual_day_counter, }
}

///|
pub fn AmortizingFixedRateBond::frequency(self : Self) -> @time.Frequency {
  self.frequency_
}

///|
pub fn AmortizingFixedRateBond::dayCounter(self : Self) -> @time.DayCounter {
  self.day_counter_
}

///|
pub impl Bond for AmortizingFixedRateBond with fn bond_base(self) {
  self.bond
}

///|
pub impl @observe.Observable for AmortizingFixedRateBond with fn node(self) {
  self.bond.instrument().node()
}

///|
pub impl @valuation.Instrument for AmortizingFixedRateBond with fn base(self) {
  self.bond.instrument()
}

///|
pub impl @valuation.Instrument for AmortizingFixedRateBond with fn is_expired(
  self,
) raise {
  Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for AmortizingFixedRateBond with fn setup_expired(
  self,
) {
  Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for AmortizingFixedRateBond with fn deep_update(
  self,
) {
  Bond::deep_update_bond(self)
}

///|
pub fn sinkingSchedule(
  start_date : @time.Date,
  bond_length : @time.Period,
  frequency : @time.Frequency,
  payment_calendar : @time.Calendar,
) -> @schedules.Schedule raise @base.QlError {
  let maturity_date = start_date.add_period(bond_length)
  @schedules.Schedule::new(
    start_date,
    maturity_date,
    @time.Period::from_frequency(frequency),
    payment_calendar,
    @time.Unadjusted,
    @time.Unadjusted,
    @time.Backward,
    false,
  )
}

///|
fn period_day_bounds(
  period : @time.Period,
) -> (Int32, Int32) raise @base.QlError {
  match period.units() {
    @time.Days => (period.length(), period.length())
    @time.Weeks => (7 * period.length(), 7 * period.length())
    @time.Months => (28 * period.length(), 31 * period.length())
    @time.Years => (365 * period.length(), 366 * period.length())
    _ => @base.ql_fail("unknown time unit")
  }
}

///|
pub fn sinkingNotionals(
  bond_length : @time.Period,
  frequency : @time.Frequency,
  coupon_rate : Double,
  initial_notional : Double,
) -> Array[Double] raise @base.QlError {
  let sub_period = @time.Period::from_frequency(frequency)
  let (min_super, max_super) = period_day_bounds(bond_length)
  let (min_sub, max_sub) = period_day_bounds(sub_period)
  let low = (min_super.to_double() / max_sub.to_double()).floor().to_int()
  let high = (max_super.to_double() / min_sub.to_double()).ceil().to_int()
  let mut n_periods = 0
  let mut period_count = low
  while period_count <= high {
    if sub_period.multiply(period_count).equal_checked(bond_length) {
      n_periods = period_count
      break
    }
    period_count = period_count + 1
  }
  @base.ql_require(
    n_periods > 0,
    "Bond frequency is incompatible with the maturity tenor",
  )
  let notionals = Array::make(n_periods + 1, 0.0)
  notionals[0] = initial_notional
  let coupon = coupon_rate / frequency.to_int().to_double()
  let total_value = @core_math.pow(1.0 + coupon, n_periods.to_double())
  let mut compounded_interest = 1.0
  for i in 0..<(n_periods - 1) {
    compounded_interest = compounded_interest * (1.0 + coupon)
    notionals[i + 1] = if coupon < 1.0e-12 {
      initial_notional * (1.0 - (i + 1).to_double() / n_periods.to_double())
    } else {
      initial_notional *
      (
        compounded_interest -
        (compounded_interest - 1.0) / (1.0 - 1.0 / total_value)
      )
    }
  }
  notionals
}
