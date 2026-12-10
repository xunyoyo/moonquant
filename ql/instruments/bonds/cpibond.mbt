// Ported from QuantLib v1.44 ql/instruments/bonds/cpibond.hpp.
// Ported from QuantLib v1.44 ql/instruments/bonds/cpibond.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010, 2011 Chris Kenyon

///|
/// CPI bond, including the deprecated growth-only construction mode.
pub struct CPIBond {
  priv bond : BondBase
  priv frequency_ : @time.Frequency
  priv day_counter_ : @time.DayCounter
  priv growth_only_ : Bool
  priv base_cpi_ : Double
  priv observation_lag_ : @time.Period
  priv cpi_index_ : @inflation_index.ZeroInflationIndex
  priv observation_interpolation_ : @inflation_index.InterpolationType
}

///|
pub fn CPIBond::new(
  settlement_days : Int32,
  face_amount : Double,
  base_cpi : Double,
  observation_lag : @time.Period,
  cpi_index : @inflation_index.ZeroInflationIndex,
  observation_interpolation : @inflation_index.InterpolationType,
  schedule : @schedules.Schedule,
  coupons : Array[Double],
  accrual_day_counter : @time.DayCounter,
  growth_only~ : Bool = false,
  payment_convention~ : @time.BusinessDayConvention = @time.ModifiedFollowing,
  issue_date~ : @time.Date = @base.null(),
  payment_calendar? : @time.Calendar,
  ex_coupon_period~ : @time.Period = @time.Period::new(0, @time.Days),
  ex_coupon_calendar? : @time.Calendar,
  ex_coupon_convention~ : @time.BusinessDayConvention = @time.Unadjusted,
  ex_coupon_end_of_month~ : Bool = false,
) -> Self raise @base.QlError {
  let calendar = match payment_calendar {
    Some(value) if !value.empty() => value
    Some(_) => schedule.calendar()
    None => schedule.calendar()
  }
  let frequency = schedule.tenor().frequency()
  let flows = @inflation.CPILeg::new(
      schedule,
      cpi_index,
      base_cpi,
      observation_lag.copy(),
    )
    .withNotionalsArray([face_amount, face_amount])
    .withFixedRatesArray(coupons)
    .withPaymentDayCounter(accrual_day_counter)
    .withPaymentAdjustment(payment_convention)
    .withPaymentCalendar(calendar)
    .withObservationInterpolation(observation_interpolation)
    .withSubtractInflationNominal(growth_only)
    .withExCouponPeriod(
      ex_coupon_period,
      ex_coupon_calendar.unwrap_or(@time.Calendar::new()),
      ex_coupon_convention,
      end_of_month=ex_coupon_end_of_month,
    )
    .build()
  let bond = BondBase::new(settlement_days, calendar, issue_date~)
  bond.maturity_date_ = schedule.end_date()
  bond.cashflows_ = flows
  bond.calculate_notionals_from_cashflows()
  @base.ql_require(!bond.cashflows_.is_empty(), "bond with no cashflows!")
  bond.redemptions_ = [bond.cashflows_[bond.cashflows_.length() - 1]]
  bond.register_cashflows()
  @observe.Observable::node(bond).register_with(
    @observe.Observable::node(cpi_index),
  )
  {
    bond,
    frequency_: frequency,
    day_counter_: accrual_day_counter,
    growth_only_: growth_only,
    base_cpi_: base_cpi,
    observation_lag_: observation_lag.copy(),
    cpi_index_: cpi_index,
    observation_interpolation_: observation_interpolation,
  }
}

///|
pub fn CPIBond::frequency(self : Self) -> @time.Frequency {
  self.frequency_
}

///|
pub fn CPIBond::dayCounter(self : Self) -> @time.DayCounter {
  self.day_counter_
}

///|
pub fn CPIBond::growthOnly(self : Self) -> Bool {
  self.growth_only_
}

///|
pub fn CPIBond::baseCPI(self : Self) -> Double {
  self.base_cpi_
}

///|
pub fn CPIBond::observationLag(self : Self) -> @time.Period {
  self.observation_lag_.copy()
}

///|
pub fn CPIBond::cpiIndex(self : Self) -> @inflation_index.ZeroInflationIndex {
  self.cpi_index_
}

///|
pub fn CPIBond::observationInterpolation(
  self : Self,
) -> @inflation_index.InterpolationType {
  self.observation_interpolation_
}

///|
pub impl Bond for CPIBond with fn bond_base(self) {
  self.bond
}

///|
pub impl @observe.Observable for CPIBond with fn node(self) {
  self.bond.instrument().node()
}

///|
pub impl @valuation.Instrument for CPIBond with fn base(self) {
  self.bond.instrument()
}

///|
pub impl @valuation.Instrument for CPIBond with fn is_expired(self) raise {
  Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for CPIBond with fn setup_expired(self) {
  Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for CPIBond with fn deep_update(self) {
  Bond::deep_update_bond(self)
}
