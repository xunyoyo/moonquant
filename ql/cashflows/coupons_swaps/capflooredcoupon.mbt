// Ported from QuantLib v1.44 ql/cashflows/capflooredcoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/capflooredcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006 StatPro Italia srl

///|
let capped_floored_coupon_slot : Ref[&CappedFlooredCoupon?] = Ref(None)

///|
pub fn publish_capped_floored_coupon(coupon : &CappedFlooredCoupon) -> Unit {
  capped_floored_coupon_slot.val = Some(coupon)
}

///|
pub fn as_capped_floored_coupon(
  cashflow : &@core.CashFlow,
) -> &CappedFlooredCoupon? {
  capped_floored_coupon_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let result = capped_floored_coupon_slot.val
  capped_floored_coupon_slot.val = None
  result
}

///|
pub struct CappedFlooredCouponBase {
  underlying_coupon : &FloatingRateCoupon
  floating : FloatingRateCouponBase
  cap_ : Double
  floor_ : Double
}

///|
pub(open) trait CappedFlooredCoupon: FloatingRateCoupon {
  fn capped_floored_base(Self) -> CappedFlooredCouponBase
  fn cap(Self) -> Double = _
  fn floor(Self) -> Double = _
  fn isCapped(Self) -> Bool = _
  fn isFloored(Self) -> Bool = _
  fn effectiveCap(Self) -> Double = _
  fn effectiveFloor(Self) -> Double = _
  fn underlying(Self) -> &FloatingRateCoupon = _
}

///|
pub fn CappedFlooredCouponBase::new(
  underlying : &FloatingRateCoupon,
  cap~ : Double = @base.null(),
  floor~ : Double = @base.null(),
) -> CappedFlooredCouponBase raise @base.QlError {
  let gearing = FloatingRateCoupon::gearing(underlying)
  let (effective_cap, effective_floor) = if gearing > 0.0 {
    (cap, floor)
  } else {
    (floor, cap)
  }
  if !@base.is_null(cap) && !@base.is_null(floor) {
    @base.ql_require(cap >= floor, "cap level less than floor level")
  }
  let floating = FloatingRateCouponBase::new(
    @observe.Event::date(underlying),
    @core.Coupon::nominal(underlying),
    @core.Coupon::accrual_start_date(underlying),
    @core.Coupon::accrual_end_date(underlying),
    FloatingRateCoupon::fixingDays(underlying),
    FloatingRateCoupon::index(underlying),
    gearing~,
    spread=FloatingRateCoupon::spread(underlying),
    reference_period_start=@core.Coupon::reference_period_start(underlying),
    reference_period_end=@core.Coupon::reference_period_end(underlying),
    day_counter=@core.Coupon::day_counter(underlying),
    is_in_arrears=FloatingRateCoupon::isInArrears(underlying),
    ex_coupon_date=@core.CashFlow::ex_coupon_date(underlying),
    fixing_convention=FloatingRateCoupon::fixingConvention(underlying),
  )
  ignore(
    floating.coupon.cashflow.lazy_base
    .node()
    .register_with(@observe.Observable::node(underlying)),
  )
  {
    underlying_coupon: underlying,
    floating,
    cap_: effective_cap,
    floor_: effective_floor,
  }
}

///|
pub impl CappedFlooredCoupon for CappedFlooredCouponBase with fn capped_floored_base(
  self,
) {
  self
}

///|
pub impl FloatingRateCoupon for CappedFlooredCouponBase with fn floating_rate_base(
  self,
) {
  self.floating
}

///|
pub impl FloatingRateCoupon for CappedFlooredCouponBase with fn capped_floored_underlying(
  self,
) {
  Some(self.underlying_coupon)
}

///|
impl CappedFlooredCoupon with fn cap(self) {
  let base = CappedFlooredCoupon::capped_floored_base(self)
  if FloatingRateCoupon::gearing(self) > 0.0 {
    base.cap_
  } else {
    base.floor_
  }
}

///|
impl CappedFlooredCoupon with fn floor(self) {
  let base = CappedFlooredCoupon::capped_floored_base(self)
  if FloatingRateCoupon::gearing(self) > 0.0 {
    base.floor_
  } else {
    base.cap_
  }
}

///|
impl CappedFlooredCoupon with fn isCapped(self) {
  !@base.is_null(self.capped_floored_base().cap_)
}

///|
impl CappedFlooredCoupon with fn isFloored(self) {
  !@base.is_null(self.capped_floored_base().floor_)
}

///|
impl CappedFlooredCoupon with fn underlying(self) {
  self.capped_floored_base().underlying_coupon
}

///|
impl CappedFlooredCoupon with fn effectiveCap(self) {
  let cap = self.capped_floored_base().cap_
  if @base.is_null(cap) {
    @base.null()
  } else {
    (cap - FloatingRateCoupon::spread(self)) / FloatingRateCoupon::gearing(self)
  }
}

///|
impl CappedFlooredCoupon with fn effectiveFloor(self) {
  let floor = self.capped_floored_base().floor_
  if @base.is_null(floor) {
    @base.null()
  } else {
    (floor - FloatingRateCoupon::spread(self)) /
    FloatingRateCoupon::gearing(self)
  }
}

///|
pub impl FloatingRateCoupon for CappedFlooredCouponBase with fn rate(self) raise @base.QlError {
  let base = FloatingRateCoupon::floating_rate_base(self)
  base.coupon.cashflow.lazy_base.calculate(() => {
    FloatingRateCoupon::performCalculations(self)
  }) catch {
    @base.QlError::_ as error => raise error
    error => @base.ql_fail(error.to_string())
  }
  base.rate
}

///|
pub impl FloatingRateCoupon for CappedFlooredCouponBase with fn performCalculations(
  self,
) raise @base.QlError {
  let capped = CappedFlooredCoupon::capped_floored_base(self)
  let pricer = match FloatingRateCoupon::pricer(capped.underlying_coupon) {
    Some(value) => value
    None => @base.ql_fail("pricer not set")
  }
  let swaplet_rate = FloatingRateCoupon::rate(capped.underlying_coupon)
  pricer.initialize(capped.underlying_coupon)
  let floorlet_rate = if CappedFlooredCoupon::isFloored(self) {
    pricer.floorletRate(CappedFlooredCoupon::effectiveFloor(self))
  } else {
    0.0
  }
  let caplet_rate = if CappedFlooredCoupon::isCapped(self) {
    pricer.capletRate(CappedFlooredCoupon::effectiveCap(self))
  } else {
    0.0
  }
  self.floating.rate = swaplet_rate + floorlet_rate - caplet_rate
}

///|
pub impl FloatingRateCoupon for CappedFlooredCouponBase with fn setPricer(
  self,
  pricer,
) raise @base.QlError {
  self.floating.set_pricer_base(pricer)
  FloatingRateCoupon::setPricer(CappedFlooredCoupon::underlying(self), pricer)
}

///|
pub impl FloatingRateCoupon for CappedFlooredCouponBase with fn pricer(self) {
  self.floating.pricer
}

///|
pub impl FloatingRateCoupon for CappedFlooredCouponBase with fn convexityAdjustment(
  self,
) raise @base.QlError {
  FloatingRateCoupon::convexityAdjustment(self.underlying_coupon)
}

///|
pub impl FloatingRateCoupon for CappedFlooredCouponBase with fn accept(
  self,
  visitor,
) raise {
  (visitor.visit)(self)
}

///|
pub impl @core.Coupon for CappedFlooredCouponBase with fn coupon_base(self) {
  self.floating.coupon
}

///|
pub impl @core.Coupon for CappedFlooredCouponBase with fn day_counter(self) {
  @core.Coupon::day_counter(self.underlying_coupon)
}

///|
pub impl @core.Coupon for CappedFlooredCouponBase with fn rate(self) raise @base.QlError {
  FloatingRateCoupon::rate(self)
}

///|
pub impl @core.Coupon for CappedFlooredCouponBase with fn accrued_amount(
  self,
  date,
) raise @base.QlError {
  FloatingRateCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for CappedFlooredCouponBase with fn cashflow_base(self) {
  FloatingRateCoupon::floating_rate_base(self).coupon.cashflow
}

///|
pub impl @core.CashFlow for CappedFlooredCouponBase with fn amount(self) raise @base.QlError {
  FloatingRateCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for CappedFlooredCouponBase with fn as_coupon(self) {
  Some(self)
}

///|
pub impl @core.CashFlow for CappedFlooredCouponBase with fn publish_self(self) {
  publish_floating_rate_coupon(self)
  publish_capped_floored_coupon(self)
}

///|
pub impl @observe.Observable for CappedFlooredCouponBase with fn node(self) {
  self.floating.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for CappedFlooredCouponBase with fn date(self) {
  self.floating.coupon.payment_date
}

///|
pub impl @observe.LazyObjectBehavior for CappedFlooredCouponBase with fn base(
  self,
) {
  FloatingRateCoupon::floating_rate_base(self).coupon.cashflow.lazy_base
}

///|
pub type CappedFlooredIborCoupon = CappedFlooredCouponBase

///|
pub impl @observe.LazyObjectBehavior for CappedFlooredCouponBase with fn perform_calculations(
  self,
) raise {
  FloatingRateCoupon::performCalculations(self)
}

///|
pub impl @observe.LazyObjectBehavior for CappedFlooredCouponBase with fn deep_update(
  self,
) {
  @observe.LazyObjectBehavior::deep_update(
    CappedFlooredCoupon::capped_floored_base(self).underlying_coupon,
  )
  @observe.LazyObjectBehavior::update(self)
}
