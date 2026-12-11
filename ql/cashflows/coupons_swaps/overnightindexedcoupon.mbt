// Ported from QuantLib v1.44 ql/cashflows/overnightindexedcoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/overnightindexedcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Roland Lichters
// Copyright (C) 2009 Ferdinando Ametrano
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2017 Joseph Jeisman
// Copyright (C) 2017 Fabrice Lecuyer
// Copyright (C) 2025 Paolo D'Elia

///|
pub struct OvernightIndexedCoupon {
  floating : FloatingRateCouponBase
  index : @indexes.OvernightIndex
  value_dates : Array[@time.Date]
  interest_dates : Array[@time.Date]
  fixing_dates : Array[@time.Date]
  fixing_dt : Array[Double]
  averaging_method : @core.RateAveraging
  lockout_days : Int32
  observation_shift : Bool
  compound_spread_daily : Bool
  rate_computation_start_date : @time.Date
  rate_computation_end_date : @time.Date
  rounding_precision : Int32?
}

///|
pub fn OvernightIndexedCoupon::new(
  payment_date : @time.Date,
  nominal : Double,
  start_date : @time.Date,
  end_date : @time.Date,
  index : @indexes.OvernightIndex,
  gearing~ : Double = 1.0,
  spread~ : Double = 0.0,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  day_counter~ : @time.DayCounter = @time.DayCounter::new(),
  telescopic_value_dates~ : Bool = false,
  averaging_method~ : @core.RateAveraging = @core.Compound,
  lookback_days~ : Int32 = @base.null(),
  lockout_days~ : Int32 = 0,
  apply_observation_shift~ : Bool = false,
  compound_spread_daily~ : Bool = false,
  rate_computation_start_date~ : @time.Date = @base.null(),
  rate_computation_end_date~ : @time.Date = @base.null(),
  ex_coupon_date~ : @time.Date = @base.null(),
  rounding_precision~ : Int32?,
) -> OvernightIndexedCoupon raise @base.QlError {
  @base.ql_require(start_date < end_date, "startDate must be less than endDate")
  @base.ql_require(
    payment_date >= end_date,
    "Payment date cannot be earlier than accrual end date",
  )
  let fixing_days = if @base.is_null(lookback_days) {
    @indexes.InterestRateIndex::fixing_days(index)
  } else {
    lookback_days
  }
  let rate_start = if @base.is_null(rate_computation_start_date) {
    start_date
  } else {
    rate_computation_start_date
  }
  let rate_end = if @base.is_null(rate_computation_end_date) {
    end_date
  } else {
    rate_computation_end_date
  }
  @base.ql_require(
    rate_start < rate_end,
    "rate computation start must be before rate computation end",
  )
  @base.ql_require(
    !telescopic_value_dates ||
    fixing_days == @indexes.InterestRateIndex::fixing_days(index) ||
    (
      apply_observation_shift &&
      @indexes.InterestRateIndex::fixing_days(index) == 0
    ),
    "Telescopic formula cannot be applied for a coupon with lookback.",
  )
  let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
  let first_value = calendar.adjust(rate_start, convention=@time.Preceding)
  let front_end = if telescopic_value_dates {
    let today = @observe.Settings::current()
      .evaluation_date()
      .unwrap_or(@time.Date::todays_date())
    let anchor = if rate_start > today { rate_start } else { today }
    let grace_end = calendar.advance(anchor, 7, @time.Days)
    if grace_end < rate_end {
      grace_end
    } else {
      rate_end
    }
  } else {
    rate_end
  }
  let value_dates = calendar.business_day_list(
    first_value,
    calendar.adjust(front_end),
  )
  if telescopic_value_dates {
    let last = calendar.adjust(rate_end)
    let lockout_start = calendar.advance(
      rate_end,
      -lockout_days.max(1),
      @time.Days,
    )
    let front_last = value_dates[value_dates.length() - 1]
    let mut next = if lockout_start > front_last {
      lockout_start
    } else {
      calendar.advance(front_last, 1, @time.Days)
    }
    while next <= last {
      value_dates.push(next)
      next = calendar.advance(next, 1, @time.Days)
    }
  }
  @base.ql_ensure(value_dates.length() >= 2, "degenerate schedule")
  let interest_dates = value_dates.copy()
  interest_dates[0] = rate_start
  interest_dates[interest_dates.length() - 1] = rate_end
  let count = value_dates.length() - 1
  let fixing_dates = Array::make(count, @base.null())
  for i = 0; i <= count; i = i + 1 {
    let fixing_date = calendar.advance(value_dates[i], -fixing_days, @time.Days)
    if i < count {
      fixing_dates[i] = fixing_date
    }
    if fixing_days != @indexes.InterestRateIndex::fixing_days(index) {
      value_dates[i] = @indexes.InterestRateIndex::value_date(
        index, fixing_date,
      )
    }
  }
  if lockout_days > 0 {
    @base.ql_require(
      lockout_days < count,
      "Lockout period cannot be negative or exceed the number of fixing days.",
    )
    let frozen_fixing = fixing_dates[count - 1 - lockout_days]
    for i = count - lockout_days; i < count; i = i + 1 {
      fixing_dates[i] = frozen_fixing
    }
  } else {
    @base.ql_require(
      lockout_days == 0,
      "Lockout period cannot be negative or exceed the number of fixing days.",
    )
  }
  let fixing_dt = Array::make(count, 0.0)
  let accrual_dates = if apply_observation_shift && fixing_days > 0 {
    value_dates
  } else {
    interest_dates
  }
  for i = 0; i < count; i = i + 1 {
    fixing_dt[i] = @time.DayCounter::year_fraction(
      @indexes.InterestRateIndex::day_counter(index),
      accrual_dates[i],
      accrual_dates[i + 1],
    )
  }
  @base.ql_require(
    averaging_method != @core.Simple ||
    (
      fixing_days == @indexes.InterestRateIndex::fixing_days(index) &&
      !apply_observation_shift &&
      lockout_days == 0
    ),
    "Cannot price an overnight coupon with simple averaging with lookback or lockout.",
  )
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
    is_in_arrears=false,
    ex_coupon_date~,
  )
  let result = {
    floating,
    index,
    value_dates,
    interest_dates,
    fixing_dates,
    fixing_dt,
    averaging_method,
    lockout_days,
    observation_shift: apply_observation_shift,
    compound_spread_daily,
    rate_computation_start_date,
    rate_computation_end_date,
    rounding_precision,
  }
  if averaging_method == @core.Simple {
    FloatingRateCoupon::setPricer(
      result,
      ArithmeticAveragedOvernightIndexedCouponPricer::new(
        by_approx=telescopic_value_dates,
      ),
    )
  } else {
    FloatingRateCoupon::setPricer(
      result,
      CompoundingOvernightIndexedCouponPricer::new(),
    )
  }
  result
}

///|
pub impl FloatingRateCoupon for OvernightIndexedCoupon with fn floating_rate_base(
  self,
) {
  self.floating
}

///|
pub fn OvernightIndexedCoupon::fixingDates(
  self : OvernightIndexedCoupon,
) -> Array[@time.Date] {
  self.fixing_dates.copy()
}

///|
pub fn OvernightIndexedCoupon::dt(
  self : OvernightIndexedCoupon,
) -> Array[Double] {
  self.fixing_dt.copy()
}

///|
pub fn OvernightIndexedCoupon::valueDates(
  self : OvernightIndexedCoupon,
) -> Array[@time.Date] {
  self.value_dates.copy()
}

///|
pub fn OvernightIndexedCoupon::interestDates(
  self : OvernightIndexedCoupon,
) -> Array[@time.Date] {
  self.interest_dates.copy()
}

///|
pub fn OvernightIndexedCoupon::indexFixings(
  self : OvernightIndexedCoupon,
) -> Array[Double] raise @base.QlError {
  self.fixing_dates.map(date => @curvebase.Index::fixing(self.index, date))
}

///|
pub fn OvernightIndexedCoupon::averagingMethod(
  self : OvernightIndexedCoupon,
) -> @core.RateAveraging {
  self.averaging_method
}

///|
pub fn OvernightIndexedCoupon::lockoutDays(
  self : OvernightIndexedCoupon,
) -> Int32 {
  self.lockout_days
}

///|
pub fn OvernightIndexedCoupon::applyObservationShift(
  self : OvernightIndexedCoupon,
) -> Bool {
  self.observation_shift
}

///|
pub fn OvernightIndexedCoupon::compoundSpreadDaily(
  self : OvernightIndexedCoupon,
) -> Bool {
  self.compound_spread_daily
}

///|
pub fn OvernightIndexedCoupon::compoundingSpreadDaily(
  self : OvernightIndexedCoupon,
) -> Bool {
  self.compound_spread_daily
}

///|
pub fn OvernightIndexedCoupon::rateComputationStartDate(
  self : OvernightIndexedCoupon,
) -> @time.Date {
  self.rate_computation_start_date
}

///|
pub fn OvernightIndexedCoupon::rateComputationEndDate(
  self : OvernightIndexedCoupon,
) -> @time.Date {
  self.rate_computation_end_date
}

///|
pub fn OvernightIndexedCoupon::canApplyTelescopicFormula(
  self : OvernightIndexedCoupon,
) -> Bool {
  FloatingRateCoupon::fixingDays(self) ==
  @indexes.InterestRateIndex::fixing_days(self.index) ||
  (
    self.observation_shift &&
    @indexes.InterestRateIndex::fixing_days(self.index) == 0
  )
}

///|
pub fn OvernightIndexedCoupon::effectiveIndexFixing(
  self : OvernightIndexedCoupon,
) -> Double raise @base.QlError {
  let pricer = match FloatingRateCoupon::pricer(self) {
    Some(value) => value
    None => @base.ql_fail("pricer not set")
  }
  let overnight_pricer = match pricer.as_overnight_pricer() {
    Some(value) => value
    None => @base.ql_fail("expected OvernightIndexedCouponPricer")
  }
  pricer.initialize(self)
  overnight_pricer.effectiveIndexFixing()
}

///|
pub fn OvernightIndexedCoupon::effectiveSpread(
  self : OvernightIndexedCoupon,
) -> Double raise @base.QlError {
  if !self.compound_spread_daily || self.averaging_method == @core.Simple {
    return FloatingRateCoupon::spread(self)
  }
  let pricer = match FloatingRateCoupon::pricer(self) {
    Some(value) => value
    None => @base.ql_fail("pricer not set")
  }
  let overnight_pricer = match pricer.as_overnight_pricer() {
    Some(value) => value
    None => @base.ql_fail("expected OvernightIndexedCouponPricer")
  }
  pricer.initialize(self)
  overnight_pricer.effectiveSpread()
}

///|
pub impl FloatingRateCoupon for OvernightIndexedCoupon with fn fixingDate(self) raise @base.QlError {
  self.fixing_dates[self.fixing_dates.length() - 1]
}

///|
pub impl FloatingRateCoupon for OvernightIndexedCoupon with fn performCalculations(
  self,
) raise @base.QlError {
  let pricer = match FloatingRateCoupon::pricer(self) {
    Some(value) => value
    None => @base.ql_fail("pricer not set")
  }
  pricer.initialize(self)
  self.floating.rate = pricer.swapletRate()
}

///|
pub impl @core.Coupon for OvernightIndexedCoupon with fn coupon_base(self) {
  self.floating.coupon
}

///|
pub impl @core.Coupon for OvernightIndexedCoupon with fn day_counter(self) {
  self.floating.day_counter
}

///|
pub impl @core.Coupon for OvernightIndexedCoupon with fn rate(self) raise @base.QlError {
  FloatingRateCoupon::rate(self)
}

///|
pub impl @core.Coupon for OvernightIndexedCoupon with fn accrued_amount(
  self,
  date,
) raise @base.QlError {
  FloatingRateCoupon::accruedAmount(self, date)
}

///|
pub impl FloatingRateCoupon for OvernightIndexedCoupon with fn accruedAmount(
  self,
  date,
) raise @base.QlError {
  let coupon = self.floating.coupon
  if date <= coupon.accrual_start_date || date > coupon.payment_date {
    return 0.0
  }
  let rate_date = if date > coupon.accrual_end_date &&
    !@core.CashFlow::trading_ex_coupon(self, ref_date=date) {
    coupon.accrual_end_date
  } else {
    date
  }
  let pricer = match self.floating.pricer {
    Some(pricer) => pricer
    None => @base.ql_fail("pricer not set")
  }
  pricer.initialize(self)
  let rate = match pricer.as_overnight_pricer() {
    Some(overnight_pricer) => overnight_pricer.averageRate(rate_date)
    None => pricer.swapletRate()
  }
  coupon.nominal * rate * @core.Coupon::accrued_period(self, date)
}

///|
pub impl @core.CashFlow for OvernightIndexedCoupon with fn cashflow_base(self) {
  self.floating.coupon.cashflow
}

///|
pub impl @core.CashFlow for OvernightIndexedCoupon with fn amount(self) raise @base.QlError {
  let rate = FloatingRateCoupon::rate(self)
  let rounded = match self.rounding_precision {
    Some(precision) => @qlmath.closest_rounding(precision).round(rate)
    None => rate
  }
  rounded * @core.Coupon::accrual_period(self) * @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for OvernightIndexedCoupon with fn as_coupon(self) {
  Some(self)
}

///|
let overnight_coupon_slot : Ref[OvernightIndexedCoupon?] = Ref(None)

///|
pub fn as_overnight_indexed_coupon(
  cashflow : &@core.CashFlow,
) -> OvernightIndexedCoupon? {
  overnight_coupon_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let result = overnight_coupon_slot.val
  overnight_coupon_slot.val = None
  result
}

///|
pub impl @core.CashFlow for OvernightIndexedCoupon with fn publish_self(self) {
  publish_floating_rate_coupon(self)
  overnight_coupon_slot.val = Some(self)
}

///|
pub impl @observe.Observable for OvernightIndexedCoupon with fn node(self) {
  self.floating.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for OvernightIndexedCoupon with fn date(self) {
  self.floating.coupon.payment_date
}

///|
pub impl @observe.LazyObjectBehavior for OvernightIndexedCoupon with fn base(
  self,
) {
  self.floating.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for OvernightIndexedCoupon with fn perform_calculations(
  self,
) raise {
  FloatingRateCoupon::performCalculations(self)
}

///|
pub struct CappedFlooredOvernightIndexedCoupon {
  floating : FloatingRateCouponBase
  underlying : OvernightIndexedCoupon
  cap_ : Double
  floor_ : Double
  naked_option : Bool
  daily_cap_floor : Bool
  mut rate_ : Double
  mut effective_caplet_volatility : Double
  mut effective_floorlet_volatility : Double
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::new(
  underlying : OvernightIndexedCoupon,
  cap~ : Double = @base.null(),
  floor~ : Double = @base.null(),
  naked_option~ : Bool = false,
  daily_cap_floor~ : Bool = false,
) -> Self raise @base.QlError {
  @base.ql_require(
    !underlying.compound_spread_daily ||
    @qlmath.close_enough(underlying.floating.gearing, 1.0),
    "CappedFlooredOvernightIndexedCoupon: if include spread = true, only a gearing 1.0 is allowed - scale the notional in this case instead.",
  )
  let (cap_, floor_) = if !daily_cap_floor && underlying.floating.gearing < 0.0 {
    (floor, cap)
  } else {
    (cap, floor)
  }
  @base.ql_require(
    @base.is_null(cap_) || @base.is_null(floor_) || cap_ >= floor,
    "cap level less than floor level",
  )
  let f = underlying.floating
  let floating = FloatingRateCouponBase::new(
    f.coupon.payment_date,
    f.coupon.nominal,
    f.coupon.accrual_start_date,
    f.coupon.accrual_end_date,
    f.fixing_days,
    f.index,
    gearing=f.gearing,
    spread=f.spread,
    reference_period_start=f.coupon.reference_period_start,
    reference_period_end=f.coupon.reference_period_end,
    day_counter=f.day_counter,
    is_in_arrears=false,
  )
  floating.coupon.cashflow.lazy_base
  .node()
  .register_with(@observe.Observable::node(underlying))
  if naked_option {
    @observe.LazyObjectBehavior::always_forward_notifications(underlying)
  }
  {
    floating,
    underlying,
    cap_,
    floor_,
    naked_option,
    daily_cap_floor,
    rate_: @base.null(),
    effective_caplet_volatility: @base.null(),
    effective_floorlet_volatility: @base.null(),
  }
}

///|
pub impl FloatingRateCoupon for CappedFlooredOvernightIndexedCoupon with fn floating_rate_base(
  self,
) {
  self.floating
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::underlying(
  self : CappedFlooredOvernightIndexedCoupon,
) -> OvernightIndexedCoupon {
  self.underlying
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::cap(
  self : CappedFlooredOvernightIndexedCoupon,
) -> Double {
  if self.floating.gearing > 0.0 {
    self.cap_
  } else {
    self.floor_
  }
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::floor(
  self : CappedFlooredOvernightIndexedCoupon,
) -> Double {
  if self.floating.gearing > 0.0 {
    self.floor_
  } else {
    self.cap_
  }
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::isCapped(
  self : CappedFlooredOvernightIndexedCoupon,
) -> Bool {
  !@base.is_null(self.cap_)
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::isFloored(
  self : CappedFlooredOvernightIndexedCoupon,
) -> Bool {
  !@base.is_null(self.floor_)
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::nakedOption(
  self : CappedFlooredOvernightIndexedCoupon,
) -> Bool {
  self.naked_option
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::dailyCapFloor(
  self : CappedFlooredOvernightIndexedCoupon,
) -> Bool {
  self.daily_cap_floor
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::averagingMethod(
  self : CappedFlooredOvernightIndexedCoupon,
) -> @core.RateAveraging {
  self.underlying.averaging_method
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::compoundSpreadDaily(
  self : CappedFlooredOvernightIndexedCoupon,
) -> Bool {
  self.underlying.compound_spread_daily
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::effectiveCap(
  self : CappedFlooredOvernightIndexedCoupon,
) -> Double raise @base.QlError {
  if @base.is_null(self.cap_) {
    return @base.null()
  }
  if self.daily_cap_floor {
    return if self.underlying.compound_spread_daily {
      self.cap_ - self.underlying.floating.spread
    } else {
      self.cap_
    }
  }
  if self.underlying.compound_spread_daily {
    self.cap_ / self.floating.gearing - self.underlying.effectiveSpread()
  } else {
    (self.cap_ - self.underlying.effectiveSpread()) / self.floating.gearing
  }
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::effectiveFloor(
  self : CappedFlooredOvernightIndexedCoupon,
) -> Double raise @base.QlError {
  if @base.is_null(self.floor_) {
    return @base.null()
  }
  if self.daily_cap_floor {
    return if self.underlying.compound_spread_daily {
      self.floor_ - self.underlying.floating.spread
    } else {
      self.floor_
    }
  }
  if self.underlying.compound_spread_daily {
    self.floor_ - self.underlying.effectiveSpread()
  } else {
    (self.floor_ - self.underlying.effectiveSpread()) / self.floating.gearing
  }
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::effectiveCapletVolatility(
  self : CappedFlooredOvernightIndexedCoupon,
) -> Double raise @base.QlError {
  FloatingRateCoupon::rate(self) |> ignore
  self.effective_caplet_volatility
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::effectiveFloorletVolatility(
  self : CappedFlooredOvernightIndexedCoupon,
) -> Double raise @base.QlError {
  FloatingRateCoupon::rate(self) |> ignore
  self.effective_floorlet_volatility
}

///|
pub impl FloatingRateCoupon for CappedFlooredOvernightIndexedCoupon with fn fixingDate(
  self,
) raise @base.QlError {
  FloatingRateCoupon::fixingDate(self.underlying)
}

///|
pub impl FloatingRateCoupon for CappedFlooredOvernightIndexedCoupon with fn convexityAdjustment(
  self,
) raise @base.QlError {
  FloatingRateCoupon::convexityAdjustment(self.underlying)
}

///|
pub impl FloatingRateCoupon for CappedFlooredOvernightIndexedCoupon with fn performCalculations(
  self,
) raise @base.QlError {
  @base.ql_require(
    self.underlying.floating.pricer is Some(_),
    "underlying coupon pricer not set",
  )
  let pricer = match FloatingRateCoupon::pricer(self) {
    Some(value) => value
    None => @base.ql_fail("pricer not set")
  }
  let swaplet_rate = if self.naked_option {
    0.0
  } else {
    FloatingRateCoupon::rate(self.underlying)
  }
  let overnight_pricer = match pricer.as_overnight_pricer() {
    Some(value) => value
    None =>
      @base.ql_fail(
        "coupon pricer not an instance of OvernightIndexedCouponPricer",
      )
  }
  if self.isCapped() || self.isFloored() {
    pricer.initialize(self)
  }
  let floorlet = if @base.is_null(self.floor_) {
    0.0
  } else {
    overnight_pricer.floorlet_rate_for(
      self.effectiveFloor(),
      self.daily_cap_floor,
    )
  }
  let caplet = if @base.is_null(self.cap_) {
    0.0
  } else {
    let sign = if self.naked_option && @base.is_null(self.floor_) {
      -1.0
    } else {
      1.0
    }
    sign *
    overnight_pricer.caplet_rate_for(self.effectiveCap(), self.daily_cap_floor)
  }
  self.rate_ = swaplet_rate + floorlet - caplet
  self.effective_caplet_volatility = overnight_pricer.effectiveCapletVolatility()
  self.effective_floorlet_volatility = overnight_pricer.effectiveFloorletVolatility()
  self.floating.rate = self.rate_
}

///|
pub impl @core.Coupon for CappedFlooredOvernightIndexedCoupon with fn coupon_base(
  self,
) {
  self.floating.coupon
}

///|
pub impl @core.Coupon for CappedFlooredOvernightIndexedCoupon with fn day_counter(
  self,
) {
  self.floating.day_counter
}

///|
pub impl @core.Coupon for CappedFlooredOvernightIndexedCoupon with fn rate(self) raise @base.QlError {
  FloatingRateCoupon::rate(self)
}

///|
pub impl @core.Coupon for CappedFlooredOvernightIndexedCoupon with fn accrued_amount(
  self,
  date,
) raise @base.QlError {
  FloatingRateCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for CappedFlooredOvernightIndexedCoupon with fn cashflow_base(
  self,
) {
  self.floating.coupon.cashflow
}

///|
pub impl @core.CashFlow for CappedFlooredOvernightIndexedCoupon with fn amount(
  self,
) raise @base.QlError {
  FloatingRateCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for CappedFlooredOvernightIndexedCoupon with fn as_coupon(
  self,
) {
  Some(self)
}

///|
let capped_floored_overnight_coupon_slot : Ref[
  CappedFlooredOvernightIndexedCoupon?,
] = Ref(None)

///|
pub fn as_capped_floored_overnight_indexed_coupon(
  cashflow : &@core.CashFlow,
) -> CappedFlooredOvernightIndexedCoupon? {
  capped_floored_overnight_coupon_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let result = capped_floored_overnight_coupon_slot.val
  capped_floored_overnight_coupon_slot.val = None
  result
}

///|
pub impl @core.CashFlow for CappedFlooredOvernightIndexedCoupon with fn publish_self(
  self,
) {
  publish_floating_rate_coupon(self)
  overnight_coupon_slot.val = Some(self.underlying)
  capped_floored_overnight_coupon_slot.val = Some(self)
}

///|
pub impl FloatingRateCoupon for CappedFlooredOvernightIndexedCoupon with fn setPricer(
  self,
  pricer,
) raise @base.QlError {
  @base.ql_require(
    pricer.as_overnight_pricer() is Some(_),
    "The pricer is required to be an instance of OvernightIndexedCouponPricer",
  )
  self.floating.set_pricer_base(pricer)
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::alwaysForwardNotifications(
  self : CappedFlooredOvernightIndexedCoupon,
) -> Unit {
  @observe.LazyObjectBehavior::always_forward_notifications(self)
  @observe.LazyObjectBehavior::always_forward_notifications(self.underlying)
}

///|
pub impl @observe.LazyObjectBehavior for CappedFlooredOvernightIndexedCoupon with fn deep_update(
  self,
) {
  @observe.LazyObjectBehavior::update(self)
  @observe.LazyObjectBehavior::deep_update(self.underlying)
}

///|
pub fn OvernightIndexedCoupon::accept(
  self : OvernightIndexedCoupon,
  visitor : @observe.Visitor[OvernightIndexedCoupon],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub fn CappedFlooredOvernightIndexedCoupon::accept(
  self : CappedFlooredOvernightIndexedCoupon,
  visitor : @observe.Visitor[CappedFlooredOvernightIndexedCoupon],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for CappedFlooredOvernightIndexedCoupon with fn node(
  self,
) {
  self.floating.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for CappedFlooredOvernightIndexedCoupon with fn date(
  self,
) {
  self.floating.coupon.payment_date
}

///|
pub impl @observe.LazyObjectBehavior for CappedFlooredOvernightIndexedCoupon with fn base(
  self,
) {
  self.floating.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for CappedFlooredOvernightIndexedCoupon with fn perform_calculations(
  self,
) raise {
  FloatingRateCoupon::performCalculations(self)
}

///|
pub struct OvernightLeg {
  schedule : @schedules.Schedule
  index : @indexes.OvernightIndex
  mut notionals : Array[Double]
  mut gearings : Array[Double]
  mut spreads : Array[Double]
  mut caps : Array[Double]
  mut floors : Array[Double]
  mut payment_day_counter : @time.DayCounter
  mut payment_adjustment : @time.BusinessDayConvention
  mut payment_calendar : @time.Calendar
  mut payment_lag : Int32
  mut payment_dates : Array[@time.Date]
  mut telescopic_value_dates : Bool
  mut averaging_method : @core.RateAveraging
  mut lookback_days : Int32
  mut lockout_days : Int32
  mut observation_shift : Bool
  mut compound_spread_daily : Bool
  mut rounding_precision : Int32?
  mut daily_cap_floor : Bool
  mut naked_option : Bool
  mut in_arrears : Bool
  mut last_recent_period : @time.Period?
  mut last_recent_period_calendar : @time.Calendar
  mut coupon_pricer : &OvernightIndexedCouponPricer?
}

///|
pub fn OvernightLeg::new(
  schedule : @schedules.Schedule,
  index : @indexes.OvernightIndex,
) -> OvernightLeg {
  {
    schedule,
    index,
    notionals: [],
    gearings: [],
    spreads: [],
    caps: [],
    floors: [],
    payment_day_counter: @time.DayCounter::new(),
    payment_adjustment: @time.Following,
    payment_calendar: schedule.calendar(),
    payment_lag: 0,
    payment_dates: [],
    telescopic_value_dates: false,
    averaging_method: @core.Compound,
    lookback_days: @base.null(),
    lockout_days: 0,
    observation_shift: false,
    compound_spread_daily: false,
    rounding_precision: None,
    daily_cap_floor: false,
    naked_option: false,
    in_arrears: true,
    last_recent_period: None,
    last_recent_period_calendar: @time.Calendar::new(),
    coupon_pricer: None,
  }
}

///|
pub fn OvernightLeg::withNotionals(
  self : OvernightLeg,
  values : Array[Double],
) -> OvernightLeg {
  self.notionals = values.copy()
  self
}

///|
pub fn OvernightLeg::withNotional(
  self : OvernightLeg,
  value : Double,
) -> OvernightLeg {
  self.notionals = [value]
  self
}

///|
pub fn OvernightLeg::withGearings(
  self : OvernightLeg,
  values : Array[Double],
) -> OvernightLeg {
  self.gearings = values.copy()
  self
}

///|
pub fn OvernightLeg::withGearing(
  self : OvernightLeg,
  value : Double,
) -> OvernightLeg {
  self.gearings = [value]
  self
}

///|
pub fn OvernightLeg::withSpreads(
  self : OvernightLeg,
  values : Array[Double],
) -> OvernightLeg {
  self.spreads = values.copy()
  self
}

///|
pub fn OvernightLeg::withSpread(
  self : OvernightLeg,
  value : Double,
) -> OvernightLeg {
  self.spreads = [value]
  self
}

///|
pub fn OvernightLeg::withCaps(
  self : OvernightLeg,
  values : Array[Double],
) -> OvernightLeg {
  self.caps = values.copy()
  self
}

///|
pub fn OvernightLeg::withCap(
  self : OvernightLeg,
  value : Double,
) -> OvernightLeg {
  self.caps = [value]
  self
}

///|
pub fn OvernightLeg::withFloors(
  self : OvernightLeg,
  values : Array[Double],
) -> OvernightLeg {
  self.floors = values.copy()
  self
}

///|
pub fn OvernightLeg::withFloor(
  self : OvernightLeg,
  value : Double,
) -> OvernightLeg {
  self.floors = [value]
  self
}

///|
pub fn OvernightLeg::withPaymentDayCounter(
  self : OvernightLeg,
  value : @time.DayCounter,
) -> OvernightLeg {
  self.payment_day_counter = value
  self
}

///|
pub fn OvernightLeg::withPaymentAdjustment(
  self : OvernightLeg,
  value : @time.BusinessDayConvention,
) -> OvernightLeg {
  self.payment_adjustment = value
  self
}

///|
pub fn OvernightLeg::withPaymentCalendar(
  self : OvernightLeg,
  value : @time.Calendar,
) -> OvernightLeg {
  self.payment_calendar = value
  self
}

///|
pub fn OvernightLeg::withPaymentLag(
  self : OvernightLeg,
  value : Int32,
) -> OvernightLeg {
  self.payment_lag = value
  self
}

///|
pub fn OvernightLeg::withPaymentDates(
  self : OvernightLeg,
  values : Array[@time.Date],
) -> OvernightLeg {
  self.payment_dates = values.copy()
  self
}

///|
pub fn OvernightLeg::withTelescopicValueDates(
  self : OvernightLeg,
  value~ : Bool = true,
) -> OvernightLeg {
  self.telescopic_value_dates = value
  self
}

///|
pub fn OvernightLeg::withAveragingMethod(
  self : OvernightLeg,
  value : @core.RateAveraging,
) -> OvernightLeg {
  self.averaging_method = value
  self
}

///|
pub fn OvernightLeg::withLookbackDays(
  self : OvernightLeg,
  value : Int32,
) -> OvernightLeg {
  self.lookback_days = value
  self
}

///|
pub fn OvernightLeg::withLockoutDays(
  self : OvernightLeg,
  value : Int32,
) -> OvernightLeg {
  self.lockout_days = value
  self
}

///|
pub fn OvernightLeg::withObservationShift(
  self : OvernightLeg,
  value~ : Bool = true,
) -> OvernightLeg {
  self.observation_shift = value
  self
}

///|
pub fn OvernightLeg::compoundingSpreadDaily(
  self : OvernightLeg,
  value~ : Bool = true,
) -> OvernightLeg {
  self.compound_spread_daily = value
  self
}

///|
pub fn OvernightLeg::withRoundingPrecision(
  self : OvernightLeg,
  value : Int32,
) -> OvernightLeg {
  self.rounding_precision = Some(value)
  self
}

///|
pub fn OvernightLeg::withDailyCapFloor(
  self : OvernightLeg,
  value~ : Bool = true,
) -> OvernightLeg {
  self.daily_cap_floor = value
  self
}

///|
pub fn OvernightLeg::withNakedOption(
  self : OvernightLeg,
  value~ : Bool = true,
) -> OvernightLeg {
  self.naked_option = value
  self
}

///|
pub fn OvernightLeg::inArrears(
  self : OvernightLeg,
  value~ : Bool = true,
) -> OvernightLeg {
  self.in_arrears = value
  self
}

///|
pub fn OvernightLeg::withLastRecentPeriod(
  self : OvernightLeg,
  value : @time.Period?,
) -> OvernightLeg {
  self.last_recent_period = value.map(period => period.copy())
  self
}

///|
pub fn OvernightLeg::withLastRecentPeriodCalendar(
  self : OvernightLeg,
  value : @time.Calendar,
) -> OvernightLeg {
  self.last_recent_period_calendar = value
  self
}

///|
pub fn OvernightLeg::withCouponPricer(
  self : OvernightLeg,
  value : &OvernightIndexedCouponPricer,
) -> OvernightLeg {
  self.coupon_pricer = Some(value)
  self
}

///|
pub fn OvernightLeg::build(
  self : OvernightLeg,
) -> Array[&@core.CashFlow] raise @base.QlError {
  @base.ql_require(!self.notionals.is_empty(), "no notional given")
  if self.coupon_pricer is Some(pricer) {
    @base.ql_require(
      pricer.averaging_method() == self.averaging_method,
      "Wrong coupon pricer provided for overnight averaging method",
    )
  }
  let periods = self.schedule.size() - 1
  @base.ql_require(
    self.payment_dates.is_empty() || self.payment_dates.length() == periods,
    "explicit payment dates must match schedule periods",
  )
  let schedule_calendar = self.schedule.calendar()
  let calendar = if !schedule_calendar.empty() {
    schedule_calendar
  } else if !self.payment_calendar.empty() {
    self.payment_calendar
  } else {
    @time.Calendar::new(implementation=Some(@calendars.WeekendsOnly::new()))
  }
  let payment_calendar = if self.payment_calendar.empty() {
    calendar
  } else {
    self.payment_calendar
  }
  let day_counter = if self.payment_day_counter.empty() {
    @indexes.InterestRateIndex::day_counter(self.index)
  } else {
    self.payment_day_counter
  }
  let leg : Array[&@core.CashFlow] = []
  for i = 0; i < periods; i = i + 1 {
    let start_date = self.schedule.date(i)
    let end_date = self.schedule.date(i + 1)
    let payment_date = if self.payment_dates.is_empty() {
      payment_calendar.advance(
        end_date,
        self.payment_lag,
        @time.Days,
        convention=self.payment_adjustment,
      )
    } else {
      self.payment_dates[i]
    }
    let nominal = @base.get(self.notionals, i, 1.0)
    let gearing = @base.get(self.gearings, i, 1.0)
    let spread = @base.get(self.spreads, i, 0.0)
    let cap = @base.get(self.caps, i, @base.null())
    let floor = @base.get(self.floors, i, @base.null())
    let irregular = self.schedule.has_is_regular() &&
      !self.schedule.is_regular(i + 1)
    let reference_start = if i == 0 && irregular {
      calendar.adjust(
        end_date.sub_period(self.schedule.tenor()),
        convention=self.payment_adjustment,
      )
    } else {
      start_date
    }
    let reference_end = if i == periods - 1 && irregular {
      calendar.adjust(
        start_date.add_period(self.schedule.tenor()),
        convention=self.payment_adjustment,
      )
    } else {
      end_date
    }
    if @qlmath.close_enough(gearing, 0.0) {
      let rate = @core.effective_fixed_rate(
        self.spreads,
        self.caps,
        self.floors,
        i,
      )
      leg.push(
        @core.FixedRateCoupon::new(
          payment_date,
          nominal,
          rate,
          day_counter,
          start_date,
          end_date,
          reference_period_start=reference_start,
          reference_period_end=reference_end,
        ),
      )
    } else {
      let (computation_start, computation_end) = if self.in_arrears {
        (start_date, end_date)
      } else if i > 0 {
        (self.schedule.date(i - 1), start_date)
      } else {
        let tenor = if self.schedule.has_tenor() &&
          self.schedule.tenor().length() != 0 {
          self.schedule.tenor()
        } else {
          @time.Period::new(end_date.days_since(start_date), @time.Days)
        }
        (
          calendar.adjust(
            start_date.sub_period(tenor),
            convention=@time.Preceding,
          ),
          start_date,
        )
      }
      let computation_start = match self.last_recent_period {
        Some(period) =>
          (if self.last_recent_period_calendar.empty() {
            calendar
          } else {
            self.last_recent_period_calendar
          }).advance_period(computation_end, -period)
        None => computation_start
      }
      let coupon = OvernightIndexedCoupon::new(
        payment_date,
        nominal,
        start_date,
        end_date,
        self.index,
        gearing~,
        spread~,
        reference_period_start=reference_start,
        reference_period_end=reference_end,
        day_counter~,
        telescopic_value_dates=self.telescopic_value_dates,
        averaging_method=self.averaging_method,
        lookback_days=self.lookback_days,
        lockout_days=self.lockout_days,
        apply_observation_shift=self.observation_shift,
        compound_spread_daily=self.compound_spread_daily,
        rate_computation_start_date=computation_start,
        rate_computation_end_date=computation_end,
        rounding_precision=self.rounding_precision,
      )
      match self.coupon_pricer {
        Some(pricer) => FloatingRateCoupon::setPricer(coupon, pricer)
        None => ()
      }
      let cashflow : &@core.CashFlow = if @base.is_null(cap) &&
        @base.is_null(floor) {
        let value : &@core.CashFlow = coupon
        value
      } else {
        let capped = CappedFlooredOvernightIndexedCoupon::new(
          coupon,
          cap~,
          floor~,
          naked_option=self.naked_option,
          daily_cap_floor=self.daily_cap_floor,
        )
        match self.coupon_pricer {
          Some(pricer) => FloatingRateCoupon::setPricer(capped, pricer)
          None => ()
        }
        let value : &@core.CashFlow = capped
        value
      }
      leg.push(cashflow)
    }
  }
  leg
}
