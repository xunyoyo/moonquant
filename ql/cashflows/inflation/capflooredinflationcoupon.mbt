// Ported from QuantLib v1.44 ql/cashflows/capflooredinflationcoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/capflooredinflationcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
/// State for a coupon whose YoY rate is capped or floored.
pub struct CappedFlooredYoYInflationCouponBase {
  yoy_coupon : YoYInflationCouponBase
  underlying : &YoYInflationCoupon?
  is_floored : Bool
  is_capped : Bool
  cap : Double
  floor : Double
}

///|
pub struct CappedFlooredYoYInflationCoupon {
  capped_base : CappedFlooredYoYInflationCouponBase
}

///|
pub fn CappedFlooredYoYInflationCoupon::new(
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
  cap~ : Double = @base.null(),
  floor~ : Double = @base.null(),
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
) -> CappedFlooredYoYInflationCoupon raise @base.QlError {
  let coupon = YoYInflationCouponBase::new(
    payment_date,
    nominal,
    accrual_start_date,
    accrual_end_date,
    fixing_days,
    index,
    observation_lag,
    interpolation,
    day_counter,
    gearing~,
    spread~,
    reference_period_start~,
    reference_period_end~,
  )
  CappedFlooredYoYInflationCoupon::from_coupon(coupon, cap, floor)
}

///|
pub fn CappedFlooredYoYInflationCoupon::from_coupon(
  underlying : YoYInflationCouponBase,
  cap : Double,
  floor : Double,
) -> CappedFlooredYoYInflationCoupon raise @base.QlError {
  CappedFlooredYoYInflationCoupon::build(underlying, None, cap, floor)
}

///|
pub fn CappedFlooredYoYInflationCoupon::with_underlying(
  underlying : &YoYInflationCoupon,
  cap : Double,
  floor : Double,
) -> CappedFlooredYoYInflationCoupon raise @base.QlError {
  let coupon = CappedFlooredYoYInflationCoupon::build(
    underlying,
    Some(underlying),
    cap,
    floor,
  )
  @observe.Observable::node(coupon).register_with(
    @observe.Observable::node(underlying),
  )
  coupon
}

///|
fn CappedFlooredYoYInflationCoupon::build(
  underlying : &YoYInflationCoupon,
  observed_underlying : &YoYInflationCoupon?,
  cap : Double,
  floor : Double,
) -> CappedFlooredYoYInflationCoupon raise @base.QlError {
  let coupon = YoYInflationCouponBase::new(
    @observe.Event::date(underlying),
    @core.Coupon::nominal(underlying),
    @core.Coupon::accrual_start_date(underlying),
    @core.Coupon::accrual_end_date(underlying),
    InflationCoupon::fixingDays(underlying),
    underlying.yoyIndex(),
    InflationCoupon::observationLag(underlying),
    underlying.interpolation(),
    @core.Coupon::day_counter(underlying),
    gearing=underlying.gearing(),
    spread=underlying.spread(),
    reference_period_start=@core.Coupon::reference_period_start(underlying),
    reference_period_end=@core.Coupon::reference_period_end(underlying),
  )
  let gearing = coupon.gearing
  let is_capped = if gearing > 0.0 {
    !@base.is_null(cap)
  } else {
    !@base.is_null(floor)
  }
  let is_floored = if gearing > 0.0 {
    !@base.is_null(floor)
  } else {
    !@base.is_null(cap)
  }
  let effective_cap = if gearing > 0.0 { cap } else { floor }
  let effective_floor = if gearing > 0.0 { floor } else { cap }
  if is_capped && is_floored {
    @base.ql_require(cap >= floor, "cap level less than floor level")
  }
  {
    capped_base: {
      yoy_coupon: coupon,
      underlying: observed_underlying,
      is_floored,
      is_capped,
      cap: effective_cap,
      floor: effective_floor,
    },
  }
}

///|
pub fn CappedFlooredYoYInflationCoupon::cap(
  self : CappedFlooredYoYInflationCoupon,
) -> Double {
  let state = self.capped_base
  if state.yoy_coupon.gearing > 0.0 && state.is_capped {
    state.cap
  } else if state.yoy_coupon.gearing < 0.0 && state.is_floored {
    state.floor
  } else {
    @base.null()
  }
}

///|
pub fn CappedFlooredYoYInflationCoupon::floor(
  self : CappedFlooredYoYInflationCoupon,
) -> Double {
  let state = self.capped_base
  if state.yoy_coupon.gearing > 0.0 && state.is_floored {
    state.floor
  } else if state.yoy_coupon.gearing < 0.0 && state.is_capped {
    state.cap
  } else {
    @base.null()
  }
}

///|
pub fn CappedFlooredYoYInflationCoupon::effectiveCap(
  self : CappedFlooredYoYInflationCoupon,
) -> Double {
  (self.capped_base.cap - self.capped_base.yoy_coupon.spread) /
  self.capped_base.yoy_coupon.gearing
}

///|
pub fn CappedFlooredYoYInflationCoupon::effectiveFloor(
  self : CappedFlooredYoYInflationCoupon,
) -> Double {
  (self.capped_base.floor - self.capped_base.yoy_coupon.spread) /
  self.capped_base.yoy_coupon.gearing
}

///|
pub fn CappedFlooredYoYInflationCoupon::isCapped(
  self : CappedFlooredYoYInflationCoupon,
) -> Bool {
  self.capped_base.is_capped
}

///|
pub fn CappedFlooredYoYInflationCoupon::isFloored(
  self : CappedFlooredYoYInflationCoupon,
) -> Bool {
  self.capped_base.is_floored
}

///|
pub fn CappedFlooredYoYInflationCoupon::underlyingRate(
  self : CappedFlooredYoYInflationCoupon,
) -> Double raise @base.QlError {
  match self.capped_base.underlying {
    Some(underlying) => InflationCoupon::rate(underlying)
    None => inflation_coupon_swaplet_rate(self)
  }
}

///|
pub fn CappedFlooredYoYInflationCoupon::rate(
  self : CappedFlooredYoYInflationCoupon,
) -> Double raise @base.QlError {
  let state = self.capped_base
  let swaplet_rate = self.underlyingRate()
  let pricer = match state.underlying {
    Some(underlying) => InflationCoupon::pricer(underlying)
    None => InflationCoupon::pricer(self)
  }
  if state.is_floored || state.is_capped {
    @base.ql_require(pricer is Some(_), "pricer not set")
  }
  let floorlet = if state.is_floored {
    match pricer {
      Some(value) => value.floorletRate(self.effectiveFloor())
      None => 0.0
    }
  } else {
    0.0
  }
  let caplet = if state.is_capped {
    match pricer {
      Some(value) => value.capletRate(self.effectiveCap())
      None => 0.0
    }
  } else {
    0.0
  }
  swaplet_rate + floorlet - caplet
}

///|
pub fn CappedFlooredYoYInflationCoupon::setPricer(
  self : CappedFlooredYoYInflationCoupon,
  pricer : &YoYInflationCouponPricer,
) -> Unit raise @base.QlError {
  InflationCoupon::setPricer(self, pricer)
  if self.capped_base.underlying is Some(underlying) {
    InflationCoupon::setPricer(underlying, pricer)
  }
}

///|
pub fn CappedFlooredYoYInflationCoupon::update(
  self : CappedFlooredYoYInflationCoupon,
) -> Unit {
  let was_calculated = @observe.LazyObjectBehavior::is_calculated(self)
  @observe.Observable::node(self).touch()
  if was_calculated {
    @observe.LazyObjectBehavior::base(self).set_calculated(true)
  }
}

///|
pub fn CappedFlooredYoYInflationCoupon::accept(
  self : CappedFlooredYoYInflationCoupon,
  visitor : @observe.Visitor[CappedFlooredYoYInflationCoupon],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl YoYInflationCoupon for CappedFlooredYoYInflationCoupon with fn yoy_coupon_base(
  self,
) {
  self.capped_base.yoy_coupon
}

///|
pub impl InflationCoupon for CappedFlooredYoYInflationCoupon with fn inflation_base(
  self,
) {
  self.capped_base.yoy_coupon.inflation
}

///|
pub impl InflationCoupon for CappedFlooredYoYInflationCoupon with fn checkPricer(
  self,
  pricer,
) {
  InflationCouponPricer::supports_yoy(pricer)
}

///|
pub impl InflationCoupon for CappedFlooredYoYInflationCoupon with fn as_yoy_coupon(
  self,
) {
  Some(self)
}

///|
pub impl InflationCoupon for CappedFlooredYoYInflationCoupon with fn indexFixing(
  self,
) raise @base.QlError {
  YoYInflationCoupon::lagged_yoy_fixing(self)
}

///|
pub impl InflationCoupon for CappedFlooredYoYInflationCoupon with fn rate(self) raise @base.QlError {
  self.rate()
}

///|
pub impl YoYInflationCoupon for CappedFlooredYoYInflationCoupon with fn gearing(
  self,
) {
  self.capped_base.yoy_coupon.gearing
}

///|
pub impl YoYInflationCoupon for CappedFlooredYoYInflationCoupon with fn spread(
  self,
) {
  self.capped_base.yoy_coupon.spread
}

///|
pub impl YoYInflationCoupon for CappedFlooredYoYInflationCoupon with fn yoyIndex(
  self,
) {
  self.capped_base.yoy_coupon.yoy_index
}

///|
pub impl YoYInflationCoupon for CappedFlooredYoYInflationCoupon with fn interpolation(
  self,
) {
  self.capped_base.yoy_coupon.interpolation
}

///|
pub impl YoYInflationCoupon for CappedFlooredYoYInflationCoupon with fn adjustedFixing(
  self,
) raise @base.QlError {
  (
    CappedFlooredYoYInflationCoupon::rate(self) -
    YoYInflationCoupon::spread(self)
  ) /
  YoYInflationCoupon::gearing(self)
}

///|
pub impl @core.Coupon for CappedFlooredYoYInflationCoupon with fn coupon_base(
  self,
) {
  @core.Coupon::coupon_base(self.capped_base.yoy_coupon)
}

///|
pub impl @core.Coupon for CappedFlooredYoYInflationCoupon with fn day_counter(
  self,
) {
  InflationCoupon::dayCounter(self)
}

///|
pub impl @core.Coupon for CappedFlooredYoYInflationCoupon with fn accrued_amount(
  self,
  date,
) raise @base.QlError {
  InflationCoupon::accruedAmount(self, date)
}

///|
pub impl @core.Coupon for CappedFlooredYoYInflationCoupon with fn rate(self) raise @base.QlError {
  CappedFlooredYoYInflationCoupon::rate(self)
}

///|
pub impl @observe.Observable for CappedFlooredYoYInflationCoupon with fn node(
  self,
) {
  @observe.Observable::node(self.capped_base.yoy_coupon)
}

///|
pub impl @observe.Event for CappedFlooredYoYInflationCoupon with fn date(self) {
  @core.Coupon::date(self.capped_base.yoy_coupon)
}

///|
pub impl @observe.Event for CappedFlooredYoYInflationCoupon with fn has_occurred(
  self,
  ref_date~ : @time.Date = @base.null(),
  include_ref_date~ : Bool? = None,
) raise @base.QlError {
  @core.CashFlow::has_occurred(self, ref_date~, include_ref_date~)
}

///|
pub impl @observe.LazyObjectBehavior for CappedFlooredYoYInflationCoupon with fn base(
  self,
) {
  @observe.LazyObjectBehavior::base(self.capped_base.yoy_coupon)
}

///|
pub impl @observe.LazyObjectBehavior for CappedFlooredYoYInflationCoupon with fn perform_calculations(
  self,
) raise {
  InflationCoupon::performCalculations(self)
}

///|
pub impl @observe.LazyObjectBehavior for CappedFlooredYoYInflationCoupon with fn update(
  self,
) {
  CappedFlooredYoYInflationCoupon::update(self)
}

///|
pub impl @core.CashFlow for CappedFlooredYoYInflationCoupon with fn cashflow_base(
  self,
) {
  @core.CashFlow::cashflow_base(self.capped_base.yoy_coupon)
}

///|
pub impl @core.CashFlow for CappedFlooredYoYInflationCoupon with fn amount(self) raise @base.QlError {
  CappedFlooredYoYInflationCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for CappedFlooredYoYInflationCoupon with fn as_coupon(
  self,
) {
  Some(self)
}

///|
pub impl @core.CashFlow for CappedFlooredYoYInflationCoupon with fn publish_self(
  self,
) {
  publish_inflation_coupon(self)
}

///|
pub impl InflationCoupon for CappedFlooredYoYInflationCoupon with fn index(self) {
  InflationCoupon::index(self.capped_base.yoy_coupon)
}

///|
pub impl InflationCoupon for CappedFlooredYoYInflationCoupon with fn observationLag(
  self,
) {
  InflationCoupon::observationLag(self.capped_base.yoy_coupon)
}

///|
pub impl InflationCoupon for CappedFlooredYoYInflationCoupon with fn fixingDays(
  self,
) {
  InflationCoupon::fixingDays(self.capped_base.yoy_coupon)
}

///|
pub impl InflationCoupon for CappedFlooredYoYInflationCoupon with fn fixingDate(
  self,
) raise @base.QlError {
  InflationCoupon::fixingDate(self.capped_base.yoy_coupon)
}

///|
pub impl InflationCoupon for CappedFlooredYoYInflationCoupon with fn dayCounter(
  self,
) {
  InflationCoupon::dayCounter(self.capped_base.yoy_coupon)
}

///|
pub impl InflationCoupon for CappedFlooredYoYInflationCoupon with fn price(
  self,
  discounting_curve,
) raise @base.QlError {
  @core.CashFlow::amount(self) *
  discounting_curve.get().discount(@core.Coupon::date(self))
}

///|
pub impl InflationCoupon for CappedFlooredYoYInflationCoupon with fn accruedAmount(
  self,
  date,
) raise @base.QlError {
  let coupon = self.capped_base.yoy_coupon
  if date <= coupon.inflation.coupon.accrual_start_date ||
    date > coupon.inflation.coupon.payment_date {
    0.0
  } else {
    @core.Coupon::nominal(coupon) *
    CappedFlooredYoYInflationCoupon::rate(self) *
    @core.Coupon::accrued_period(coupon, date)
  }
}

///|
pub impl InflationCoupon for CappedFlooredYoYInflationCoupon with fn update(
  self,
) {
  self.update()
}
