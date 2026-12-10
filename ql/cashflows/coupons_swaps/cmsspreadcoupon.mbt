// Ported from QuantLib v1.44 ql/experimental/coupons/cmsspreadcoupon.hpp.
// Ported from QuantLib v1.44 ql/experimental/coupons/cmsspreadcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
pub struct CmsSpreadCoupon {
  priv floating : FloatingRateCouponBase
  priv spread_index : SwapSpreadIndex
}

///|
pub fn CmsSpreadCoupon::new(
  payment_date : @time.Date,
  nominal : Double,
  start_date : @time.Date,
  end_date : @time.Date,
  fixing_days : Int32,
  index : SwapSpreadIndex,
  gearing~ : Double = 1.0,
  spread~ : Double = 0.0,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  day_counter~ : @time.DayCounter = @time.DayCounter::new(),
  is_in_arrears~ : Bool = false,
  ex_coupon_date~ : @time.Date = @base.null(),
  fixing_convention~ : @time.BusinessDayConvention = @time.Preceding,
) -> Self raise @base.QlError {
  let floating = FloatingRateCouponBase::new(
    payment_date,
    nominal,
    start_date,
    end_date,
    fixing_days,
    index,
    gearing~,
    spread~,
    reference_period_start~,
    reference_period_end~,
    day_counter~,
    is_in_arrears~,
    ex_coupon_date~,
    fixing_convention~,
  )
  { floating, spread_index: index, }
}

///|
pub fn CmsSpreadCoupon::swap_spread_index(self : Self) -> SwapSpreadIndex {
  self.spread_index
}

///|
pub fn CmsSpreadCoupon::accept(
  self : Self,
  visitor : @observe.Visitor[Self],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
let cms_spread_coupon_slot : Ref[CmsSpreadCoupon?] = Ref(None)

///|
pub fn as_cms_spread_coupon(cashflow : &@core.CashFlow) -> CmsSpreadCoupon? {
  cms_spread_coupon_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let coupon = cms_spread_coupon_slot.val
  cms_spread_coupon_slot.val = None
  coupon
}

///|
pub impl FloatingRateCoupon for CmsSpreadCoupon with fn floating_rate_base(self) {
  self.floating
}

///|
pub impl @core.Coupon for CmsSpreadCoupon with fn coupon_base(self) {
  self.floating.coupon
}

///|
pub impl @core.Coupon for CmsSpreadCoupon with fn day_counter(self) {
  self.floating.day_counter
}

///|
pub impl @core.Coupon for CmsSpreadCoupon with fn rate(self) raise @base.QlError {
  FloatingRateCoupon::rate(self)
}

///|
pub impl @core.Coupon for CmsSpreadCoupon with fn accrued_amount(self, date) raise @base.QlError {
  FloatingRateCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for CmsSpreadCoupon with fn cashflow_base(self) {
  self.floating.coupon.cashflow
}

///|
pub impl @core.CashFlow for CmsSpreadCoupon with fn amount(self) raise @base.QlError {
  FloatingRateCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for CmsSpreadCoupon with fn publish_self(self) {
  publish_floating_rate_coupon(self)
  cms_spread_coupon_slot.val = Some(self)
}

///|
pub impl @observe.Observable for CmsSpreadCoupon with fn node(self) {
  self.floating.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for CmsSpreadCoupon with fn date(self) {
  self.floating.coupon.payment_date
}

///|
pub impl @observe.LazyObjectBehavior for CmsSpreadCoupon with fn base(self) {
  self.floating.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for CmsSpreadCoupon with fn perform_calculations(
  self,
) raise {
  FloatingRateCoupon::performCalculations(self)
}

///|
pub type CappedFlooredCmsSpreadCoupon = CappedFlooredCouponBase

///|
pub struct CmsSpreadCouponPricerBase {
  node : @observe.Node
  mut correlation : @observe.Handle[&@quotes.Quote]
}

///|
pub(open) trait CmsSpreadCouponPricer: FloatingRateCouponPricer {
  fn cms_spread_pricer_base(Self) -> CmsSpreadCouponPricerBase
  fn correlation(Self) -> @observe.Handle[&@quotes.Quote] = _
  fn set_correlation(Self, @observe.Handle[&@quotes.Quote]) -> Unit raise @base.QlError = _
}

///|
pub fn CmsSpreadCouponPricerBase::new(
  correlation? : @observe.Handle[&@quotes.Quote],
) -> Self raise @base.QlError {
  let correlation = correlation.unwrap_or(
    @observe.Handle::new(value => @observe.Observable::node(value)),
  )
  let node = @observe.Node::new()
  node.register_with(@observe.Observable::node(correlation))
  { node, correlation, }
}

///|
impl CmsSpreadCouponPricer with fn correlation(self) {
  self.cms_spread_pricer_base().correlation
}

///|
impl CmsSpreadCouponPricer with fn set_correlation(self, value) raise @base.QlError {
  let base = self.cms_spread_pricer_base()
  ignore(base.node.unregister_with(@observe.Observable::node(base.correlation)))
  base.correlation = value
  base.node.register_with(@observe.Observable::node(value))
  FloatingRateCouponPricer::update(self)
}

///|
pub impl @observe.Observable for CmsSpreadCouponPricerBase with fn node(self) {
  self.node
}

///|
pub struct CmsSpreadLeg {
  priv schedule : @schedules.Schedule
  priv index : SwapSpreadIndex
  priv mut notionals : Array[Double]
  priv mut fixing_days : Array[Int32]
  priv mut gearings : Array[Double]
  priv mut spreads : Array[Double]
  priv mut caps : Array[Double]
  priv mut floors : Array[Double]
  priv mut payment_day_counter : @time.DayCounter
  priv mut payment_adjustment : @time.BusinessDayConvention
  priv mut in_arrears : Bool
  priv mut zero_payments : Bool
}

///|
pub fn CmsSpreadLeg::new(
  schedule : @schedules.Schedule,
  index : SwapSpreadIndex,
) -> Self {
  {
    schedule,
    index,
    notionals: [],
    fixing_days: [],
    gearings: [],
    spreads: [],
    caps: [],
    floors: [],
    payment_day_counter: @time.DayCounter::new(),
    payment_adjustment: @time.Following,
    in_arrears: false,
    zero_payments: false,
  }
}

///|
pub fn CmsSpreadLeg::with_notional(self : Self, value : Double) -> Self {
  self.notionals = [value]
  self
}

///|
pub fn CmsSpreadLeg::with_notionals(
  self : Self,
  values : Array[Double],
) -> Self {
  self.notionals = values.copy()
  self
}

///|
pub fn CmsSpreadLeg::with_fixing_day(self : Self, value : Int32) -> Self {
  self.fixing_days = [value]
  self
}

///|
pub fn CmsSpreadLeg::with_fixing_days(
  self : Self,
  values : Array[Int32],
) -> Self {
  self.fixing_days = values.copy()
  self
}

///|
pub fn CmsSpreadLeg::with_gearing(self : Self, value : Double) -> Self {
  self.gearings = [value]
  self
}

///|
pub fn CmsSpreadLeg::with_gearings(self : Self, values : Array[Double]) -> Self {
  self.gearings = values.copy()
  self
}

///|
pub fn CmsSpreadLeg::with_spread(self : Self, value : Double) -> Self {
  self.spreads = [value]
  self
}

///|
pub fn CmsSpreadLeg::with_spreads(self : Self, values : Array[Double]) -> Self {
  self.spreads = values.copy()
  self
}

///|
pub fn CmsSpreadLeg::with_cap(self : Self, value : Double) -> Self {
  self.caps = [value]
  self
}

///|
pub fn CmsSpreadLeg::with_caps(self : Self, values : Array[Double]) -> Self {
  self.caps = values.copy()
  self
}

///|
pub fn CmsSpreadLeg::with_floor(self : Self, value : Double) -> Self {
  self.floors = [value]
  self
}

///|
pub fn CmsSpreadLeg::with_floors(self : Self, values : Array[Double]) -> Self {
  self.floors = values.copy()
  self
}

///|
pub fn CmsSpreadLeg::with_payment_day_counter(
  self : Self,
  value : @time.DayCounter,
) -> Self {
  self.payment_day_counter = value
  self
}

///|
pub fn CmsSpreadLeg::with_payment_adjustment(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.payment_adjustment = value
  self
}

///|
pub fn CmsSpreadLeg::in_arrears(self : Self, value~ : Bool = true) -> Self {
  self.in_arrears = value
  self
}

///|
pub fn CmsSpreadLeg::with_zero_payments(
  self : Self,
  value~ : Bool = true,
) -> Self {
  self.zero_payments = value
  self
}

///|
fn cms_spread_from_spec(
  spec : @core.FloatingCouponSpec,
  index : SwapSpreadIndex,
) -> CmsSpreadCoupon raise @base.QlError {
  CmsSpreadCoupon::new(
    spec.payment_date,
    spec.nominal,
    spec.accrual_start_date,
    spec.accrual_end_date,
    spec.fixing_days,
    index,
    gearing=spec.gearing,
    spread=spec.spread,
    reference_period_start=spec.reference_period_start,
    reference_period_end=spec.reference_period_end,
    day_counter=spec.payment_day_counter,
    is_in_arrears=spec.is_in_arrears,
    ex_coupon_date=spec.ex_coupon_date,
    fixing_convention=spec.fixing_convention,
  )
}

///|
pub fn CmsSpreadLeg::build(self : Self) -> @core.Leg raise @base.QlError {
  let plain = fn(spec : @core.FloatingCouponSpec) -> &@core.Coupon raise {
    cms_spread_from_spec(spec, self.index)
  }
  let capped = fn(spec : @core.FloatingCouponSpec) -> &@core.Coupon raise {
    CappedFlooredCouponBase::new(
      cms_spread_from_spec(spec, self.index),
      cap=spec.cap,
      floor=spec.floor,
    )
  }
  @base.ql_wrap(() => {
    @core.floating_leg(
      self.schedule,
      self.notionals,
      () => @indexes.InterestRateIndex::fixing_days(self.index),
      self.payment_day_counter,
      self.payment_adjustment,
      self.fixing_days,
      self.gearings,
      self.spreads,
      self.caps,
      self.floors,
      self.in_arrears,
      self.zero_payments,
      plain,
      capped,
    )
  })
}
