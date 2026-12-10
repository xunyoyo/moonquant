// Ported from QuantLib v1.44 ql/experimental/coupons/strippedcapflooredcoupon.hpp.
// Ported from QuantLib v1.44 ql/experimental/coupons/strippedcapflooredcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
pub using @core {type Leg}

///|
/// Coupon carrying the value of the options embedded in a capped/floored coupon.
pub struct StrippedCappedFlooredCoupon {
  priv floating : @coupons_swaps.FloatingRateCouponBase
  priv underlying_coupon : &@coupons_swaps.CappedFlooredCoupon
  priv mut rate_ : Double
}

///|
pub fn StrippedCappedFlooredCoupon::new(
  underlying : &@coupons_swaps.CappedFlooredCoupon,
) -> StrippedCappedFlooredCoupon raise @base.QlError {
  let floating = @coupons_swaps.FloatingRateCouponBase::new(
    @observe.Event::date(underlying),
    @core.Coupon::nominal(underlying),
    @core.Coupon::accrual_start_date(underlying),
    @core.Coupon::accrual_end_date(underlying),
    @coupons_swaps.FloatingRateCoupon::fixingDays(underlying),
    @coupons_swaps.FloatingRateCoupon::index(underlying),
    gearing=@coupons_swaps.FloatingRateCoupon::gearing(underlying),
    spread=@coupons_swaps.FloatingRateCoupon::spread(underlying),
    reference_period_start=@core.Coupon::reference_period_start(underlying),
    reference_period_end=@core.Coupon::reference_period_end(underlying),
    day_counter=@core.Coupon::day_counter(underlying),
    is_in_arrears=@coupons_swaps.FloatingRateCoupon::isInArrears(underlying),
  )
  ignore(
    floating.coupon.cashflow.lazy_base
    .node()
    .register_with(@observe.Observable::node(underlying)),
  )
  { floating, underlying_coupon: underlying, rate_: @base.null(), }
}

///|
pub fn StrippedCappedFlooredCoupon::underlying(
  self : StrippedCappedFlooredCoupon,
) -> &@coupons_swaps.CappedFlooredCoupon {
  self.underlying_coupon
}

///|
pub fn StrippedCappedFlooredCoupon::cap(
  self : StrippedCappedFlooredCoupon,
) -> Double {
  @coupons_swaps.CappedFlooredCoupon::cap(self.underlying_coupon)
}

///|
pub fn StrippedCappedFlooredCoupon::floor(
  self : StrippedCappedFlooredCoupon,
) -> Double {
  @coupons_swaps.CappedFlooredCoupon::floor(self.underlying_coupon)
}

///|
pub fn StrippedCappedFlooredCoupon::effectiveCap(
  self : StrippedCappedFlooredCoupon,
) -> Double {
  @coupons_swaps.CappedFlooredCoupon::effectiveCap(self.underlying_coupon)
}

///|
pub fn StrippedCappedFlooredCoupon::effectiveFloor(
  self : StrippedCappedFlooredCoupon,
) -> Double {
  @coupons_swaps.CappedFlooredCoupon::effectiveFloor(self.underlying_coupon)
}

///|
pub fn StrippedCappedFlooredCoupon::isCap(
  self : StrippedCappedFlooredCoupon,
) -> Bool {
  @coupons_swaps.CappedFlooredCoupon::isCapped(self.underlying_coupon)
}

///|
pub fn StrippedCappedFlooredCoupon::isFloor(
  self : StrippedCappedFlooredCoupon,
) -> Bool {
  @coupons_swaps.CappedFlooredCoupon::isFloored(self.underlying_coupon)
}

///|
pub fn StrippedCappedFlooredCoupon::isCollar(
  self : StrippedCappedFlooredCoupon,
) -> Bool {
  self.isCap() && self.isFloor()
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for StrippedCappedFlooredCoupon with fn floating_rate_base(
  self,
) {
  self.floating
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for StrippedCappedFlooredCoupon with fn rate(
  self,
) raise @base.QlError {
  let base = self.floating
  base.coupon.cashflow.lazy_base.calculate(() => {
    @coupons_swaps.FloatingRateCoupon::performCalculations(self)
  }) catch {
    @base.QlError::_ as error => raise error
    error => @base.ql_fail(error.to_string())
  }
  self.rate_
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for StrippedCappedFlooredCoupon with fn performCalculations(
  self,
) raise @base.QlError {
  let underlying = @coupons_swaps.CappedFlooredCoupon::underlying(
    self.underlying_coupon,
  )
  let pricer = match @coupons_swaps.FloatingRateCoupon::pricer(underlying) {
    Some(value) => value
    None => @base.ql_fail("pricer not set")
  }
  pricer.initialize(underlying)
  let floorlet_rate = if self.isFloor() {
    pricer.floorletRate(self.effectiveFloor())
  } else {
    0.0
  }
  let caplet_rate = if self.isCap() {
    pricer.capletRate(self.effectiveCap())
  } else {
    0.0
  }
  self.rate_ = if self.isCap() && self.isFloor() {
    floorlet_rate - caplet_rate
  } else {
    floorlet_rate + caplet_rate
  }
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for StrippedCappedFlooredCoupon with fn convexityAdjustment(
  self,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCoupon::convexityAdjustment(self.underlying_coupon)
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for StrippedCappedFlooredCoupon with fn setPricer(
  self,
  pricer,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCoupon::setPricer(self.floating, pricer)
  @coupons_swaps.FloatingRateCoupon::setPricer(
    @coupons_swaps.CappedFlooredCoupon::underlying(self.underlying_coupon),
    pricer,
  )
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for StrippedCappedFlooredCoupon with fn pricer(
  self,
) {
  self.floating.pricer
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for StrippedCappedFlooredCoupon with fn accept(
  self,
  visitor,
) raise {
  @coupons_swaps.FloatingRateCoupon::accept(self.underlying_coupon, visitor)
  @coupons_swaps.FloatingRateCoupon::accept(self, visitor)
}

///|
pub impl @core.Coupon for StrippedCappedFlooredCoupon with fn coupon_base(self) {
  self.floating.coupon
}

///|
pub impl @core.Coupon for StrippedCappedFlooredCoupon with fn day_counter(self) {
  self.floating.day_counter
}

///|
pub impl @core.Coupon for StrippedCappedFlooredCoupon with fn rate(self) raise @base.QlError {
  @coupons_swaps.FloatingRateCoupon::rate(self)
}

///|
pub impl @core.Coupon for StrippedCappedFlooredCoupon with fn accrued_amount(
  self,
  date,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for StrippedCappedFlooredCoupon with fn cashflow_base(
  self,
) {
  self.floating.coupon.cashflow
}

///|
pub impl @core.CashFlow for StrippedCappedFlooredCoupon with fn amount(self) raise @base.QlError {
  @coupons_swaps.FloatingRateCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for StrippedCappedFlooredCoupon with fn as_coupon(self) {
  Some(self)
}

///|
pub impl @core.CashFlow for StrippedCappedFlooredCoupon with fn publish_self(
  self,
) {
  @coupons_swaps.publish_floating_rate_coupon(self)
}

///|
pub impl @observe.Observable for StrippedCappedFlooredCoupon with fn node(self) {
  @observe.Observable::node(self.floating)
}

///|
pub impl @observe.Event for StrippedCappedFlooredCoupon with fn date(self) {
  self.floating.coupon.payment_date
}

///|
pub impl @observe.LazyObjectBehavior for StrippedCappedFlooredCoupon with fn base(
  self,
) {
  self.floating.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for StrippedCappedFlooredCoupon with fn perform_calculations(
  self,
) raise {
  @coupons_swaps.FloatingRateCoupon::performCalculations(self)
}

///|
pub impl @observe.LazyObjectBehavior for StrippedCappedFlooredCoupon with fn deep_update(
  self,
) {
  @observe.LazyObjectBehavior::update(self)
  @observe.LazyObjectBehavior::deep_update(self.underlying_coupon)
}

///|
pub struct StrippedCappedFlooredCouponLeg {
  priv underlying_leg : @core.Leg
}

///|
pub fn StrippedCappedFlooredCouponLeg::new(
  underlying_leg : @core.Leg,
) -> StrippedCappedFlooredCouponLeg {
  { underlying_leg, }
}

///|
pub fn StrippedCappedFlooredCouponLeg::build(
  self : StrippedCappedFlooredCouponLeg,
) -> @core.Leg raise @base.QlError {
  let result_leg : @core.Leg = []
  for cashflow in self.underlying_leg {
    match @coupons_swaps.as_capped_floored_coupon(cashflow) {
      Some(coupon) => result_leg.push(StrippedCappedFlooredCoupon::new(coupon))
      None => result_leg.push(cashflow)
    }
  }
  result_leg
}
