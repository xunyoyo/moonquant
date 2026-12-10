// Ported from QuantLib v1.44 ql/instruments/vanillaswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/vanillaswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2006, 2008 Ferdinando Ametrano
// Copyright (C) 2007 Ferdinando Ametrano

///|
pub struct VanillaSwap {
  priv fixed_floating : @swapbase.FixedVsFloatingSwapBase
}

///|
pub fn VanillaSwap::new(
  swap_type : @swapbase.SwapType,
  nominal : Double,
  fixed_schedule : @schedules.Schedule,
  fixed_rate : Double,
  fixed_day_count : @time.DayCounter,
  floating_schedule : @schedules.Schedule,
  index : @indexes.IborIndex,
  spread : Double,
  floating_day_count : @time.DayCounter,
  payment_convention? : @time.BusinessDayConvention,
  use_indexed_coupons? : Bool,
) -> Self raise @base.QlError {
  let fixed_floating = @swapbase.FixedVsFloatingSwapBase::new(
    swap_type,
    [nominal],
    fixed_schedule,
    fixed_rate,
    fixed_day_count,
    [nominal],
    floating_schedule,
    index,
    spread,
    floating_day_count,
    payment_convention?,
  )
  let ibor_leg = IborLeg::new(floating_schedule, index)
    .with_notionals(fixed_floating.floating_nominals)
    .with_payment_day_counter(fixed_floating.floating_day_count)
    .with_payment_adjustment(fixed_floating.payment_convention)
    .with_spread(spread)
  if use_indexed_coupons is Some(indexed) {
    ignore(ibor_leg.with_indexed_coupons(indexed~))
  }
  let floating_leg = ibor_leg.build()
  fixed_floating.swap_base.legs[1] = floating_leg
  let node = fixed_floating.swap_base.instrument().node()
  for cashflow in floating_leg {
    node.register_with(@observe.Observable::node(cashflow))
  }
  { fixed_floating, }
}

///|
pub impl @observe.Observable for VanillaSwap with fn node(self) {
  self.fixed_floating.swap_base.instrument().node()
}

///|
pub impl @valuation.Instrument for VanillaSwap with fn base(self) {
  self.fixed_floating.swap_base.instrument()
}

///|
pub impl @valuation.Instrument for VanillaSwap with fn is_expired(self) {
  self.fixed_floating.swap_base.is_expired()
}

///|
pub impl @valuation.Instrument for VanillaSwap with fn setup_expired(self) {
  self.fixed_floating.setup_expired()
}

///|
pub impl @valuation.Instrument for VanillaSwap with fn deep_update(self) {
  self.fixed_floating.swap_base.deep_update(self)
}

///|
pub impl @swapbase.Swap for VanillaSwap with fn swap_base(self) {
  self.fixed_floating.swap_base
}

///|
pub impl @swapbase.Swap for VanillaSwap with fn fetch_results(self, results) {
  self.fixed_floating.fetch_results(results)
}

///|
pub impl @swapbase.FixedVsFloatingSwap for VanillaSwap with fn fixed_vs_floating_base(
  self,
) {
  self.fixed_floating
}

///|
pub impl @swapbase.FixedVsFloatingSwap for VanillaSwap with fn setup_floating_arguments(
  self,
  args,
) {
  let floating_leg = self.fixed_floating.swap_base.legs[1]
  let size = floating_leg.length()
  args.floating_reset_dates = Array::new(capacity=size)
  args.floating_pay_dates = Array::new(capacity=size)
  args.floating_fixing_dates = Array::new(capacity=size)
  args.floating_accrual_times = Array::new(capacity=size)
  args.floating_spreads = Array::new(capacity=size)
  args.floating_coupons = Array::new(capacity=size)
  args.floating_nominals = Array::new(capacity=size)
  for cashflow in floating_leg {
    let coupon = match as_ibor_coupon(cashflow) {
      Some(coupon) => coupon
      None => @base.ql_fail("expected Ibor coupon on floating leg")
    }
    args.floating_reset_dates.push(@core.Coupon::accrual_start_date(coupon))
    args.floating_pay_dates.push(@observe.Event::date(coupon))
    args.floating_nominals.push(@core.Coupon::nominal(coupon))
    args.floating_fixing_dates.push(IborCoupon::fixingDate(coupon))
    args.floating_accrual_times.push(@core.Coupon::accrual_period(coupon))
    args.floating_spreads.push(FloatingRateCoupon::spread(coupon))
    let amount = @core.CashFlow::amount(coupon) catch { _ => @base.null() }
    args.floating_coupons.push(amount)
  }
}
