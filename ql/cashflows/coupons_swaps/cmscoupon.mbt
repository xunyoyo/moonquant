// Ported from QuantLib v1.44 ql/cashflows/cmscoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/cmscoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Giorgio Facchinetti
// Copyright (C) 2006 Mario Pucci
// Copyright (C) 2006, 2007 StatPro Italia srl

///|
pub struct CmsCouponBase {
  floating : FloatingRateCouponBase
  swap_index : &SwapIndex
}

///|
pub(open) trait CmsCoupon: FloatingRateCoupon {
  fn cms_coupon_base(Self) -> CmsCouponBase
  fn swapIndex(Self) -> &SwapIndex = _
  fn inArrears(Self) -> Bool = _
}

///|
pub fn CmsCouponBase::new(
  payment_date : @time.Date,
  nominal : Double,
  start_date : @time.Date,
  end_date : @time.Date,
  fixing_days : Int32,
  swap_index : &SwapIndex,
  gearing~ : Double = 1.0,
  spread~ : Double = 0.0,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  day_counter~ : @time.DayCounter = @time.DayCounter::new(),
  is_in_arrears~ : Bool = false,
  ex_coupon_date~ : @time.Date = @base.null(),
  fixing_convention~ : @time.BusinessDayConvention = @time.Preceding,
) -> CmsCouponBase raise @base.QlError {
  let floating = FloatingRateCouponBase::new(
    payment_date,
    nominal,
    start_date,
    end_date,
    fixing_days,
    swap_index,
    gearing~,
    spread~,
    reference_period_start~,
    reference_period_end~,
    day_counter~,
    is_in_arrears~,
    ex_coupon_date~,
    fixing_convention~,
  )
  { floating, swap_index, }
}

///|
pub impl FloatingRateCoupon for CmsCouponBase with fn floating_rate_base(self) {
  self.floating
}

///|
pub impl CmsCoupon for CmsCouponBase with fn cms_coupon_base(self) {
  self
}

///|
impl CmsCoupon with fn swapIndex(self) {
  CmsCoupon::cms_coupon_base(self).swap_index
}

///|
impl CmsCoupon with fn inArrears(self) {
  FloatingRateCoupon::isInArrears(self)
}

///|
pub impl FloatingRateCoupon for CmsCouponBase with fn performCalculations(self) raise @base.QlError {
  let pricer = match FloatingRateCoupon::pricer(self) {
    Some(value) => value
    None => @base.ql_fail("pricer not set")
  }
  pricer.initialize(self)
  CmsCoupon::cms_coupon_base(self).floating.rate = pricer.swapletRate()
}

///|
pub impl FloatingRateCoupon for CmsCouponBase with fn convexityAdjustment(self) raise @base.QlError {
  FloatingRateCoupon::adjustedFixing(self) -
  FloatingRateCoupon::indexFixing(self)
}

///|
let cms_coupon_slot : Ref[CmsCouponBase?] = Ref(None)

///|
pub fn as_cms_coupon(cashflow : &@core.CashFlow) -> CmsCouponBase? {
  cms_coupon_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let result = cms_coupon_slot.val
  cms_coupon_slot.val = None
  result
}

///|
pub impl @core.Coupon for CmsCouponBase with fn coupon_base(self) {
  self.floating.coupon
}

///|
pub impl @core.Coupon for CmsCouponBase with fn day_counter(self) {
  self.floating.day_counter
}

///|
pub impl @core.Coupon for CmsCouponBase with fn rate(self) raise @base.QlError {
  FloatingRateCoupon::rate(self)
}

///|
pub impl @core.Coupon for CmsCouponBase with fn accrued_amount(self, date) raise @base.QlError {
  FloatingRateCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for CmsCouponBase with fn cashflow_base(self) {
  self.floating.coupon.cashflow
}

///|
pub impl @core.CashFlow for CmsCouponBase with fn amount(self) raise @base.QlError {
  FloatingRateCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for CmsCouponBase with fn as_coupon(self) {
  Some(self)
}

///|
pub impl @core.CashFlow for CmsCouponBase with fn publish_self(self) {
  publish_floating_rate_coupon(self)
  cms_coupon_slot.val = Some(self)
}

///|
pub impl @observe.Observable for CmsCouponBase with fn node(self) {
  self.floating.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for CmsCouponBase with fn date(self) {
  self.floating.coupon.payment_date
}

///|
pub impl @observe.LazyObjectBehavior for CmsCouponBase with fn base(self) {
  self.floating.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for CmsCouponBase with fn perform_calculations(
  self,
) raise {
  FloatingRateCoupon::performCalculations(self)
}

///|
pub type CappedFlooredCmsCoupon = CappedFlooredCouponBase

///|
pub struct CmsLeg {
  schedule : @schedules.Schedule
  swap_index : &SwapIndex
  mut notionals : Array[Double]
  mut payment_day_counter : @time.DayCounter
  mut payment_adjustment : @time.BusinessDayConvention
  mut fixing_days : Array[Int32]
  mut fixing_convention : @time.BusinessDayConvention
  mut gearings : Array[Double]
  mut spreads : Array[Double]
  mut caps : Array[Double]
  mut floors : Array[Double]
  mut in_arrears : Bool
  mut zero_payments : Bool
  mut ex_coupon_period : @time.Period
  mut ex_coupon_calendar : @time.Calendar
  mut ex_coupon_adjustment : @time.BusinessDayConvention
  mut ex_coupon_end_of_month : Bool
}

///|
pub fn CmsLeg::new(
  schedule : @schedules.Schedule,
  swap_index : &SwapIndex,
) -> CmsLeg {
  {
    schedule,
    swap_index,
    notionals: [],
    payment_day_counter: @time.DayCounter::new(),
    payment_adjustment: @time.Following,
    fixing_days: [],
    fixing_convention: @time.Preceding,
    gearings: [],
    spreads: [],
    caps: [],
    floors: [],
    in_arrears: false,
    zero_payments: false,
    ex_coupon_period: @time.Period::new(0, @time.Days),
    ex_coupon_calendar: @time.Calendar::new(),
    ex_coupon_adjustment: @time.Unadjusted,
    ex_coupon_end_of_month: false,
  }
}

///|
pub fn CmsLeg::with_notionals(self : CmsLeg, values : Array[Double]) -> CmsLeg {
  self.notionals = values.copy()
  self
}

///|
pub fn CmsLeg::with_notional(self : CmsLeg, value : Double) -> CmsLeg {
  self.notionals = [value]
  self
}

///|
pub fn CmsLeg::with_payment_day_counter(
  self : CmsLeg,
  value : @time.DayCounter,
) -> CmsLeg {
  self.payment_day_counter = value
  self
}

///|
pub fn CmsLeg::with_payment_adjustment(
  self : CmsLeg,
  value : @time.BusinessDayConvention,
) -> CmsLeg {
  self.payment_adjustment = value
  self
}

///|
pub fn CmsLeg::with_fixing_days(self : CmsLeg, values : Array[Int32]) -> CmsLeg {
  self.fixing_days = values.copy()
  self
}

///|
pub fn CmsLeg::with_fixing_convention(
  self : CmsLeg,
  value : @time.BusinessDayConvention,
) -> CmsLeg {
  self.fixing_convention = value
  self
}

///|
pub fn CmsLeg::with_gearings(self : CmsLeg, values : Array[Double]) -> CmsLeg {
  self.gearings = values.copy()
  self
}

///|
pub fn CmsLeg::with_spreads(self : CmsLeg, values : Array[Double]) -> CmsLeg {
  self.spreads = values.copy()
  self
}

///|
pub fn CmsLeg::with_caps(self : CmsLeg, values : Array[Double]) -> CmsLeg {
  self.caps = values.copy()
  self
}

///|
pub fn CmsLeg::with_floors(self : CmsLeg, values : Array[Double]) -> CmsLeg {
  self.floors = values.copy()
  self
}

///|
pub fn CmsLeg::in_arrears(self : CmsLeg, flag~ : Bool = true) -> CmsLeg {
  self.in_arrears = flag
  self
}

///|
pub fn CmsLeg::with_zero_payments(self : CmsLeg, flag~ : Bool = true) -> CmsLeg {
  self.zero_payments = flag
  self
}

///|
pub fn CmsLeg::with_ex_coupon_period(
  self : CmsLeg,
  period : @time.Period,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month~ : Bool = false,
) -> CmsLeg {
  self.ex_coupon_period = period.copy()
  self.ex_coupon_calendar = calendar
  self.ex_coupon_adjustment = convention
  self.ex_coupon_end_of_month = end_of_month
  self
}

///|
pub fn CmsLeg::build(
  self : CmsLeg,
) -> Array[&@core.CashFlow] raise @base.QlError {
  let make_coupon = fn(spec : @core.FloatingCouponSpec) -> &@core.Coupon raise {
    CmsCouponBase::new(
      spec.payment_date,
      spec.nominal,
      spec.accrual_start_date,
      spec.accrual_end_date,
      spec.fixing_days,
      self.swap_index,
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
  let capped_coupon = fn(
    spec : @core.FloatingCouponSpec,
  ) -> &@core.Coupon raise {
    let base_coupon = make_coupon(spec)
    let underlying = match as_floating_rate_coupon(base_coupon) {
      Some(value) => value
      None => @base.ql_fail("CmsLeg: floating coupon conversion failed")
    }
    CappedFlooredCouponBase::new(underlying, cap=spec.cap, floor=spec.floor)
  }
  @base.ql_wrap(fn() raise {
    @core.floating_leg(
      self.schedule,
      self.notionals,
      () => @indexes.InterestRateIndex::fixing_days(self.swap_index),
      self.payment_day_counter,
      self.payment_adjustment,
      self.fixing_days,
      self.gearings,
      self.spreads,
      self.caps,
      self.floors,
      self.in_arrears,
      self.zero_payments,
      make_coupon,
      capped_coupon,
      ex_coupon_period=self.ex_coupon_period,
      ex_coupon_calendar=self.ex_coupon_calendar,
      ex_coupon_adjustment=self.ex_coupon_adjustment,
      ex_coupon_end_of_month=self.ex_coupon_end_of_month,
      fixing_convention=self.fixing_convention,
    )
  })
}
