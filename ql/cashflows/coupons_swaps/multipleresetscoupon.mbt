// Ported from QuantLib v1.44 ql/cashflows/multipleresetscoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/multipleresetscoupon.cpp.
// Original copyright notices retained below.

///|
pub struct MultipleResetsCouponBase {
  floating : FloatingRateCouponBase
  fixing_dates_ : Array[@time.Date]
  value_dates_ : Array[@time.Date]
  dt_ : Array[Double]
  rate_spread_ : Double
}

///|
pub(open) trait MultipleResetsCoupon: FloatingRateCoupon {
  fn multiple_resets_base(Self) -> MultipleResetsCouponBase
  fn fixingDates(Self) -> Array[@time.Date] = _
  fn dt(Self) -> Array[Double] = _
  fn valueDates(Self) -> Array[@time.Date] = _
  fn rateSpread(Self) -> Double = _
  fn fixingDate(Self) -> @time.Date raise @base.QlError = _
}

///|
pub fn MultipleResetsCouponBase::new(
  payment_date : @time.Date,
  nominal : Double,
  reset_schedule : @schedules.Schedule,
  fixing_days : Int32,
  index : @indexes.IborIndex,
  gearing~ : Double = 1.0,
  coupon_spread~ : Double = 0.0,
  rate_spread~ : Double = 0.0,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  day_counter~ : @time.DayCounter = @time.DayCounter::new(),
  ex_coupon_date~ : @time.Date = @base.null(),
) -> MultipleResetsCouponBase raise @base.QlError {
  @base.ql_require(!reset_schedule.empty(), "empty reset schedule")
  let value_dates = reset_schedule.dates()
  let period_count = value_dates.length() - 1
  let day_counter = @indexes.InterestRateIndex::day_counter(index)
  let fixing_calendar = @indexes.InterestRateIndex::fixing_calendar(index)
  let fixing_dates = Array::makei(period_count, i => {
    if fixing_days == 0 {
      value_dates[i]
    } else {
      fixing_calendar.advance(value_dates[i], -fixing_days, @time.Days)
    }
  })
  let dt = Array::makei(period_count, i => {
    day_counter.year_fraction(value_dates[i], value_dates[i + 1])
  })
  let floating = FloatingRateCouponBase::new(
    payment_date,
    nominal,
    value_dates[0],
    value_dates[period_count],
    fixing_days,
    index,
    gearing~,
    spread=coupon_spread,
    reference_period_start~,
    reference_period_end~,
    day_counter=if day_counter.empty() {
      @indexes.InterestRateIndex::day_counter(index)
    } else {
      day_counter
    },
    ex_coupon_date~,
  )
  {
    floating,
    fixing_dates_: fixing_dates,
    value_dates_: value_dates,
    dt_: dt,
    rate_spread_: rate_spread,
  }
}

///|
pub impl FloatingRateCoupon for MultipleResetsCouponBase with fn floating_rate_base(
  self,
) {
  self.floating
}

///|
pub impl MultipleResetsCoupon for MultipleResetsCouponBase with fn multiple_resets_base(
  self,
) {
  self
}

///|
impl MultipleResetsCoupon with fn fixingDates(self) {
  MultipleResetsCoupon::multiple_resets_base(self).fixing_dates_.copy()
}

///|
impl MultipleResetsCoupon with fn dt(self) {
  MultipleResetsCoupon::multiple_resets_base(self).dt_.copy()
}

///|
impl MultipleResetsCoupon with fn valueDates(self) {
  MultipleResetsCoupon::multiple_resets_base(self).value_dates_.copy()
}

///|
impl MultipleResetsCoupon with fn rateSpread(self) {
  MultipleResetsCoupon::multiple_resets_base(self).rate_spread_
}

///|
impl MultipleResetsCoupon with fn fixingDate(self) raise @base.QlError {
  let dates = MultipleResetsCoupon::multiple_resets_base(self).fixing_dates_
  dates[dates.length() - 1]
}

///|
pub impl FloatingRateCoupon for MultipleResetsCouponBase with fn fixingDate(
  self,
) raise @base.QlError {
  MultipleResetsCoupon::fixingDate(self)
}

///|
pub impl FloatingRateCoupon for MultipleResetsCouponBase with fn indexFixing(
  self,
) raise @base.QlError {
  let index = MultipleResetsCoupon::multiple_resets_base(self).floating.index
  @curvebase.Index::fixing(index, FloatingRateCoupon::fixingDate(self))
}

///|
let multiple_resets_coupon_slot : Ref[MultipleResetsCouponBase?] = Ref(None)

///|
pub fn as_multiple_resets_coupon(
  cashflow : &@core.CashFlow,
) -> MultipleResetsCouponBase? {
  multiple_resets_coupon_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let result = multiple_resets_coupon_slot.val
  multiple_resets_coupon_slot.val = None
  result
}

///|
pub impl @core.Coupon for MultipleResetsCouponBase with fn coupon_base(self) {
  self.floating.coupon
}

///|
pub impl @core.Coupon for MultipleResetsCouponBase with fn day_counter(self) {
  self.floating.day_counter
}

///|
pub impl @core.Coupon for MultipleResetsCouponBase with fn rate(self) raise @base.QlError {
  FloatingRateCoupon::rate(self)
}

///|
pub impl @core.Coupon for MultipleResetsCouponBase with fn accrued_amount(
  self,
  date,
) raise @base.QlError {
  FloatingRateCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for MultipleResetsCouponBase with fn cashflow_base(self) {
  self.floating.coupon.cashflow
}

///|
pub impl @core.CashFlow for MultipleResetsCouponBase with fn amount(self) raise @base.QlError {
  FloatingRateCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for MultipleResetsCouponBase with fn as_coupon(self) {
  Some(self)
}

///|
pub impl @core.CashFlow for MultipleResetsCouponBase with fn publish_self(self) {
  publish_floating_rate_coupon(self)
  multiple_resets_coupon_slot.val = Some(self)
}

///|
pub impl @observe.Observable for MultipleResetsCouponBase with fn node(self) {
  self.floating.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for MultipleResetsCouponBase with fn date(self) {
  self.floating.coupon.payment_date
}

///|
pub impl @observe.LazyObjectBehavior for MultipleResetsCouponBase with fn base(
  self,
) {
  self.floating.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for MultipleResetsCouponBase with fn perform_calculations(
  self,
) raise {
  FloatingRateCoupon::performCalculations(self)
}

///|
pub struct MultipleResetsPricerBase {
  mut coupon : MultipleResetsCouponBase?
  mut sub_period_fixings : Array[Double]
  mut discount : Double
  node : @observe.Node
}

///|
pub(open) trait MultipleResetsPricer: FloatingRateCouponPricer {
  fn multiple_resets_pricer_base(Self) -> MultipleResetsPricerBase
}

///|
pub fn MultipleResetsPricerBase::new() -> MultipleResetsPricerBase {
  {
    coupon: None,
    sub_period_fixings: [],
    discount: @base.null(),
    node: @observe.Node::new(),
  }
}

///|
pub impl @observe.Observable for MultipleResetsPricerBase with fn node(self) {
  self.node
}

///|
pub fn MultipleResetsPricerBase::initialize(
  self : MultipleResetsPricerBase,
  coupon : &FloatingRateCoupon,
) -> Unit raise @base.QlError {
  let resets = match as_multiple_resets_coupon(coupon) {
    Some(value) => value
    None => @base.ql_fail("sub-periods coupon required")
  }
  let index = resets.floating.index
  let fixings : Array[Double] = []
  for fixing_date in resets.fixing_dates_ {
    fixings.push(
      @curvebase.Index::fixing(index, fixing_date) + resets.rate_spread_,
    )
  }
  self.sub_period_fixings = fixings
  self.coupon = Some(resets)
}

///|
pub struct AveragingMultipleResetsPricer {
  base : MultipleResetsPricerBase
}

///|
pub fn AveragingMultipleResetsPricer::new() -> AveragingMultipleResetsPricer {
  { base: MultipleResetsPricerBase::new(), }
}

///|
pub impl @observe.Observable for AveragingMultipleResetsPricer with fn node(
  self,
) {
  self.base.node
}

///|
pub impl MultipleResetsPricer for AveragingMultipleResetsPricer with fn multiple_resets_pricer_base(
  self,
) {
  self.base
}

///|
pub impl FloatingRateCouponPricer for AveragingMultipleResetsPricer with fn as_multiple_resets_pricer(
  self,
) {
  Some(self)
}

///|
pub impl FloatingRateCouponPricer for AveragingMultipleResetsPricer with fn update(
  self,
) {
  self.base.node.touch()
}

///|
pub impl FloatingRateCouponPricer for AveragingMultipleResetsPricer with fn swapletPrice(
  self,
) raise @base.QlError {
  @base.ql_fail("MultipleResetsPricer::swapletPrice not implemented")
}

///|
pub impl FloatingRateCouponPricer for AveragingMultipleResetsPricer with fn capletPrice(
  self,
  _,
) raise @base.QlError {
  @base.ql_fail("MultipleResetsPricer::capletPrice not implemented")
}

///|
pub impl FloatingRateCouponPricer for AveragingMultipleResetsPricer with fn capletRate(
  self,
  _,
) raise @base.QlError {
  @base.ql_fail("MultipleResetsPricer::capletRate not implemented")
}

///|
pub impl FloatingRateCouponPricer for AveragingMultipleResetsPricer with fn floorletPrice(
  self,
  _,
) raise @base.QlError {
  @base.ql_fail("MultipleResetsPricer::floorletPrice not implemented")
}

///|
pub impl FloatingRateCouponPricer for AveragingMultipleResetsPricer with fn floorletRate(
  self,
  _,
) raise @base.QlError {
  @base.ql_fail("MultipleResetsPricer::floorletRate not implemented")
}

///|
pub impl FloatingRateCouponPricer for AveragingMultipleResetsPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  MultipleResetsPricerBase::initialize(self.base, coupon)
}

///|
pub impl FloatingRateCouponPricer for AveragingMultipleResetsPricer with fn swapletRate(
  self,
) raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let mut aggregate = 0.0
  for i in 0..<self.base.sub_period_fixings.length() {
    aggregate += self.base.sub_period_fixings[i] * coupon.dt_[i]
  }
  coupon.floating.gearing * aggregate / @core.Coupon::accrual_period(coupon) +
  coupon.floating.spread
}

///|
pub struct CompoundingMultipleResetsPricer {
  base : MultipleResetsPricerBase
}

///|
pub fn CompoundingMultipleResetsPricer::new() -> CompoundingMultipleResetsPricer {
  { base: MultipleResetsPricerBase::new(), }
}

///|
pub impl @observe.Observable for CompoundingMultipleResetsPricer with fn node(
  self,
) {
  self.base.node
}

///|
pub impl MultipleResetsPricer for CompoundingMultipleResetsPricer with fn multiple_resets_pricer_base(
  self,
) {
  self.base
}

///|
pub impl FloatingRateCouponPricer for CompoundingMultipleResetsPricer with fn as_multiple_resets_pricer(
  self,
) {
  Some(self)
}

///|
pub impl FloatingRateCouponPricer for CompoundingMultipleResetsPricer with fn update(
  self,
) {
  self.base.node.touch()
}

///|
pub impl FloatingRateCouponPricer for CompoundingMultipleResetsPricer with fn swapletPrice(
  self,
) raise @base.QlError {
  @base.ql_fail("MultipleResetsPricer::swapletPrice not implemented")
}

///|
pub impl FloatingRateCouponPricer for CompoundingMultipleResetsPricer with fn capletPrice(
  self,
  _,
) raise @base.QlError {
  @base.ql_fail("MultipleResetsPricer::capletPrice not implemented")
}

///|
pub impl FloatingRateCouponPricer for CompoundingMultipleResetsPricer with fn capletRate(
  self,
  _,
) raise @base.QlError {
  @base.ql_fail("MultipleResetsPricer::capletRate not implemented")
}

///|
pub impl FloatingRateCouponPricer for CompoundingMultipleResetsPricer with fn floorletPrice(
  self,
  _,
) raise @base.QlError {
  @base.ql_fail("MultipleResetsPricer::floorletPrice not implemented")
}

///|
pub impl FloatingRateCouponPricer for CompoundingMultipleResetsPricer with fn floorletRate(
  self,
  _,
) raise @base.QlError {
  @base.ql_fail("MultipleResetsPricer::floorletRate not implemented")
}

///|
pub impl FloatingRateCouponPricer for CompoundingMultipleResetsPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  MultipleResetsPricerBase::initialize(self.base, coupon)
}

///|
pub impl FloatingRateCouponPricer for CompoundingMultipleResetsPricer with fn swapletRate(
  self,
) raise @base.QlError {
  let coupon = match self.base.coupon {
    Some(value) => value
    None => @base.ql_fail("pricer not initialized")
  }
  let mut factor = 1.0
  for i in 0..<self.base.sub_period_fixings.length() {
    factor *= 1.0 + self.base.sub_period_fixings[i] * coupon.dt_[i]
  }
  coupon.floating.gearing *
  (factor - 1.0) /
  @core.Coupon::accrual_period(coupon) +
  coupon.floating.spread
}

///|
pub struct MultipleResetsLeg {
  schedule : @schedules.Schedule
  index : @indexes.IborIndex
  resets_per_coupon : Int32
  mut notionals : Array[Double]
  mut payment_day_counter : @time.DayCounter
  mut payment_adjustment : @time.BusinessDayConvention
  mut payment_calendar : @time.Calendar
  mut payment_lag : Int32
  mut fixing_days : Array[Int32]
  mut gearings : Array[Double]
  mut coupon_spreads : Array[Double]
  mut rate_spreads : Array[Double]
  mut averaging_method : @core.RateAveraging
  mut ex_coupon_period : @time.Period
  mut ex_coupon_calendar : @time.Calendar
  mut ex_coupon_adjustment : @time.BusinessDayConvention
  mut ex_coupon_end_of_month : Bool
}

///|
pub fn MultipleResetsLeg::new(
  schedule : @schedules.Schedule,
  index : @indexes.IborIndex,
  resets_per_coupon : Int32,
) -> MultipleResetsLeg raise @base.QlError {
  @base.ql_require(!schedule.empty(), "empty schedule provided")
  @base.ql_require(resets_per_coupon > 0, "resets per coupon must be positive")
  @base.ql_require(
    (schedule.size() - 1) % resets_per_coupon == 0,
    "number of resets per coupon does not divide exactly number of periods in schedule",
  )
  {
    schedule,
    index,
    resets_per_coupon,
    notionals: [],
    payment_day_counter: @time.DayCounter::new(),
    payment_adjustment: @time.Following,
    payment_calendar: schedule.calendar(),
    payment_lag: 0,
    fixing_days: [],
    gearings: [],
    coupon_spreads: [],
    rate_spreads: [],
    averaging_method: @core.RateAveraging::Compound,
    ex_coupon_period: @time.Period::new(0, @time.Days),
    ex_coupon_calendar: @time.Calendar::new(),
    ex_coupon_adjustment: @time.Unadjusted,
    ex_coupon_end_of_month: false,
  }
}

///|
pub fn MultipleResetsLeg::with_notionals(
  self : MultipleResetsLeg,
  values : Array[Double],
) -> MultipleResetsLeg {
  self.notionals = values.copy()
  self
}

///|
pub fn MultipleResetsLeg::with_notional(
  self : MultipleResetsLeg,
  value : Double,
) -> MultipleResetsLeg {
  self.notionals = [value]
  self
}

///|
pub fn MultipleResetsLeg::with_payment_day_counter(
  self : MultipleResetsLeg,
  value : @time.DayCounter,
) -> MultipleResetsLeg {
  self.payment_day_counter = value
  self
}

///|
pub fn MultipleResetsLeg::with_payment_adjustment(
  self : MultipleResetsLeg,
  value : @time.BusinessDayConvention,
) -> MultipleResetsLeg {
  self.payment_adjustment = value
  self
}

///|
pub fn MultipleResetsLeg::with_payment_calendar(
  self : MultipleResetsLeg,
  value : @time.Calendar,
) -> MultipleResetsLeg {
  self.payment_calendar = value
  self
}

///|
pub fn MultipleResetsLeg::with_payment_lag(
  self : MultipleResetsLeg,
  value : Int32,
) -> MultipleResetsLeg {
  self.payment_lag = value
  self
}

///|
pub fn MultipleResetsLeg::with_fixing_days(
  self : MultipleResetsLeg,
  values : Array[Int32],
) -> MultipleResetsLeg {
  self.fixing_days = values.copy()
  self
}

///|
pub fn MultipleResetsLeg::with_gearing(
  self : MultipleResetsLeg,
  value : Double,
) -> MultipleResetsLeg {
  self.gearings = [value]
  self
}

///|
pub fn MultipleResetsLeg::with_gearings(
  self : MultipleResetsLeg,
  values : Array[Double],
) -> MultipleResetsLeg {
  self.gearings = values.copy()
  self
}

///|
pub fn MultipleResetsLeg::with_coupon_spread(
  self : MultipleResetsLeg,
  value : Double,
) -> MultipleResetsLeg {
  self.coupon_spreads = [value]
  self
}

///|
pub fn MultipleResetsLeg::with_coupon_spreads(
  self : MultipleResetsLeg,
  values : Array[Double],
) -> MultipleResetsLeg {
  self.coupon_spreads = values.copy()
  self
}

///|
pub fn MultipleResetsLeg::with_rate_spread(
  self : MultipleResetsLeg,
  value : Double,
) -> MultipleResetsLeg {
  self.rate_spreads = [value]
  self
}

///|
pub fn MultipleResetsLeg::with_rate_spreads(
  self : MultipleResetsLeg,
  values : Array[Double],
) -> MultipleResetsLeg {
  self.rate_spreads = values.copy()
  self
}

///|
pub fn MultipleResetsLeg::with_averaging_method(
  self : MultipleResetsLeg,
  value : @core.RateAveraging,
) -> MultipleResetsLeg {
  self.averaging_method = value
  self
}

///|
pub fn MultipleResetsLeg::with_ex_coupon_period(
  self : MultipleResetsLeg,
  period : @time.Period,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month~ : Bool = false,
) -> MultipleResetsLeg {
  self.ex_coupon_period = period.copy()
  self.ex_coupon_calendar = calendar
  self.ex_coupon_adjustment = convention
  self.ex_coupon_end_of_month = end_of_month
  self
}

///|
pub fn MultipleResetsLeg::build(
  self : MultipleResetsLeg,
) -> Array[&@core.CashFlow] raise @base.QlError {
  let reset_count = self.resets_per_coupon
  let period_count = self.schedule.size() - 1
  let coupon_count = period_count / reset_count
  @base.ql_require(self.notionals.length() > 0, "no notional given")
  @base.ql_require(
    self.notionals.length() <= coupon_count,
    "too many notionals",
  )
  @base.ql_require(
    self.fixing_days.length() <= coupon_count,
    "too many fixing days",
  )
  @base.ql_require(self.gearings.length() <= coupon_count, "too many gearings")
  @base.ql_require(
    self.coupon_spreads.length() <= coupon_count,
    "too many coupon spreads",
  )
  @base.ql_require(
    self.rate_spreads.length() <= coupon_count,
    "too many rate spreads",
  )
  let leg : Array[&@core.CashFlow] = []
  for coupon_index in 0..<coupon_count {
    let first_period = coupon_index * reset_count
    let last_period = first_period + reset_count
    let reset_dates = self.schedule.dates()[first_period:last_period + 1]
    let reset_schedule = @schedules.Schedule::from_dates(
      reset_dates,
      calendar=self.schedule.calendar(),
      convention=@time.Unadjusted,
    )
    let nominal = @base.get(
      self.notionals,
      coupon_index,
      self.notionals[self.notionals.length() - 1],
    )
    let payment_calendar = if self.payment_calendar.empty() {
      self.schedule.calendar()
    } else {
      self.payment_calendar
    }
    let payment_date = payment_calendar.advance(
      reset_schedule.back(),
      self.payment_lag,
      @time.Days,
      convention=self.payment_adjustment,
    )
    let ex_coupon_date = if self.ex_coupon_period.equal_checked(
        @time.Period::new(0, @time.Days),
      ) {
      @base.null()
    } else {
      let ex_calendar = if self.ex_coupon_calendar.empty() {
        payment_calendar
      } else {
        self.ex_coupon_calendar
      }
      ex_calendar.advance_period(
        payment_date,
        -self.ex_coupon_period,
        convention=self.ex_coupon_adjustment,
        end_of_month=self.ex_coupon_end_of_month,
      )
    }
    let fixing_days = @base.get(
      self.fixing_days,
      coupon_index,
      @indexes.InterestRateIndex::fixing_days(self.index),
    )
    let gearing = @base.get(self.gearings, coupon_index, 1.0)
    let coupon_spread = @base.get(self.coupon_spreads, coupon_index, 0.0)
    let rate_spread = @base.get(self.rate_spreads, coupon_index, 0.0)
    let mut ex_coupon_date = @base.null()
    if !self.ex_coupon_period.equal_checked(@time.Period::new(0, @time.Days)) {
      ex_coupon_date = self.ex_coupon_calendar.advance_period(
        payment_date,
        -self.ex_coupon_period,
        convention=self.ex_coupon_adjustment,
        end_of_month=self.ex_coupon_end_of_month,
      )
    }
    let coupon = MultipleResetsCouponBase::new(
      payment_date,
      nominal,
      reset_schedule,
      fixing_days,
      self.index,
      gearing~,
      coupon_spread~,
      rate_spread~,
      day_counter=self.payment_day_counter,
      ex_coupon_date~,
    )
    match self.averaging_method {
      @core.RateAveraging::Simple =>
        FloatingRateCoupon::setPricer(
          coupon,
          AveragingMultipleResetsPricer::new(),
        )
      @core.RateAveraging::Compound =>
        FloatingRateCoupon::setPricer(
          coupon,
          CompoundingMultipleResetsPricer::new(),
        )
    }
    leg.push(coupon)
  }
  leg
}
