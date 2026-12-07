// Ported from QuantLib v1.44 ql/cashflows/cashflowvectors.hpp.
// Ported from QuantLib v1.44 ql/cashflows/cashflowvectors.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004 StatPro Italia srl
// Copyright (C) 2003, 2004, 2005 StatPro Italia srl
// Copyright (C) 2006, 2007 Cristina Duminuco
// Copyright (C) 2006, 2007 Giorgio Facchinetti
// Copyright (C) 2006 Mario Pucci
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2017 Joseph Jeisman
// Copyright (C) 2017 Fabrice Lecuyer

///|
/// Computes the fixed coupon rate after applying the optional floor and cap.
pub fn effective_fixed_rate(
  spreads : ArrayView[Double],
  caps : ArrayView[Double],
  floors : ArrayView[Double],
  i : Int32,
) -> Double {
  let mut result = @base.get(spreads, i, 0.0)
  let floor = @base.get(floors, i, @base.null())
  if !@base.is_null(floor) {
    result = if floor < result { result } else { floor }
  }
  let cap = @base.get(caps, i, @base.null())
  if !@base.is_null(cap) {
    result = if result < cap { result } else { cap }
  }
  result
}

///|
/// Reports whether the indexed floating coupon has neither a cap nor a floor.
pub fn no_option(
  caps : ArrayView[Double],
  floors : ArrayView[Double],
  i : Int32,
) -> Bool {
  @base.is_null(@base.get(caps, i, @base.null())) &&
  @base.is_null(@base.get(floors, i, @base.null()))
}

///|
/// Arguments needed to construct one floating coupon.
pub struct FloatingCouponSpec {
  payment_date : @time.Date
  nominal : Double
  accrual_start_date : @time.Date
  accrual_end_date : @time.Date
  fixing_days : Int32
  gearing : Double
  spread : Double
  cap : Double
  floor : Double
  reference_period_start : @time.Date
  reference_period_end : @time.Date
  payment_day_counter : @time.DayCounter
  is_in_arrears : Bool
  ex_coupon_date : @time.Date
  fixing_convention : @time.BusinessDayConvention
}

///|
/// Arguments passed to a digital coupon factory.
pub struct DigitalCouponSpec {
  underlying : &Coupon
  call_strike : Double
  call_position : @valuation.Position
  is_call_atm_included : Bool
  call_digital_payoff : Double
  put_strike : Double
  put_position : @valuation.Position
  is_put_atm_included : Bool
  put_digital_payoff : Double
  replication : DigitalReplication
  naked_option : Bool
}

///|
pub type CouponFactory = (FloatingCouponSpec) -> &Coupon raise

///|
pub type CappedFlooredCouponFactory = (FloatingCouponSpec) -> &Coupon raise

///|
pub type DigitalCouponFactory = (DigitalCouponSpec) -> &Coupon raise

///|
/// Builds floating and fixed coupons for each schedule period.
pub fn floating_leg(
  schedule : @schedules.Schedule,
  nominals : ArrayView[Double],
  fixing_days_factory : () -> Int32 raise,
  payment_day_counter : @time.DayCounter,
  payment_adjustment : @time.BusinessDayConvention,
  fixing_days : ArrayView[Int32],
  gearings : ArrayView[Double],
  spreads : ArrayView[Double],
  caps : ArrayView[Double],
  floors : ArrayView[Double],
  is_in_arrears : Bool,
  is_zero : Bool,
  floating_coupon_factory : CouponFactory,
  capped_floored_factory : CappedFlooredCouponFactory,
  payment_lag~ : Int32 = 0,
  payment_calendar~ : @time.Calendar = @time.Calendar::new(),
  ex_coupon_period~ : @time.Period = @time.Period::new(0, @time.Days),
  ex_coupon_calendar~ : @time.Calendar = @time.Calendar::new(),
  ex_coupon_adjustment~ : @time.BusinessDayConvention = @time.Unadjusted,
  ex_coupon_end_of_month~ : Bool = false,
  fixing_convention~ : @time.BusinessDayConvention = @time.Preceding,
) -> Leg raise {
  let n = schedule.size() - 1
  @base.ql_require(nominals.length() > 0, "no notional given")
  @base.ql_require(
    nominals.length() <= n,
    "too many nominals (" +
    nominals.length().to_string() +
    "), only " +
    n.to_string() +
    " required",
  )
  @base.ql_require(
    gearings.length() <= n,
    "too many gearings (" +
    gearings.length().to_string() +
    "), only " +
    n.to_string() +
    " required",
  )
  @base.ql_require(
    spreads.length() <= n,
    "too many spreads (" +
    spreads.length().to_string() +
    "), only " +
    n.to_string() +
    " required",
  )
  @base.ql_require(
    caps.length() <= n,
    "too many caps (" +
    caps.length().to_string() +
    "), only " +
    n.to_string() +
    " required",
  )
  @base.ql_require(
    floors.length() <= n,
    "too many floors (" +
    floors.length().to_string() +
    "), only " +
    n.to_string() +
    " required",
  )
  @base.ql_require(
    !is_zero || !is_in_arrears,
    "in-arrears and zero features are not compatible",
  )

  let calendar = schedule.calendar()
  let payment_calendar = if payment_calendar.empty() {
    calendar
  } else {
    payment_calendar
  }
  let last_payment_date = payment_calendar.advance(
    schedule.date(n),
    payment_lag,
    @time.Days,
    convention=payment_adjustment,
  )
  let ex_calendar = ex_coupon_calendar
  let leg : Leg = []
  for i = 0; i < n; i = i + 1 {
    let start = schedule.date(i)
    let end = schedule.date(i + 1)
    let payment_date = if is_zero {
      last_payment_date
    } else {
      payment_calendar.advance(
        end,
        payment_lag,
        @time.Days,
        convention=payment_adjustment,
      )
    }
    let mut ref_start = start
    let mut ref_end = end
    if i == 0 &&
      schedule.has_is_regular() &&
      schedule.has_tenor() &&
      !schedule.is_regular(i + 1) {
      ref_start = calendar.adjust(
        end.sub_period(schedule.tenor()),
        convention=schedule.business_day_convention(),
      )
    }
    if i == n - 1 &&
      schedule.has_is_regular() &&
      schedule.has_tenor() &&
      !schedule.is_regular(i + 1) {
      ref_end = calendar.adjust(
        start.add_period(schedule.tenor()),
        convention=schedule.business_day_convention(),
      )
    }
    let mut ex_coupon_date = @base.null()
    if ex_coupon_period != Default::default() {
      let actual_ex_calendar = if ex_calendar.empty() {
        calendar
      } else {
        ex_calendar
      }
      ex_coupon_date = actual_ex_calendar.advance_period(
        payment_date,
        -ex_coupon_period,
        convention=ex_coupon_adjustment,
        end_of_month=ex_coupon_end_of_month,
      )
    }
    let gearing = @base.get(gearings, i, 1.0)
    if gearing == 0.0 {
      let fixed_rate = effective_fixed_rate(spreads, caps, floors, i)
      let fixed_coupon = FixedRateCoupon::new(
        payment_date,
        @base.get(nominals, i, 1.0),
        fixed_rate,
        payment_day_counter,
        start,
        end,
        reference_period_start=ref_start,
        reference_period_end=ref_end,
        ex_coupon_date~,
      )
      leg.push(fixed_coupon)
    } else {
      let default_fixing_days = fixing_days_factory()
      let spec = {
        payment_date,
        nominal: @base.get(nominals, i, 1.0),
        accrual_start_date: start,
        accrual_end_date: end,
        fixing_days: @base.get(fixing_days, i, default_fixing_days),
        gearing,
        spread: @base.get(spreads, i, 0.0),
        cap: @base.get(caps, i, @base.null()),
        floor: @base.get(floors, i, @base.null()),
        reference_period_start: ref_start,
        reference_period_end: ref_end,
        payment_day_counter,
        is_in_arrears,
        ex_coupon_date,
        fixing_convention,
      }
      let coupon = if no_option(caps, floors, i) {
        floating_coupon_factory(spec)
      } else {
        capped_floored_factory(spec)
      }
      leg.push(coupon)
    }
  }
  leg
}

///|
/// Builds floating digital coupons for each schedule period.
pub fn floating_digital_leg(
  schedule : @schedules.Schedule,
  nominals : ArrayView[Double],
  fixing_days_factory : () -> Int32 raise,
  payment_day_counter : @time.DayCounter,
  payment_adjustment : @time.BusinessDayConvention,
  fixing_days : ArrayView[Int32],
  gearings : ArrayView[Double],
  spreads : ArrayView[Double],
  is_in_arrears : Bool,
  call_strikes : ArrayView[Double],
  call_position : @valuation.Position,
  is_call_atm_included : Bool,
  call_digital_payoffs : ArrayView[Double],
  put_strikes : ArrayView[Double],
  put_position : @valuation.Position,
  is_put_atm_included : Bool,
  put_digital_payoffs : ArrayView[Double],
  replication : DigitalReplication,
  floating_coupon_factory : CouponFactory,
  digital_coupon_factory : DigitalCouponFactory,
  naked_option~ : Bool = false,
) -> Leg raise {
  let n = schedule.size() - 1
  @base.ql_require(nominals.length() > 0, "no notional given")
  @base.ql_require(
    nominals.length() <= n,
    "too many nominals (" +
    nominals.length().to_string() +
    "), only " +
    n.to_string() +
    " required",
  )
  @base.ql_require(
    gearings.length() <= n,
    "too many gearings (" +
    gearings.length().to_string() +
    "), only " +
    n.to_string() +
    " required",
  )
  @base.ql_require(
    spreads.length() <= n,
    "too many spreads (" +
    spreads.length().to_string() +
    "), only " +
    n.to_string() +
    " required",
  )
  @base.ql_require(
    call_strikes.length() <= n,
    "too many call rates (" +
    call_strikes.length().to_string() +
    "), only " +
    n.to_string() +
    " required",
  )
  @base.ql_require(
    put_strikes.length() <= n,
    "too many put rates (" +
    put_strikes.length().to_string() +
    "), only " +
    n.to_string() +
    " required",
  )

  let calendar = schedule.calendar()
  let leg : Leg = []
  for i = 0; i < n; i = i + 1 {
    let start = schedule.date(i)
    let end = schedule.date(i + 1)
    let payment_date = calendar.adjust(end, convention=payment_adjustment)
    let mut ref_start = start
    let mut ref_end = end
    if i == 0 &&
      schedule.has_is_regular() &&
      schedule.has_tenor() &&
      !schedule.is_regular(i + 1) {
      ref_start = calendar.adjust(
        end.sub_period(schedule.tenor()),
        convention=schedule.business_day_convention(),
      )
    }
    if i == n - 1 &&
      schedule.has_is_regular() &&
      schedule.has_tenor() &&
      !schedule.is_regular(i + 1) {
      ref_end = calendar.adjust(
        start.add_period(schedule.tenor()),
        convention=schedule.business_day_convention(),
      )
    }
    let gearing = @base.get(gearings, i, 1.0)
    if gearing == 0.0 {
      let fixed_coupon = FixedRateCoupon::new(
        payment_date,
        @base.get(nominals, i, 1.0),
        @base.get(spreads, i, 1.0),
        payment_day_counter,
        start,
        end,
        reference_period_start=ref_start,
        reference_period_end=ref_end,
      )
      leg.push(fixed_coupon)
    } else {
      let default_fixing_days = fixing_days_factory()
      let underlying_spec = {
        payment_date,
        nominal: @base.get(nominals, i, 1.0),
        accrual_start_date: start,
        accrual_end_date: end,
        fixing_days: @base.get(fixing_days, i, default_fixing_days),
        gearing,
        spread: @base.get(spreads, i, 0.0),
        cap: @base.null(),
        floor: @base.null(),
        reference_period_start: ref_start,
        reference_period_end: ref_end,
        payment_day_counter,
        is_in_arrears,
        ex_coupon_date: @base.null(),
        fixing_convention: @time.Preceding,
      }
      let underlying = floating_coupon_factory(underlying_spec)
      let digital = digital_coupon_factory({
        underlying,
        call_strike: @base.get(call_strikes, i, @base.null()),
        call_position,
        is_call_atm_included,
        call_digital_payoff: @base.get(call_digital_payoffs, i, @base.null()),
        put_strike: @base.get(put_strikes, i, @base.null()),
        put_position,
        is_put_atm_included,
        put_digital_payoff: @base.get(put_digital_payoffs, i, @base.null()),
        replication,
        naked_option,
      })
      leg.push(digital)
    }
  }
  leg
}
