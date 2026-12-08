// Ported from QuantLib v1.44 ql/cashflows/yoyinflationcoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/yoyinflationcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
/// State corresponding to YoYInflationCoupon's C++ data members.
pub struct YoYInflationCouponBase {
  inflation : InflationCouponBase
  yoy_index : @inflation_index.YoYInflationIndex
  interpolation : @inflation_index.InterpolationType
  gearing : Double
  spread : Double
}

///|
pub(open) trait YoYInflationCoupon: InflationCoupon {
  fn yoy_coupon_base(Self) -> YoYInflationCouponBase
  fn inflation_base(Self) -> InflationCouponBase = _
  fn index(Self) -> &@inflation_index.InflationIndex = _
  fn gearing(Self) -> Double = _
  fn spread(Self) -> Double = _
  fn adjustedFixing(Self) -> Double raise @base.QlError = _
  fn yoyIndex(Self) -> @inflation_index.YoYInflationIndex = _
  fn interpolation(Self) -> @inflation_index.InterpolationType = _
  fn as_yoy_coupon(Self) -> &YoYInflationCoupon? = _
  fn checkPricer(Self, &InflationCouponPricer) -> Bool = _
  // Default YoY implementation of the virtual InflationCoupon::indexFixing.
  fn lagged_yoy_fixing(Self) -> Double raise @base.QlError = _
}

///|
pub fn YoYInflationCouponBase::new(
  payment_date : @time.Date,
  nominal : Double,
  accrual_start_date : @time.Date,
  accrual_end_date : @time.Date,
  fixing_days : Int32,
  index : @inflation_index.YoYInflationIndex,
  observation_lag : @time.Period,
  interpolation : @inflation_index.InterpolationType,
  day_counter : @time.DayCounter,
  gearing~ : Double = 1.0,
  spread~ : Double = 0.0,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
) -> YoYInflationCouponBase raise @base.QlError {
  let inflation = InflationCouponBase::new(
    payment_date,
    nominal,
    accrual_start_date,
    accrual_end_date,
    fixing_days,
    index,
    observation_lag,
    day_counter,
    reference_period_start~,
    reference_period_end~,
  )
  { inflation, yoy_index: index, interpolation, gearing, spread, }
}

///|
pub fn YoYInflationCouponBase::accept(
  self : YoYInflationCouponBase,
  visitor : @observe.Visitor[YoYInflationCouponBase],
) -> Unit raise {
  (visitor.visit)(self)
}

///|

///|
impl YoYInflationCoupon with fn inflation_base(self) {
  self.yoy_coupon_base().inflation
}

///|
impl YoYInflationCoupon with fn gearing(self) {
  self.yoy_coupon_base().gearing
}

///|
impl YoYInflationCoupon with fn spread(self) {
  self.yoy_coupon_base().spread
}

///|
impl YoYInflationCoupon with fn yoyIndex(self) {
  self.yoy_coupon_base().yoy_index
}

///|
impl YoYInflationCoupon with fn interpolation(self) {
  self.yoy_coupon_base().interpolation
}

///|
impl YoYInflationCoupon with fn as_yoy_coupon(self) {
  Some(self)
}

///|
impl YoYInflationCoupon with fn index(self) {
  self.yoy_coupon_base().yoy_index
}

///|
impl YoYInflationCoupon with fn lagged_yoy_fixing(self) raise @base.QlError {
  let state = self.yoy_coupon_base()
  @inflation_index.CPI::lagged_yoy_rate(
    state.yoy_index,
    @core.Coupon::accrual_end_date(self),
    InflationCoupon::observationLag(self),
    state.interpolation,
  )
}

///|
impl YoYInflationCoupon with fn adjustedFixing(self) raise @base.QlError {
  (InflationCoupon::rate(self) - YoYInflationCoupon::spread(self)) /
  YoYInflationCoupon::gearing(self)
}

///|
impl YoYInflationCoupon with fn checkPricer(self, pricer) {
  InflationCouponPricer::supports_yoy(pricer)
}

///|
pub impl YoYInflationCoupon for YoYInflationCouponBase with fn yoy_coupon_base(
  self,
) {
  self
}

///|
pub impl InflationCoupon for YoYInflationCouponBase with fn inflation_base(self) {
  self.inflation
}

///|
pub impl InflationCoupon for YoYInflationCouponBase with fn as_yoy_coupon(self) {
  Some(self)
}

///|
pub impl InflationCoupon for YoYInflationCouponBase with fn checkPricer(
  self,
  pricer,
) {
  InflationCouponPricer::supports_yoy(pricer)
}

///|
pub impl InflationCoupon for YoYInflationCouponBase with fn indexFixing(self) raise @base.QlError {
  YoYInflationCoupon::lagged_yoy_fixing(self)
}

///|
pub impl InflationCoupon for YoYInflationCouponBase with fn performCalculations(
  self,
) raise @base.QlError {
  let pricer = match self.inflation.pricer {
    Some(value) => value
    None => @base.ql_fail("pricer not set")
  }
  pricer.initialize(self)
  self.inflation.rate = pricer.swapletRate()
}

///|
pub impl @core.Coupon for YoYInflationCouponBase with fn coupon_base(self) {
  self.inflation.coupon
}

///|
pub impl @core.Coupon for YoYInflationCouponBase with fn day_counter(self) {
  self.inflation.day_counter
}

///|
pub impl @core.Coupon for YoYInflationCouponBase with fn rate(self) raise @base.QlError {
  InflationCoupon::rate(self)
}

///|
pub impl @core.Coupon for YoYInflationCouponBase with fn accrued_amount(
  self,
  date,
) raise @base.QlError {
  InflationCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for YoYInflationCouponBase with fn cashflow_base(self) {
  self.inflation.coupon.cashflow
}

///|
pub impl @core.CashFlow for YoYInflationCouponBase with fn amount(self) raise @base.QlError {
  InflationCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for YoYInflationCouponBase with fn as_coupon(self) {
  Some(self)
}

///|
pub impl @core.CashFlow for YoYInflationCouponBase with fn publish_self(self) {
  publish_inflation_coupon(self)
}

///|
pub impl @observe.Observable for YoYInflationCouponBase with fn node(self) {
  self.inflation.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for YoYInflationCouponBase with fn date(self) {
  self.inflation.coupon.payment_date
}

///|
pub impl @observe.Event for YoYInflationCouponBase with fn has_occurred(
  self,
  ref_date~ : @time.Date = @base.null(),
  include_ref_date~ : Bool? = None,
) raise @base.QlError {
  @core.CashFlow::has_occurred(self, ref_date~, include_ref_date~)
}

///|
pub impl @observe.LazyObjectBehavior for YoYInflationCouponBase with fn base(
  self,
) {
  self.inflation.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for YoYInflationCouponBase with fn perform_calculations(
  self,
) raise {
  InflationCoupon::performCalculations(self)
}

///|
/// Fluent builder for a leg of YoY inflation coupons.
pub struct YoYInflationLeg {
  schedule : @schedules.Schedule
  calendar : @time.Calendar
  index : @inflation_index.YoYInflationIndex
  observation_lag : @time.Period
  interpolation : @inflation_index.InterpolationType
  mut notionals : Array[Double]
  mut payment_day_counter : @time.DayCounter
  mut payment_adjustment : @time.BusinessDayConvention
  mut fixing_days : Array[Int32]
  mut gearings : Array[Double]
  mut spreads : Array[Double]
  mut caps : Array[Double]
  mut floors : Array[Double]
}

///|
pub fn yoyInflationLeg(
  schedule : @schedules.Schedule,
  calendar : @time.Calendar,
  index : @inflation_index.YoYInflationIndex,
  observation_lag : @time.Period,
  interpolation : @inflation_index.InterpolationType,
) -> YoYInflationLeg {
  {
    schedule,
    calendar,
    index,
    observation_lag: observation_lag.copy(),
    interpolation,
    notionals: [],
    payment_day_counter: @time.DayCounter::new(),
    payment_adjustment: @time.ModifiedFollowing,
    fixing_days: [],
    gearings: [],
    spreads: [],
    caps: [],
    floors: [],
  }
}

///|
pub fn YoYInflationLeg::withNotionalsArray(
  self : YoYInflationLeg,
  values : Array[Double],
) -> YoYInflationLeg {
  self.notionals = values.copy()
  self
}

///|
pub fn YoYInflationLeg::withNotionals(
  self : YoYInflationLeg,
  value : Double,
) -> YoYInflationLeg {
  self.notionals = [value]
  self
}

///|
pub fn YoYInflationLeg::withPaymentDayCounter(
  self : YoYInflationLeg,
  value : @time.DayCounter,
) -> YoYInflationLeg {
  self.payment_day_counter = value
  self
}

///|
pub fn YoYInflationLeg::withPaymentAdjustment(
  self : YoYInflationLeg,
  value : @time.BusinessDayConvention,
) -> YoYInflationLeg {
  self.payment_adjustment = value
  self
}

///|
pub fn YoYInflationLeg::withFixingDaysArray(
  self : YoYInflationLeg,
  values : Array[Int32],
) -> YoYInflationLeg {
  self.fixing_days = values.copy()
  self
}

///|
pub fn YoYInflationLeg::withFixingDays(
  self : YoYInflationLeg,
  value : Int32,
) -> YoYInflationLeg {
  self.fixing_days = [value]
  self
}

///|
pub fn YoYInflationLeg::withGearingsArray(
  self : YoYInflationLeg,
  values : Array[Double],
) -> YoYInflationLeg {
  self.gearings = values.copy()
  self
}

///|
pub fn YoYInflationLeg::withGearings(
  self : YoYInflationLeg,
  value : Double,
) -> YoYInflationLeg {
  self.gearings = [value]
  self
}

///|
pub fn YoYInflationLeg::withSpreadsArray(
  self : YoYInflationLeg,
  values : Array[Double],
) -> YoYInflationLeg {
  self.spreads = values.copy()
  self
}

///|
pub fn YoYInflationLeg::withSpreads(
  self : YoYInflationLeg,
  value : Double,
) -> YoYInflationLeg {
  self.spreads = [value]
  self
}

///|
pub fn YoYInflationLeg::withCapsArray(
  self : YoYInflationLeg,
  values : Array[Double],
) -> YoYInflationLeg {
  self.caps = values.copy()
  self
}

///|
pub fn YoYInflationLeg::withCaps(
  self : YoYInflationLeg,
  value : Double,
) -> YoYInflationLeg {
  self.caps = [value]
  self
}

///|
pub fn YoYInflationLeg::withFloorsArray(
  self : YoYInflationLeg,
  values : Array[Double],
) -> YoYInflationLeg {
  self.floors = values.copy()
  self
}

///|
pub fn YoYInflationLeg::withFloors(
  self : YoYInflationLeg,
  value : Double,
) -> YoYInflationLeg {
  self.floors = [value]
  self
}

///|
fn[T] YoYInflationLeg::value_at(
  values : Array[T],
  index : Int32,
  fallback : T,
) -> T {
  @base.get(values, index, fallback)
}

///|
pub fn YoYInflationLeg::build(
  self : YoYInflationLeg,
) -> @core.Leg raise @base.QlError {
  let n = self.schedule.size() - 1
  @base.ql_require(
    !self.payment_day_counter.empty(),
    "no payment daycounter given",
  )
  @base.ql_require(self.notionals.length() > 0, "no notional given")
  @base.ql_require(self.notionals.length() <= n, "too many nominals")
  @base.ql_require(self.gearings.length() <= n, "too many gearings")
  @base.ql_require(self.spreads.length() <= n, "too many spreads")
  @base.ql_require(self.caps.length() <= n, "too many caps")
  @base.ql_require(self.floors.length() <= n, "too many floors")
  let leg : @core.Leg = []
  if n <= 0 {
    return leg
  }
  for i in 0..<n {
    let start = self.schedule.date(i)
    let end = self.schedule.date(i + 1)
    let payment_date = self.calendar.adjust(
      end,
      convention=self.payment_adjustment,
    )
    let reference_start = if i == 0 &&
      self.schedule.has_is_regular() &&
      !self.schedule.is_regular(i + 1) {
      self.schedule
      .calendar()
      .adjust(
        end.sub_period(self.schedule.tenor()),
        convention=self.schedule.business_day_convention(),
      )
    } else {
      start
    }
    let reference_end = if i == n - 1 &&
      self.schedule.has_is_regular() &&
      !self.schedule.is_regular(i + 1) {
      self.schedule
      .calendar()
      .adjust(
        start.add_period(self.schedule.tenor()),
        convention=self.schedule.business_day_convention(),
      )
    } else {
      end
    }
    let gearing = YoYInflationLeg::value_at(self.gearings, i, 1.0)
    let spread = YoYInflationLeg::value_at(self.spreads, i, 0.0)
    let cap = YoYInflationLeg::value_at(self.caps, i, @base.null())
    let floor = YoYInflationLeg::value_at(self.floors, i, @base.null())
    let coupon = YoYInflationCouponBase::new(
      payment_date,
      YoYInflationLeg::value_at(self.notionals, i, 1.0),
      start,
      end,
      YoYInflationLeg::value_at(self.fixing_days, i, 0),
      self.index,
      self.observation_lag,
      self.interpolation,
      self.payment_day_counter,
      gearing~,
      spread~,
      reference_period_start=reference_start,
      reference_period_end=reference_end,
    )
    if gearing == 0.0 {
      leg.push(
        @core.FixedRateCoupon::new(
          payment_date,
          YoYInflationLeg::value_at(self.notionals, i, 1.0),
          @core.effective_fixed_rate(self.spreads, self.caps, self.floors, i),
          self.payment_day_counter,
          start,
          end,
          reference_period_start=reference_start,
          reference_period_end=reference_end,
        ),
      )
    } else if @base.is_null(cap) && @base.is_null(floor) {
      leg.push(coupon)
    } else {
      leg.push(CappedFlooredYoYInflationCoupon::from_coupon(coupon, cap, floor))
    }
  }
  if self.caps.length() == 0 && self.floors.length() == 0 {
    let pricer : &InflationCouponPricer = YoYInflationCouponPricerBase::new(
      None,
      None,
    )
    setCouponPricer(leg, pricer)
  }
  leg
}
