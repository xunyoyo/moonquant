// Ported from QuantLib v1.44 ql/instruments/overnightindexedswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/overnightindexedswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Roland Lichters
// Copyright (C) 2009 Ferdinando Ametrano
// Copyright (C) 2017 Joseph Jeisman
// Copyright (C) 2017 Fabrice Lecuyer
// Copyright (C) 2026 Sergio Araujo

///|
pub struct OvernightIndexedSwap {
  priv fixed_floating : @swapbase.FixedVsFloatingSwapBase
  priv overnight_index : @indexes.OvernightIndex
  priv payment_calendar : @time.Calendar
  priv telescopic_value_dates : Bool
  priv averaging_method : @core.RateAveraging
  priv lookback_days : Int32
  priv lockout_days : Int32
  priv observation_shift : Bool
  priv rounding_precision : Int32?
}

///|
/// Identifies an OvernightIndexedSwap through the common instrument trait.
let overnight_swap_slot : Ref[OvernightIndexedSwap?] = Ref(None)

///|
/// Dynamic cast helper used by finite-difference swap calculators (D0322).
pub fn as_overnight_indexed_swap(
  swap : &@swapbase.FixedVsFloatingSwap,
) -> OvernightIndexedSwap? {
  overnight_swap_slot.val = None
  @valuation.Instrument::publish_self(swap)
  let result = overnight_swap_slot.val
  overnight_swap_slot.val = None
  result
}

///|
pub fn OvernightIndexedSwap::new(
  swap_type : @swapbase.SwapType,
  nominal : Double,
  fixed_schedule : @schedules.Schedule,
  fixed_rate : Double,
  fixed_day_count : @time.DayCounter,
  overnight_index : @indexes.OvernightIndex,
  overnight_schedule~ : @schedules.Schedule = fixed_schedule,
  spread~ : Double = 0.0,
  payment_lag~ : Int32 = 0,
  payment_adjustment~ : @time.BusinessDayConvention = @time.Following,
  payment_calendar~ : @time.Calendar = @time.Calendar::new(),
  telescopic_value_dates~ : Bool = false,
  averaging_method~ : @core.RateAveraging = @core.Compound,
  lookback_days~ : Int32 = @base.null(),
  lockout_days~ : Int32 = 0,
  observation_shift~ : Bool = false,
  rounding_precision? : Int32,
) -> Self raise @base.QlError {
  OvernightIndexedSwap::with_notionals(
    swap_type,
    [nominal],
    fixed_schedule,
    fixed_rate,
    fixed_day_count,
    overnight_index,
    overnight_notionals=[nominal],
    overnight_schedule~,
    spread~,
    payment_lag~,
    payment_adjustment~,
    payment_calendar~,
    telescopic_value_dates~,
    averaging_method~,
    lookback_days~,
    lockout_days~,
    observation_shift~,
    rounding_precision?,
  )
}

///|
pub fn OvernightIndexedSwap::with_notionals(
  swap_type : @swapbase.SwapType,
  fixed_notionals : Array[Double],
  fixed_schedule : @schedules.Schedule,
  fixed_rate : Double,
  fixed_day_count : @time.DayCounter,
  overnight_index : @indexes.OvernightIndex,
  overnight_notionals~ : Array[Double] = fixed_notionals,
  overnight_schedule~ : @schedules.Schedule = fixed_schedule,
  spread~ : Double = 0.0,
  payment_lag~ : Int32 = 0,
  payment_adjustment~ : @time.BusinessDayConvention = @time.Following,
  payment_calendar~ : @time.Calendar = @time.Calendar::new(),
  telescopic_value_dates~ : Bool = false,
  averaging_method~ : @core.RateAveraging = @core.Compound,
  lookback_days~ : Int32 = @base.null(),
  lockout_days~ : Int32 = 0,
  observation_shift~ : Bool = false,
  rounding_precision? : Int32,
) -> Self raise @base.QlError {
  let fixed_floating = @swapbase.FixedVsFloatingSwapBase::new(
    swap_type,
    fixed_notionals,
    fixed_schedule,
    fixed_rate,
    fixed_day_count,
    overnight_notionals,
    overnight_schedule,
    overnight_index.as_ibor_index(),
    spread,
    @time.DayCounter::new(),
    payment_convention=payment_adjustment,
    payment_lag~,
    payment_calendar~,
  )
  let calendar = if payment_calendar.empty() {
    overnight_schedule.calendar()
  } else {
    payment_calendar
  }
  let builder = OvernightLeg::new(overnight_schedule, overnight_index)
    .withNotionals(overnight_notionals)
    .withSpread(spread)
    .withPaymentCalendar(calendar)
    .withPaymentLag(payment_lag)
    .withPaymentAdjustment(payment_adjustment)
    .withTelescopicValueDates(value=telescopic_value_dates)
    .withAveragingMethod(averaging_method)
    .withLookbackDays(lookback_days)
    .withLockoutDays(lockout_days)
    .withObservationShift(value=observation_shift)
  if rounding_precision is Some(precision) {
    @base.ql_require(
      precision >= 0 && precision <= 16,
      "rounding precision must be between 0 and 16",
    )
    ignore(builder.withRoundingPrecision(precision))
  }
  let overnight_leg = builder.build()
  fixed_floating.swap_base.legs[1] = overnight_leg
  let node = fixed_floating.swap_base.instrument().node()
  for cashflow in overnight_leg {
    node.register_with(@observe.Observable::node(cashflow))
  }
  {
    fixed_floating,
    overnight_index,
    payment_calendar,
    telescopic_value_dates,
    averaging_method,
    lookback_days,
    lockout_days,
    observation_shift,
    rounding_precision,
  }
}

///|
pub fn OvernightIndexedSwap::payment_frequency(
  self : Self,
) -> @time.Frequency raise @base.QlError {
  let fixed = self.fixed_floating.fixed_schedule.tenor().frequency()
  let overnight = self.fixed_floating.floating_schedule.tenor().frequency()
  if fixed.to_int() > overnight.to_int() {
    fixed
  } else {
    overnight
  }
}

///|
pub fn OvernightIndexedSwap::overnight_nominals(self : Self) -> Array[Double] {
  self.fixed_floating.floating_nominals.copy()
}

///|
pub fn OvernightIndexedSwap::overnight_schedule(
  self : Self,
) -> @schedules.Schedule {
  self.fixed_floating.floating_schedule
}

///|
pub fn OvernightIndexedSwap::overnight_index(
  self : Self,
) -> @indexes.OvernightIndex {
  self.overnight_index
}

///|
pub fn OvernightIndexedSwap::overnight_leg(self : Self) -> @core.Leg {
  self.fixed_floating.swap_base.legs[1].copy()
}

///|
pub fn OvernightIndexedSwap::payment_lag(self : Self) -> Int32 {
  self.fixed_floating.payment_lag
}

///|
pub fn OvernightIndexedSwap::payment_calendar(self : Self) -> @time.Calendar {
  self.payment_calendar
}

///|
pub fn OvernightIndexedSwap::telescopic_value_dates(self : Self) -> Bool {
  self.telescopic_value_dates
}

///|
pub fn OvernightIndexedSwap::averaging_method(
  self : Self,
) -> @core.RateAveraging {
  self.averaging_method
}

///|
pub fn OvernightIndexedSwap::lookback_days(self : Self) -> Int32 {
  self.lookback_days
}

///|
pub fn OvernightIndexedSwap::lockout_days(self : Self) -> Int32 {
  self.lockout_days
}

///|
pub fn OvernightIndexedSwap::apply_observation_shift(self : Self) -> Bool {
  self.observation_shift
}

///|
pub fn OvernightIndexedSwap::rounding_precision(self : Self) -> Int32? {
  self.rounding_precision
}

///|
pub fn OvernightIndexedSwap::overnight_leg_bps(self : Self) -> Double raise {
  @swapbase.FixedVsFloatingSwap::floating_leg_bps(self)
}

///|
pub fn OvernightIndexedSwap::overnight_leg_npv(self : Self) -> Double raise {
  @swapbase.FixedVsFloatingSwap::floating_leg_npv(self)
}

///|
pub impl @observe.Observable for OvernightIndexedSwap with fn node(self) {
  self.fixed_floating.swap_base.instrument().node()
}

///|
pub impl @valuation.Instrument for OvernightIndexedSwap with fn base(self) {
  self.fixed_floating.swap_base.instrument()
}

///|
pub impl @valuation.Instrument for OvernightIndexedSwap with fn publish_self(
  self,
) {
  overnight_swap_slot.val = Some(self)
}

///|
pub impl @valuation.Instrument for OvernightIndexedSwap with fn is_expired(self) {
  self.fixed_floating.swap_base.is_expired()
}

///|
pub impl @valuation.Instrument for OvernightIndexedSwap with fn setup_expired(
  self,
) {
  self.fixed_floating.setup_expired()
}

///|
pub impl @valuation.Instrument for OvernightIndexedSwap with fn deep_update(
  self,
) {
  self.fixed_floating.swap_base.deep_update(self)
}

///|
pub impl @swapbase.Swap for OvernightIndexedSwap with fn swap_base(self) {
  self.fixed_floating.swap_base
}

///|
pub impl @swapbase.Swap for OvernightIndexedSwap with fn fetch_results(
  self,
  results,
) {
  self.fixed_floating.fetch_results(results)
}

///|
pub impl @swapbase.FixedVsFloatingSwap for OvernightIndexedSwap with fn fixed_vs_floating_base(
  self,
) {
  self.fixed_floating
}

///|
pub impl @swapbase.FixedVsFloatingSwap for OvernightIndexedSwap with fn setup_floating_arguments(
  self,
  args,
) {
  let leg = self.fixed_floating.swap_base.legs[1]
  args.floating_reset_dates = Array::new(capacity=leg.length())
  args.floating_pay_dates = Array::new(capacity=leg.length())
  args.floating_fixing_dates = Array::new(capacity=leg.length())
  args.floating_accrual_times = Array::new(capacity=leg.length())
  args.floating_spreads = Array::new(capacity=leg.length())
  args.floating_coupons = Array::new(capacity=leg.length())
  args.floating_nominals = Array::new(capacity=leg.length())
  for cashflow in leg {
    let coupon = match as_overnight_indexed_coupon(cashflow) {
      Some(coupon) => coupon
      None => @base.ql_fail("expected overnight coupon on floating leg")
    }
    args.floating_reset_dates.push(@core.Coupon::accrual_start_date(coupon))
    args.floating_pay_dates.push(@observe.Event::date(coupon))
    args.floating_nominals.push(@core.Coupon::nominal(coupon))
    args.floating_fixing_dates.push(FloatingRateCoupon::fixingDate(coupon))
    args.floating_accrual_times.push(@core.Coupon::accrual_period(coupon))
    args.floating_spreads.push(FloatingRateCoupon::spread(coupon))
    let amount = @core.CashFlow::amount(coupon) catch { _ => @base.null() }
    args.floating_coupons.push(amount)
  }
}
