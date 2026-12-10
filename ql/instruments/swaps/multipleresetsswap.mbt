// Ported from QuantLib v1.44 ql/instruments/multipleresetsswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/multipleresetsswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Zain Mughal

///|
/// Fixed versus floating swap whose floating coupons average several resets.
pub struct MultipleResetsSwap {
  priv fixed_floating : @swap.FixedVsFloatingSwapBase
  priv full_reset_schedule : @schedules.Schedule
  priv resets_per_coupon : Int32
  priv averaging_method : @core.RateAveraging
}

///|
pub fn MultipleResetsSwap::new(
  type_ : @swap.SwapType,
  nominal : Double,
  fixed_schedule : @schedules.Schedule,
  fixed_rate : Double,
  fixed_day_count : @time.DayCounter,
  full_reset_schedule : @schedules.Schedule,
  ibor_index : @indexes.IborIndex,
  resets_per_coupon : Int32,
  spread~ : Double = 0.0,
  averaging_method~ : @core.RateAveraging = @core.Compound,
  payment_convention? : @time.BusinessDayConvention,
  payment_lag~ : Int32 = 0,
  payment_calendar? : @time.Calendar,
) -> Self raise @base.QlError {
  @base.ql_require(resets_per_coupon > 0, "resets per coupon must be positive")
  @base.ql_require(
    full_reset_schedule.size() >= 2 &&
    (full_reset_schedule.size() - 1) % resets_per_coupon == 0,
    "number of reset periods is not a multiple of resetsPerCoupon",
  )
  @base.ql_require(fixed_schedule.size() >= 2, "empty fixed schedule")
  let floating_schedule = multiple_resets_coupon_schedule(
    full_reset_schedule, resets_per_coupon,
  )
  let number_of_coupons = (full_reset_schedule.size() - 1) / resets_per_coupon
  let nominal_array = Array::make(number_of_coupons, nominal)
  let fixed_floating = @swap.FixedVsFloatingSwapBase::new(
    type_,
    Array::make(fixed_schedule.size() - 1, nominal),
    fixed_schedule,
    fixed_rate,
    fixed_day_count,
    nominal_array,
    floating_schedule,
    ibor_index,
    spread,
    @indexes.InterestRateIndex::day_counter(ibor_index),
    payment_convention?,
    payment_lag~,
    payment_calendar?,
  )
  let effective_payment_calendar = match payment_calendar {
    Some(calendar) if !calendar.empty() => calendar
    _ => full_reset_schedule.calendar()
  }
  let floating_leg = @coupons_swaps.MultipleResetsLeg::new(
      full_reset_schedule, ibor_index, resets_per_coupon,
    )
    .with_notionals(nominal_array)
    .with_rate_spread(spread)
    .with_averaging_method(averaging_method)
    .with_payment_adjustment(fixed_floating.payment_convention)
    .with_payment_lag(payment_lag)
    .with_payment_calendar(effective_payment_calendar)
    .build()
  fixed_floating.swap_base.legs[1] = floating_leg
  for cashflow in floating_leg {
    fixed_floating.swap_base
    .instrument()
    .node()
    .register_with(@observe.Observable::node(cashflow))
  }
  { fixed_floating, full_reset_schedule, resets_per_coupon, averaging_method, }
}

///|
fn multiple_resets_coupon_schedule(
  reset_schedule : @schedules.Schedule,
  resets_per_coupon : Int32,
) -> @schedules.Schedule raise @base.QlError {
  let dates = Array::new(
    capacity=(reset_schedule.size() - 1) / resets_per_coupon + 1,
  )
  for index = 0
      index <= (reset_schedule.size() - 1) / resets_per_coupon
      index = index + 1 {
    dates.push(reset_schedule.date(index * resets_per_coupon))
  }
  @schedules.Schedule::from_dates(dates)
}

///|
pub fn MultipleResetsSwap::fullResetSchedule(
  self : Self,
) -> @schedules.Schedule {
  self.full_reset_schedule
}

///|
pub fn MultipleResetsSwap::resetsPerCoupon(self : Self) -> Int32 {
  self.resets_per_coupon
}

///|
pub fn MultipleResetsSwap::averagingMethod(self : Self) -> @core.RateAveraging {
  self.averaging_method
}

///|
pub impl @observe.Observable for MultipleResetsSwap with fn node(self) {
  self.fixed_floating.swap_base.instrument().node()
}

///|
pub impl @valuation.Instrument for MultipleResetsSwap with fn base(self) {
  self.fixed_floating.swap_base.instrument()
}

///|
pub impl @valuation.Instrument for MultipleResetsSwap with fn is_expired(self) raise {
  self.fixed_floating.swap_base.is_expired()
}

///|
pub impl @valuation.Instrument for MultipleResetsSwap with fn setup_expired(
  self,
) {
  self.fixed_floating.setup_expired()
}

///|
pub impl @valuation.Instrument for MultipleResetsSwap with fn deep_update(self) {
  self.fixed_floating.swap_base.deep_update(self)
}

///|
pub impl @swap.Swap for MultipleResetsSwap with fn swap_base(self) {
  self.fixed_floating.swap_base
}

///|
pub impl @swap.Swap for MultipleResetsSwap with fn fetch_results(self, results) raise {
  self.fixed_floating.fetch_results(results)
}

///|
pub impl @swap.FixedVsFloatingSwap for MultipleResetsSwap with fn fixed_vs_floating_base(
  self,
) {
  self.fixed_floating
}

///|
pub impl @swap.FixedVsFloatingSwap for MultipleResetsSwap with fn setup_floating_arguments(
  self,
  args,
) raise {
  let leg = self.fixed_floating.swap_base.legs[1]
  args.floating_reset_dates = Array::new(capacity=leg.length())
  args.floating_pay_dates = Array::new(capacity=leg.length())
  args.floating_fixing_dates = Array::new(capacity=leg.length())
  args.floating_accrual_times = Array::new(capacity=leg.length())
  args.floating_spreads = Array::new(capacity=leg.length())
  args.floating_coupons = Array::new(capacity=leg.length())
  args.floating_nominals = Array::new(capacity=leg.length())
  for cashflow in leg {
    let coupon = match @coupons_swaps.as_multiple_resets_coupon(cashflow) {
      Some(coupon) => coupon
      None => @base.ql_fail("expected multiple-resets coupon on floating leg")
    }
    args.floating_reset_dates.push(@core.Coupon::accrual_start_date(coupon))
    args.floating_pay_dates.push(@observe.Event::date(coupon))
    args.floating_fixing_dates.push(
      @coupons_swaps.MultipleResetsCoupon::fixingDate(coupon),
    )
    args.floating_nominals.push(@core.Coupon::nominal(coupon))
    args.floating_accrual_times.push(@core.Coupon::accrual_period(coupon))
    args.floating_spreads.push(
      @coupons_swaps.FloatingRateCoupon::spread(coupon),
    )
    let amount = @core.CashFlow::amount(coupon) catch { _ => @base.null() }
    args.floating_coupons.push(amount)
  }
}
