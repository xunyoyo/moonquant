// Ported from QuantLib v1.44 ql/cashflows/floatingratecoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/floatingratecoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2006, 2007 Cristina Duminuco
// Copyright (C) 2006 Ferdinando Ametrano

///|
let floating_rate_coupon_slot : Ref[&FloatingRateCoupon?] = Ref(None)

///|
pub fn publish_floating_rate_coupon(coupon : &FloatingRateCoupon) -> Unit {
  floating_rate_coupon_slot.val = Some(coupon)
}

///|
pub fn as_floating_rate_coupon(
  cashflow : &@core.CashFlow,
) -> &FloatingRateCoupon? {
  floating_rate_coupon_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let result = floating_rate_coupon_slot.val
  floating_rate_coupon_slot.val = None
  result
}

///|
/// State corresponding to FloatingRateCoupon's protected C++ members.
pub struct FloatingRateCouponBase {
  coupon : @core.CouponBase
  index : &@indexes.InterestRateIndex
  day_counter : @time.DayCounter
  fixing_days : Int32
  gearing : Double
  spread : Double
  is_in_arrears : Bool
  fixing_convention : @time.BusinessDayConvention
  mut pricer : &FloatingRateCouponPricer?
  mut rate : Double
}

///|
pub(open) trait FloatingRateCoupon: @core.Coupon {
  fn floating_rate_base(Self) -> FloatingRateCouponBase
  fn price(Self, @observe.Handle[&@yield.YieldTermStructure]) -> Double raise @base.QlError = _
  fn index(Self) -> &@indexes.InterestRateIndex = _
  fn fixingDays(Self) -> Int32 = _
  fn fixingDate(Self) -> @time.Date raise @base.QlError = _
  fn gearing(Self) -> Double = _
  fn spread(Self) -> Double = _
  fn indexFixing(Self) -> Double raise @base.QlError = _
  fn convexityAdjustment(Self) -> Double raise @base.QlError = _
  fn adjustedFixing(Self) -> Double raise @base.QlError = _
  fn isInArrears(Self) -> Bool = _
  fn fixingConvention(Self) -> @time.BusinessDayConvention = _
  fn performCalculations(Self) -> Unit raise @base.QlError = _
  fn rate(Self) -> Double raise @base.QlError = _
  fn accruedAmount(Self, @time.Date) -> Double raise @base.QlError = _
  fn setPricer(Self, &FloatingRateCouponPricer) -> Unit raise @base.QlError = _
  fn pricer(Self) -> &FloatingRateCouponPricer? = _
  fn capped_floored_underlying(Self) -> &FloatingRateCoupon? = _
  fn digital_pricer_underlying(Self) -> &FloatingRateCoupon? = _
  fn accept(Self, @observe.Visitor[&FloatingRateCoupon]) -> Unit raise = _
}

///|
impl FloatingRateCoupon with fn capped_floored_underlying(_self) {
  None
}

///|
impl FloatingRateCoupon with fn digital_pricer_underlying(_self) {
  None
}

///|
pub fn FloatingRateCouponBase::new(
  payment_date : @time.Date,
  nominal : Double,
  start_date : @time.Date,
  end_date : @time.Date,
  fixing_days : Int32,
  index : &@indexes.InterestRateIndex,
  gearing~ : Double = 1.0,
  spread~ : Double = 0.0,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  day_counter~ : @time.DayCounter = @time.DayCounter::new(),
  is_in_arrears~ : Bool = false,
  ex_coupon_date~ : @time.Date = @base.null(),
  fixing_convention~ : @time.BusinessDayConvention = @time.Preceding,
) -> FloatingRateCouponBase raise @base.QlError {
  @base.ql_require(gearing != 0.0, "Null gearing not allowed")
  let coupon = @core.CouponBase::new(
    payment_date,
    nominal,
    start_date,
    end_date,
    reference_period_start~,
    reference_period_end~,
    ex_coupon_date~,
  )
  let dc = if day_counter.empty() {
    @indexes.InterestRateIndex::day_counter(index)
  } else {
    day_counter
  }
  coupon.cashflow.lazy_base
  .node()
  .register_with(@observe.Observable::node(index))
  coupon.cashflow.lazy_base.node().register_with(@observe.Settings::node())
  {
    coupon,
    index,
    day_counter: dc,
    fixing_days: if fixing_days == @base.QL_MAX_INTEGER {
      @indexes.InterestRateIndex::fixing_days(index)
    } else {
      fixing_days
    },
    gearing,
    spread,
    is_in_arrears,
    fixing_convention,
    pricer: None,
    rate: @base.null(),
  }
}

///|
pub impl FloatingRateCoupon for FloatingRateCouponBase with fn floating_rate_base(
  self,
) {
  self
}

///|
impl FloatingRateCoupon with fn index(self) {
  self.floating_rate_base().index
}

///|
impl FloatingRateCoupon with fn fixingDays(self) {
  self.floating_rate_base().fixing_days
}

///|
impl FloatingRateCoupon with fn gearing(self) {
  self.floating_rate_base().gearing
}

///|
impl FloatingRateCoupon with fn spread(self) {
  self.floating_rate_base().spread
}

///|
impl FloatingRateCoupon with fn isInArrears(self) {
  self.floating_rate_base().is_in_arrears
}

///|
impl FloatingRateCoupon with fn fixingConvention(self) {
  self.floating_rate_base().fixing_convention
}

///|
impl FloatingRateCoupon with fn fixingDate(self) raise @base.QlError {
  let base = self.floating_rate_base()
  let reference_date = if base.is_in_arrears {
    @core.Coupon::accrual_end_date(self)
  } else {
    @core.Coupon::accrual_start_date(self)
  }
  base.index
  .fixing_calendar()
  .advance(
    reference_date,
    -base.fixing_days,
    @time.Days,
    convention=base.fixing_convention,
  )
}

///|
impl FloatingRateCoupon with fn indexFixing(self) raise @base.QlError {
  self.index().fixing(self.fixingDate())
}

///|
impl FloatingRateCoupon with fn convexityAdjustment(self) raise @base.QlError {
  if self.gearing() == 0.0 {
    0.0
  } else {
    self.adjustedFixing() - self.indexFixing()
  }
}

///|
impl FloatingRateCoupon with fn adjustedFixing(self) raise @base.QlError {
  (FloatingRateCoupon::rate(self) - self.spread()) / self.gearing()
}

///|
impl FloatingRateCoupon with fn rate(self) raise @base.QlError {
  let base = self.floating_rate_base()
  base.coupon.cashflow.lazy_base.calculate(() => {
    FloatingRateCoupon::performCalculations(self)
  }) catch {
    @base.QlError::_ as error => raise error
    error => @base.ql_fail(error.to_string())
  }
  base.rate
}

///|
impl FloatingRateCoupon with fn performCalculations(self) raise @base.QlError {
  let pricer = match self.floating_rate_base().pricer {
    Some(value) => value
    None => @base.ql_fail("pricer not set")
  }
  pricer.initialize(self)
  self.floating_rate_base().rate = pricer.swapletRate()
}

///|
impl FloatingRateCoupon with fn accruedAmount(self, date) raise @base.QlError {
  if date <= @core.Coupon::accrual_start_date(self) ||
    date > @core.Coupon::date(self) {
    0.0
  } else {
    @core.Coupon::nominal(self) *
    FloatingRateCoupon::rate(self) *
    @core.Coupon::accrued_period(self, date)
  }
}

///|
impl FloatingRateCoupon with fn setPricer(self, pricer) raise @base.QlError {
  self.floating_rate_base().set_pricer_base(pricer)
}

///|
fn FloatingRateCouponBase::set_pricer_base(
  self : FloatingRateCouponBase,
  pricer : &FloatingRateCouponPricer,
) -> Unit raise @base.QlError {
  let node = self.coupon.cashflow.lazy_base.node()
  match self.pricer {
    Some(previous) =>
      ignore(node.unregister_with(@observe.Observable::node(previous)))
    None => ()
  }
  self.pricer = Some(pricer)
  node.register_with(@observe.Observable::node(pricer))
  self.coupon.cashflow.lazy_base.update()
}

///|
impl FloatingRateCoupon with fn pricer(self) {
  self.floating_rate_base().pricer
}

///|
impl FloatingRateCoupon with fn price(self, discount_curve) raise @base.QlError {
  @core.CashFlow::amount(self) *
  discount_curve.get().discount(@observe.Event::date(self))
}

///|
impl FloatingRateCoupon with fn accept(self, visitor) raise {
  (visitor.visit)(self)
}

///|
pub impl @core.Coupon for FloatingRateCouponBase with fn coupon_base(self) {
  self.coupon
}

///|
pub impl @core.Coupon for FloatingRateCouponBase with fn day_counter(self) {
  self.day_counter
}

///|
pub impl @core.Coupon for FloatingRateCouponBase with fn rate(self) raise @base.QlError {
  FloatingRateCoupon::rate(self)
}

///|
pub impl @core.Coupon for FloatingRateCouponBase with fn accrued_amount(
  self,
  date,
) raise @base.QlError {
  FloatingRateCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for FloatingRateCouponBase with fn cashflow_base(self) {
  self.coupon.cashflow
}

///|
pub impl @core.CashFlow for FloatingRateCouponBase with fn amount(self) raise @base.QlError {
  FloatingRateCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for FloatingRateCouponBase with fn as_coupon(self) {
  Some(self)
}

///|
pub impl @core.CashFlow for FloatingRateCouponBase with fn publish_self(self) {
  publish_floating_rate_coupon(self)
}

///|
pub impl @observe.Observable for FloatingRateCouponBase with fn node(self) {
  self.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for FloatingRateCouponBase with fn date(self) {
  self.coupon.payment_date
}

///|
pub impl @observe.LazyObjectBehavior for FloatingRateCouponBase with fn base(
  self,
) {
  self.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for FloatingRateCouponBase with fn perform_calculations(
  self,
) raise {
  FloatingRateCoupon::performCalculations(self)
}
