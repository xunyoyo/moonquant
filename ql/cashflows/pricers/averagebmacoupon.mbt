// Ported from QuantLib v1.44 ql/cashflows/averagebmacoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/averagebmacoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Roland Lichters
// Copyright (C) 2007 StatPro Italia srl

///|
let average_bma_coupon_slot : Ref[AverageBMACoupon?] = Ref(None)

///|
pub fn as_average_bma_coupon(cashflow : &@core.CashFlow) -> AverageBMACoupon? {
  average_bma_coupon_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let result = average_bma_coupon_slot.val
  average_bma_coupon_slot.val = None
  result
}

///|
pub struct AverageBMACoupon {
  floating : @coupons_swaps.FloatingRateCouponBase
  fixing_schedule : @schedules.Schedule
}

///|
pub fn AverageBMACoupon::new(
  payment_date : @time.Date,
  nominal : Double,
  start_date : @time.Date,
  end_date : @time.Date,
  index : @indexes.BMAIndex,
  gearing~ : Double = 1.0,
  spread~ : Double = 0.0,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  day_counter~ : @time.DayCounter = @time.DayCounter::new(),
) -> AverageBMACoupon raise @base.QlError {
  let index_ref : &@indexes.InterestRateIndex = index
  let floating = @coupons_swaps.FloatingRateCouponBase::new(
    payment_date,
    nominal,
    start_date,
    end_date,
    @indexes.InterestRateIndex::fixing_days(index),
    index_ref,
    gearing~,
    spread~,
    reference_period_start~,
    reference_period_end~,
    day_counter~,
  )
  let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
  let fixing_days = @indexes.InterestRateIndex::fixing_days(index)
  let fixing_start = calendar.advance(
    start_date,
    -fixing_days,
    @time.Days,
    convention=@time.Preceding,
  )
  let fixing_start = previous_valid_fixing_date(fixing_start, start_date, index)
  let fixing_schedule = index.fixing_schedule(fixing_start, end_date)
  let coupon = { floating, fixing_schedule, }
  let pricer : &@coupons_swaps.FloatingRateCouponPricer = AverageBMACouponPricer::new()
  @coupons_swaps.FloatingRateCoupon::setPricer(coupon, pricer)
  coupon
}

///|
fn previous_valid_fixing_date(
  date : @time.Date,
  start_date : @time.Date,
  index : @indexes.BMAIndex,
) -> @time.Date raise @base.QlError {
  let mut fixing_date = date
  while !index.is_valid_fixing_date(fixing_date) &&
        fixing_date > @time.Date::min_date() {
    fixing_date = fixing_date.sub_days(1)
  }
  while @indexes.InterestRateIndex::value_date(index, fixing_date) > start_date &&
        fixing_date > @time.Date::min_date() {
    fixing_date = fixing_date.sub_days(1)
    while !index.is_valid_fixing_date(fixing_date) &&
          fixing_date > @time.Date::min_date() {
      fixing_date = fixing_date.sub_days(1)
    }
  }
  fixing_date
}

///|
pub fn AverageBMACoupon::fixingDate(
  _self : AverageBMACoupon,
) -> @time.Date raise @base.QlError {
  @base.ql_fail("no single fixing date for average-BMA coupon")
}

///|
pub fn AverageBMACoupon::fixingDates(
  self : AverageBMACoupon,
) -> Array[@time.Date] {
  self.fixing_schedule.dates()
}

///|
pub fn AverageBMACoupon::indexFixing(
  _self : AverageBMACoupon,
) -> Double raise @base.QlError {
  @base.ql_fail("no single fixing for average-BMA coupon")
}

///|
pub fn AverageBMACoupon::indexFixings(
  self : AverageBMACoupon,
) -> Array[Double] raise @base.QlError {
  let dates = self.fixing_schedule.dates()
  dates.map(date => {
    @indexes.InterestRateIndex::fixing(self.floating.index, date)
  })
}

///|
pub fn AverageBMACoupon::convexityAdjustment(
  _self : AverageBMACoupon,
) -> Double raise @base.QlError {
  @base.ql_fail("not defined for average-BMA coupon")
}

///|
pub fn AverageBMACoupon::accept(
  self : AverageBMACoupon,
  visitor : @observe.Visitor[AverageBMACoupon],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for AverageBMACoupon with fn floating_rate_base(
  self,
) {
  self.floating
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for AverageBMACoupon with fn fixingDate(
  self,
) raise @base.QlError {
  self.fixingDate()
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for AverageBMACoupon with fn indexFixing(
  self,
) raise @base.QlError {
  self.indexFixing()
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for AverageBMACoupon with fn convexityAdjustment(
  self,
) raise @base.QlError {
  self.convexityAdjustment()
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for AverageBMACoupon with fn setPricer(
  self,
  pricer,
) raise @base.QlError {
  @coupons_swaps.FloatingRateCoupon::setPricer(self.floating, pricer)
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for AverageBMACoupon with fn accept(
  self,
  visitor,
) raise {
  (visitor.visit)(self)
}

///|
pub impl @core.Coupon for AverageBMACoupon with fn coupon_base(self) {
  self.floating.coupon
}

///|
pub impl @core.Coupon for AverageBMACoupon with fn day_counter(self) {
  self.floating.day_counter
}

///|
pub impl @core.Coupon for AverageBMACoupon with fn rate(self) raise @base.QlError {
  @coupons_swaps.FloatingRateCoupon::rate(self)
}

///|
pub impl @core.Coupon for AverageBMACoupon with fn accrued_amount(self, date) raise @base.QlError {
  @coupons_swaps.FloatingRateCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for AverageBMACoupon with fn cashflow_base(self) {
  self.floating.coupon.cashflow
}

///|
pub impl @core.CashFlow for AverageBMACoupon with fn amount(self) raise @base.QlError {
  @coupons_swaps.FloatingRateCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for AverageBMACoupon with fn as_coupon(self) {
  Some(self)
}

///|
pub impl @core.CashFlow for AverageBMACoupon with fn publish_self(self) {
  @coupons_swaps.publish_floating_rate_coupon(self)
  average_bma_coupon_slot.val = Some(self)
}

///|
pub impl @observe.Observable for AverageBMACoupon with fn node(self) {
  @observe.Observable::node(self.floating)
}

///|
pub impl @observe.Event for AverageBMACoupon with fn date(self) {
  @observe.Event::date(self.floating)
}

///|
pub impl @observe.LazyObjectBehavior for AverageBMACoupon with fn base(self) {
  @observe.LazyObjectBehavior::base(self.floating)
}

///|
pub impl @observe.LazyObjectBehavior for AverageBMACoupon with fn perform_calculations(
  self,
) raise {
  @coupons_swaps.FloatingRateCoupon::performCalculations(self)
}

///|
pub impl @core.CashFlow for AverageBMACoupon with fn perform_calculations(self) raise {
  @coupons_swaps.FloatingRateCoupon::performCalculations(self)
}

///|
struct AverageBMACouponPricer {
  node : @observe.Node
  mut coupon : AverageBMACoupon?
}

///|
fn AverageBMACouponPricer::new() -> AverageBMACouponPricer {
  { node: @observe.Node::new(), coupon: None, }
}

///|
pub impl @observe.Observable for AverageBMACouponPricer with fn node(self) {
  self.node
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AverageBMACouponPricer with fn initialize(
  self,
  coupon : &@coupons_swaps.FloatingRateCoupon,
) raise @base.QlError {
  self.coupon = as_average_bma_coupon(coupon)
  @base.ql_ensure(self.coupon is Some(_), "wrong coupon type")
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AverageBMACouponPricer with fn swapletRate(
  self,
) raise @base.QlError {
  let coupon = match self.coupon {
    Some(value) => value
    None => @base.ql_fail("coupon not initialized")
  }
  let fixing_dates = coupon.fixingDates()
  let index = coupon.floating.index
  let start_date = @core.Coupon::accrual_start_date(coupon)
  let end_date = @core.Coupon::accrual_end_date(coupon)
  let mut d1 = start_date
  let mut average = 0.0
  let mut days = 0
  @base.ql_require(!fixing_dates.is_empty(), "fixing date list empty")
  @base.ql_require(
    @indexes.InterestRateIndex::value_date(index, fixing_dates[0]) <= start_date,
    "first fixing date valid after period start",
  )
  @base.ql_require(
    @indexes.InterestRateIndex::value_date(
      index,
      fixing_dates[fixing_dates.length() - 1],
    ) >=
    end_date,
    "last fixing date valid before period end",
  )
  for i = 0; i < fixing_dates.length() - 1; i = i + 1 {
    let fixing_date = fixing_dates[i]
    let next_fixing_date = fixing_dates[i + 1]
    let value_date = @indexes.InterestRateIndex::value_date(index, fixing_date)
    let next_value_date = @indexes.InterestRateIndex::value_date(
      index, next_fixing_date,
    )
    if fixing_date >= end_date || value_date >= end_date {
      break
    }
    if next_fixing_date < start_date || next_value_date <= start_date {
      continue
    }
    let d2 = if next_value_date < end_date { next_value_date } else { end_date }
    average = average +
      @indexes.InterestRateIndex::fixing(index, fixing_date) *
      d2.days_since(d1).to_double()
    days = days + d2.days_since(d1)
    d1 = d2
  }
  @base.ql_ensure(
    days == end_date.days_since(start_date),
    "averaging days {days} differ from interest days {end_date.days_since(start_date)}",
  )
  let average = average / end_date.days_since(start_date).to_double()
  coupon.floating.gearing * average + coupon.floating.spread
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AverageBMACouponPricer with fn swapletPrice(
  _self,
) raise @base.QlError {
  @base.ql_fail("not available")
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AverageBMACouponPricer with fn capletPrice(
  _self,
  _rate,
) raise @base.QlError {
  @base.ql_fail("not available")
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AverageBMACouponPricer with fn capletRate(
  _self,
  _rate,
) raise @base.QlError {
  @base.ql_fail("not available")
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AverageBMACouponPricer with fn floorletPrice(
  _self,
  _rate,
) raise @base.QlError {
  @base.ql_fail("not available")
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AverageBMACouponPricer with fn floorletRate(
  _self,
  _rate,
) raise @base.QlError {
  @base.ql_fail("not available")
}

///|
pub impl @coupons_swaps.FloatingRateCouponPricer for AverageBMACouponPricer with fn update(
  self,
) {
  self.node.touch()
}

///|
pub struct AverageBMALeg {
  schedule : @schedules.Schedule
  index : @indexes.BMAIndex
  mut notionals : Array[Double]
  mut payment_day_counter : @time.DayCounter
  mut payment_adjustment : @time.BusinessDayConvention
  mut gearings : Array[Double]
  mut spreads : Array[Double]
}

///|
pub fn AverageBMALeg::new(
  schedule : @schedules.Schedule,
  index : @indexes.BMAIndex,
) -> AverageBMALeg {
  {
    schedule,
    index,
    notionals: [],
    payment_day_counter: @time.DayCounter::new(),
    payment_adjustment: @time.Following,
    gearings: [],
    spreads: [],
  }
}

///|
pub fn AverageBMALeg::withNotionals(
  self : AverageBMALeg,
  notional : Double,
) -> AverageBMALeg {
  self.notionals = [notional]
  self
}

///|
pub fn AverageBMALeg::with_notionals(
  self : AverageBMALeg,
  notionals : Array[Double],
) -> AverageBMALeg {
  self.notionals = notionals.copy()
  self
}

///|
pub fn AverageBMALeg::withPaymentDayCounter(
  self : AverageBMALeg,
  day_counter : @time.DayCounter,
) -> AverageBMALeg {
  self.payment_day_counter = day_counter
  self
}

///|
pub fn AverageBMALeg::withPaymentAdjustment(
  self : AverageBMALeg,
  convention : @time.BusinessDayConvention,
) -> AverageBMALeg {
  self.payment_adjustment = convention
  self
}

///|
pub fn AverageBMALeg::withGearings(
  self : AverageBMALeg,
  gearing : Double,
) -> AverageBMALeg {
  self.gearings = [gearing]
  self
}

///|
pub fn AverageBMALeg::with_gearings(
  self : AverageBMALeg,
  gearings : Array[Double],
) -> AverageBMALeg {
  self.gearings = gearings.copy()
  self
}

///|
pub fn AverageBMALeg::withSpreads(
  self : AverageBMALeg,
  spread : Double,
) -> AverageBMALeg {
  self.spreads = [spread]
  self
}

///|
pub fn AverageBMALeg::with_spreads(
  self : AverageBMALeg,
  spreads : Array[Double],
) -> AverageBMALeg {
  self.spreads = spreads.copy()
  self
}

///|
pub fn AverageBMALeg::build(
  self : AverageBMALeg,
) -> @core.Leg raise @base.QlError {
  @base.ql_require(!self.notionals.is_empty(), "no notional given")
  let calendar = self.schedule.calendar()
  let n = self.schedule.size() - 1
  let cashflows : @core.Leg = []
  for i = 0; i < n; i = i + 1 {
    let start = self.schedule.date(i)
    let end = self.schedule.date(i + 1)
    let mut ref_start = start
    let mut ref_end = end
    let payment_date = calendar.adjust(end, convention=self.payment_adjustment)
    if i == 0 &&
      self.schedule.has_is_regular() &&
      !self.schedule.is_regular(i + 1) &&
      self.schedule.has_tenor() {
      let tenor = self.schedule.tenor()
      ref_start = calendar.adjust(
        end.sub_period(tenor),
        convention=self.payment_adjustment,
      )
    }
    if i == n - 1 &&
      self.schedule.has_is_regular() &&
      !self.schedule.is_regular(i + 1) &&
      self.schedule.has_tenor() {
      let tenor = self.schedule.tenor()
      ref_end = calendar.adjust(
        start.add_period(tenor),
        convention=self.payment_adjustment,
      )
    }
    let notional = @base.get(
      self.notionals,
      i,
      self.notionals[self.notionals.length() - 1],
    )
    let gearing = @base.get(self.gearings, i, 1.0)
    let spread = @base.get(self.spreads, i, 0.0)
    let cashflow : &@core.CashFlow = AverageBMACoupon::new(
      payment_date,
      notional,
      start,
      end,
      self.index,
      gearing~,
      spread~,
      reference_period_start=ref_start,
      reference_period_end=ref_end,
      day_counter=self.payment_day_counter,
    )
    cashflows.push(cashflow)
  }
  cashflows
}
