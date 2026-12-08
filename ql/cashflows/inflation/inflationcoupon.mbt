// Ported from QuantLib v1.44 ql/cashflows/inflationcoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/inflationcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
let inflation_coupon_slot : Ref[&InflationCoupon?] = Ref(None)

///|
/// Publishes an inflation coupon to the cross-package dispatch slot (D0244, K0056).
pub fn publish_inflation_coupon(coupon : &InflationCoupon) -> Unit {
  inflation_coupon_slot.val = Some(coupon)
}

///|
/// Corresponds to C++ `dynamic_pointer_cast<InflationCoupon>` for a cash flow.
pub fn as_inflation_coupon(cashflow : &@core.CashFlow) -> &InflationCoupon? {
  inflation_coupon_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let result = inflation_coupon_slot.val
  inflation_coupon_slot.val = None
  result
}

///|
/// State corresponding to InflationCoupon's protected C++ data.
pub struct InflationCouponBase {
  coupon : @core.CouponBase
  mut pricer : &InflationCouponPricer?
  index : &@inflation_index.InflationIndex
  observation_lag : @time.Period
  day_counter : @time.DayCounter
  fixing_days : Int32
  mut rate : Double
}

///|
/// Base contract for coupons whose rate is determined by an inflation index.
pub(open) trait InflationCoupon: @core.Coupon {
  fn inflation_base(Self) -> InflationCouponBase
  fn price(Self, @observe.Handle[&@yield.YieldTermStructure]) -> Double raise @base.QlError = _
  fn index(Self) -> &@inflation_index.InflationIndex = _
  fn observationLag(Self) -> @time.Period = _
  fn fixingDays(Self) -> Int32 = _
  fn fixingDate(Self) -> @time.Date raise @base.QlError = _
  fn indexFixing(Self) -> Double raise @base.QlError = _
  fn rate(Self) -> Double raise @base.QlError = _
  fn performCalculations(Self) -> Unit raise @base.QlError = _
  fn accruedAmount(Self, @time.Date) -> Double raise @base.QlError = _
  fn dayCounter(Self) -> @time.DayCounter = _
  fn setPricer(Self, &InflationCouponPricer) -> Unit raise @base.QlError = _
  fn pricer(Self) -> &InflationCouponPricer? = _
  fn checkPricer(Self, &InflationCouponPricer) -> Bool = _
  fn as_yoy_coupon(Self) -> &YoYInflationCoupon? = _
  fn accept_coupon(Self, @observe.Visitor[&@core.Coupon]) -> Unit raise = _
  fn update(Self) -> Unit = _
}

///|
pub fn InflationCouponBase::new(
  payment_date : @time.Date,
  nominal : Double,
  accrual_start_date : @time.Date,
  accrual_end_date : @time.Date,
  fixing_days : Int32,
  index : &@inflation_index.InflationIndex,
  observation_lag : @time.Period,
  day_counter : @time.DayCounter,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  ex_coupon_date~ : @time.Date = @base.null(),
) -> InflationCouponBase raise @base.QlError {
  let coupon = @core.CouponBase::new(
    payment_date,
    nominal,
    accrual_start_date,
    accrual_end_date,
    reference_period_start~,
    reference_period_end~,
    ex_coupon_date~,
  )
  coupon.cashflow.lazy_base
  .node()
  .register_with(@observe.Observable::node(index))
  coupon.cashflow.lazy_base.node().register_with(@observe.Settings::node())
  {
    coupon,
    pricer: None,
    index,
    observation_lag: observation_lag.copy(),
    day_counter,
    fixing_days,
    rate: @base.null(),
  }
}

///|
pub fn InflationCouponBase::accept(
  self : InflationCouponBase,
  visitor : @observe.Visitor[InflationCouponBase],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
impl InflationCoupon with fn dayCounter(self) {
  self.inflation_base().day_counter
}

///|
impl InflationCoupon with fn index(self) {
  self.inflation_base().index
}

///|
impl InflationCoupon with fn observationLag(self) {
  self.inflation_base().observation_lag.copy()
}

///|
impl InflationCoupon with fn fixingDays(self) {
  self.inflation_base().fixing_days
}

///|
impl InflationCoupon with fn fixingDate(self) raise @base.QlError {
  let base = self.inflation_base()
  base.index
  .fixing_calendar()
  .advance(
    base.coupon.reference_period_end.sub_period(base.observation_lag),
    -base.fixing_days,
    @time.Days,
    convention=@time.ModifiedPreceding,
  )
}

///|
impl InflationCoupon with fn indexFixing(self) raise @base.QlError {
  self.inflation_base().index.fixing(self.fixingDate())
}

///|
impl InflationCoupon with fn rate(self) raise @base.QlError {
  inflation_coupon_swaplet_rate(self)
}

///|
fn inflation_coupon_swaplet_rate(
  coupon : &InflationCoupon,
) -> Double raise @base.QlError {
  let base = coupon.inflation_base()
  base.coupon.cashflow.lazy_base.calculate(() => {
    InflationCoupon::performCalculations(coupon)
  }) catch {
    @base.QlError::_ as error => raise error
    error => @base.ql_fail(error.to_string())
  }
  base.rate
}

///|
impl InflationCoupon with fn performCalculations(self) raise @base.QlError {
  let pricer = match self.inflation_base().pricer {
    Some(value) => value
    None => @base.ql_fail("pricer not set")
  }
  pricer.initialize(self)
  self.inflation_base().rate = pricer.swapletRate()
}

///|
impl InflationCoupon with fn setPricer(self, pricer) raise @base.QlError {
  @base.ql_require(self.checkPricer(pricer), "pricer given is wrong type")
  let base = self.inflation_base()
  match base.pricer {
    Some(previous) =>
      ignore(self.node().unregister_with(@observe.Observable::node(previous)))
    None => ()
  }
  base.pricer = Some(pricer)
  self.node().register_with(@observe.Observable::node(pricer))
  @observe.LazyObjectBehavior::update(self)
}

///|
impl InflationCoupon with fn pricer(self) {
  self.inflation_base().pricer
}

///|
impl InflationCoupon with fn checkPricer(self, _) {
  true
}

///|
impl InflationCoupon with fn update(self) {
  @observe.LazyObjectBehavior::update(self)
}

///|
impl InflationCoupon with fn price(self, discounting_curve) raise @base.QlError {
  @core.CashFlow::amount(self) *
  discounting_curve.get().discount(@core.Coupon::date(self))
}

///|
impl InflationCoupon with fn accruedAmount(self, date) raise @base.QlError {
  let base = self.inflation_base().coupon
  if date <= base.accrual_start_date || date > base.payment_date {
    0.0
  } else {
    base.nominal *
    InflationCoupon::rate(self) *
    @core.Coupon::accrued_period(self, date)
  }
}

///|
impl InflationCoupon with fn accept_coupon(self, visitor) raise {
  (visitor.visit)(self)
}

///|
impl InflationCoupon with fn as_yoy_coupon(_) {
  None
}

///|
pub impl InflationCoupon for InflationCouponBase with fn inflation_base(self) {
  self
}

///|
pub impl @core.Coupon for InflationCouponBase with fn coupon_base(self) {
  self.coupon
}

///|
pub impl @core.Coupon for InflationCouponBase with fn day_counter(self) {
  self.day_counter
}

///|
pub impl @core.Coupon for InflationCouponBase with fn rate(self) raise @base.QlError {
  InflationCoupon::rate(self)
}

///|
pub impl @core.Coupon for InflationCouponBase with fn accrued_amount(self, date) raise @base.QlError {
  InflationCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for InflationCouponBase with fn cashflow_base(self) {
  self.coupon.cashflow
}

///|
pub impl @core.CashFlow for InflationCouponBase with fn amount(self) raise @base.QlError {
  InflationCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for InflationCouponBase with fn as_coupon(self) {
  Some(self)
}

///|
pub impl @core.CashFlow for InflationCouponBase with fn publish_self(self) {
  publish_inflation_coupon(self)
}

///|
pub impl @observe.Observable for InflationCouponBase with fn node(self) {
  self.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for InflationCouponBase with fn date(self) {
  self.coupon.payment_date
}

///|
pub impl @observe.Event for InflationCouponBase with fn has_occurred(
  self,
  ref_date~ : @time.Date = @base.null(),
  include_ref_date~ : Bool? = None,
) raise @base.QlError {
  @core.CashFlow::has_occurred(self, ref_date~, include_ref_date~)
}

///|
pub impl @observe.LazyObjectBehavior for InflationCouponBase with fn base(self) {
  self.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for InflationCouponBase with fn perform_calculations(
  self,
) raise {
  InflationCoupon::performCalculations(self)
}
