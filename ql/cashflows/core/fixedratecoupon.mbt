// Ported from QuantLib v1.44 ql/cashflows/fixedratecoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/fixedratecoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007, 2009 StatPro Italia srl
// Copyright (C) 2009 Ferdinando Ametrano

///|
/// A coupon paying fixed interest over an accrual period.
pub struct FixedRateCoupon {
  coupon : CouponBase
  rate_ : @curvebase.InterestRate
  mut amount_ : Double
}

///|
pub fn FixedRateCoupon::new(
  payment_date : @time.Date,
  nominal : Double,
  rate : Double,
  day_counter : @time.DayCounter,
  accrual_start_date : @time.Date,
  accrual_end_date : @time.Date,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  ex_coupon_date~ : @time.Date = @base.null(),
) -> FixedRateCoupon raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate,
    day_counter,
    @curvebase.Simple,
    @time.Annual,
  )
  FixedRateCoupon::with_interest_rate(
    payment_date,
    nominal,
    interest_rate,
    accrual_start_date,
    accrual_end_date,
    reference_period_start~,
    reference_period_end~,
    ex_coupon_date~,
  )
}

///|
pub fn FixedRateCoupon::with_interest_rate(
  payment_date : @time.Date,
  nominal : Double,
  interest_rate : @curvebase.InterestRate,
  accrual_start_date : @time.Date,
  accrual_end_date : @time.Date,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  ex_coupon_date~ : @time.Date = @base.null(),
) -> FixedRateCoupon {
  {
    coupon: CouponBase::new(
      payment_date,
      nominal,
      accrual_start_date,
      accrual_end_date,
      reference_period_start~,
      reference_period_end~,
      ex_coupon_date~,
    ),
    rate_: interest_rate,
    amount_: @base.null(),
  }
}

///|
pub fn FixedRateCoupon::rate(self : FixedRateCoupon) -> Double {
  self.rate_.rate()
}

///|
pub fn FixedRateCoupon::interest_rate(
  self : FixedRateCoupon,
) -> @curvebase.InterestRate {
  self.rate_
}

///|
pub fn FixedRateCoupon::amount(
  self : FixedRateCoupon,
) -> Double raise @base.QlError {
  self.coupon.cashflow.lazy_base.calculate(() => self.calculate_amount()) catch {
    @base.QlError::_ as ql_error => raise ql_error
    error => @base.ql_fail(error.to_string())
  }
  self.amount_
}

///|
pub fn FixedRateCoupon::day_counter(self : FixedRateCoupon) -> @time.DayCounter {
  self.rate_.day_counter()
}

///|
pub fn FixedRateCoupon::accrued_amount(
  self : FixedRateCoupon,
  date : @time.Date,
) -> Double raise @base.QlError {
  let base = self.coupon
  if date <= base.accrual_start_date || date > base.payment_date {
    return 0.0
  }
  if CashFlow::trading_ex_coupon(self, ref_date=date) {
    -base.nominal *
    (
      self.rate_.compound_factor_between(
        date,
        if date > base.accrual_end_date {
          date
        } else {
          base.accrual_end_date
        },
        reference_period_start=base.reference_period_start,
        reference_period_end=base.reference_period_end,
      ) -
      1.0
    )
  } else {
    base.nominal *
    (
      self.rate_.compound_factor_between(
        base.accrual_start_date,
        if date < base.accrual_end_date {
          date
        } else {
          base.accrual_end_date
        },
        reference_period_start=base.reference_period_start,
        reference_period_end=base.reference_period_end,
      ) -
      1.0
    )
  }
}

///|
pub impl @observe.Event for FixedRateCoupon with fn date(self) {
  self.coupon.payment_date
}

///|
/// K0001 uses a typed visitor. Coupon::accept_coupon selects the base visitor.
pub fn FixedRateCoupon::accept(
  self : FixedRateCoupon,
  visitor : @observe.Visitor[FixedRateCoupon],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for FixedRateCoupon with fn node(self) {
  self.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for FixedRateCoupon with fn base(self) {
  self.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for FixedRateCoupon with fn perform_calculations(
  self,
) raise {
  self.calculate_amount()
}

///|
fn FixedRateCoupon::calculate_amount(
  self : FixedRateCoupon,
) -> Unit raise @base.QlError {
  self.amount_ = self.coupon.nominal *
    (
      self.rate_.compound_factor_between(
        self.coupon.accrual_start_date,
        self.coupon.accrual_end_date,
        reference_period_start=self.coupon.reference_period_start,
        reference_period_end=self.coupon.reference_period_end,
      ) -
      1.0
    )
}

///|
pub impl CashFlow for FixedRateCoupon with fn cashflow_base(self) {
  self.coupon.cashflow
}

///|
pub impl CashFlow for FixedRateCoupon with fn amount(self) raise @base.QlError {
  self.amount()
}

///|
pub impl CashFlow for FixedRateCoupon with fn perform_calculations(self) raise {
  self.calculate_amount()
}

///|
pub impl CashFlow for FixedRateCoupon with fn as_coupon(self) {
  Some(self)
}

///|
let fixed_rate_coupon_slot : Ref[FixedRateCoupon?] = Ref(None)

///|
pub fn as_fixed_rate_coupon(cashflow : &CashFlow) -> FixedRateCoupon? {
  fixed_rate_coupon_slot.val = None
  CashFlow::publish_self(cashflow)
  let result = fixed_rate_coupon_slot.val
  fixed_rate_coupon_slot.val = None
  result
}

///|
pub impl CashFlow for FixedRateCoupon with fn publish_self(self) {
  fixed_rate_coupon_slot.val = Some(self)
}

///|
pub impl Coupon for FixedRateCoupon with fn coupon_base(self) {
  self.coupon
}

///|
pub impl Coupon for FixedRateCoupon with fn rate(self) {
  self.rate_.rate()
}

///|
pub impl Coupon for FixedRateCoupon with fn day_counter(self) {
  self.rate_.day_counter()
}

///|
pub impl Coupon for FixedRateCoupon with fn accrued_amount(self, date) raise @base.QlError {
  self.accrued_amount(date)
}

///|
/// Builds fixed-rate coupons over a schedule. The C++ conversion operator is
/// represented by `build`, returning the corresponding Leg.
pub struct FixedRateLeg {
  schedule : @schedules.Schedule
  mut notionals : Array[Double]
  mut rates : Array[@curvebase.InterestRate]
  mut first_period_day_counter : @time.DayCounter
  mut last_period_day_counter : @time.DayCounter
  mut payment_calendar : @time.Calendar
  mut payment_adjustment : @time.BusinessDayConvention
  mut payment_lag : Int32
  mut ex_coupon_period : @time.Period
  mut ex_coupon_calendar : @time.Calendar
  mut ex_coupon_adjustment : @time.BusinessDayConvention
  mut ex_coupon_end_of_month : Bool
}

///|
pub fn FixedRateLeg::new(schedule : @schedules.Schedule) -> FixedRateLeg {
  {
    schedule,
    notionals: [],
    rates: [],
    first_period_day_counter: @time.DayCounter::new(),
    last_period_day_counter: @time.DayCounter::new(),
    payment_calendar: schedule.calendar(),
    payment_adjustment: @time.Following,
    payment_lag: 0,
    ex_coupon_period: Default::default(),
    ex_coupon_calendar: @time.Calendar::new(),
    ex_coupon_adjustment: @time.Following,
    ex_coupon_end_of_month: false,
  }
}

///|
pub fn FixedRateLeg::with_notional(
  self : FixedRateLeg,
  notional : Double,
) -> FixedRateLeg {
  self.notionals = [notional]
  self
}

///|
pub fn FixedRateLeg::with_notionals(
  self : FixedRateLeg,
  notionals : Array[Double],
) -> FixedRateLeg {
  self.notionals = notionals.copy()
  self
}

///|
pub fn FixedRateLeg::with_coupon_rate(
  self : FixedRateLeg,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding~ : @curvebase.Compounding = @curvebase.Simple,
  frequency~ : @time.Frequency = @time.Annual,
) -> FixedRateLeg raise @base.QlError {
  self.rates = [
    @curvebase.InterestRate::from_rate(
      rate, day_counter, compounding, frequency,
    ),
  ]
  self
}

///|
pub fn FixedRateLeg::with_coupon_rates(
  self : FixedRateLeg,
  rates : Array[Double],
  day_counter : @time.DayCounter,
  compounding~ : @curvebase.Compounding = @curvebase.Simple,
  frequency~ : @time.Frequency = @time.Annual,
) -> FixedRateLeg raise @base.QlError {
  let interest_rates = Array::make(
    rates.length(),
    @curvebase.InterestRate::new(),
  )
  for i in 0..<rates.length() {
    interest_rates[i] = @curvebase.InterestRate::from_rate(
      rates[i],
      day_counter,
      compounding,
      frequency,
    )
  }
  self.rates = interest_rates
  self
}

///|
pub fn FixedRateLeg::with_interest_rate(
  self : FixedRateLeg,
  interest_rate : @curvebase.InterestRate,
) -> FixedRateLeg {
  self.rates = [interest_rate]
  self
}

///|
pub fn FixedRateLeg::with_interest_rates(
  self : FixedRateLeg,
  interest_rates : Array[@curvebase.InterestRate],
) -> FixedRateLeg {
  self.rates = interest_rates.copy()
  self
}

///|
pub fn FixedRateLeg::with_payment_adjustment(
  self : FixedRateLeg,
  convention : @time.BusinessDayConvention,
) -> FixedRateLeg {
  self.payment_adjustment = convention
  self
}

///|
pub fn FixedRateLeg::with_first_period_day_counter(
  self : FixedRateLeg,
  day_counter : @time.DayCounter,
) -> FixedRateLeg {
  self.first_period_day_counter = day_counter
  self
}

///|
pub fn FixedRateLeg::with_last_period_day_counter(
  self : FixedRateLeg,
  day_counter : @time.DayCounter,
) -> FixedRateLeg {
  self.last_period_day_counter = day_counter
  self
}

///|
pub fn FixedRateLeg::with_payment_calendar(
  self : FixedRateLeg,
  calendar : @time.Calendar,
) -> FixedRateLeg {
  self.payment_calendar = calendar
  self
}

///|
pub fn FixedRateLeg::with_payment_lag(
  self : FixedRateLeg,
  lag : Int32,
) -> FixedRateLeg {
  self.payment_lag = lag
  self
}

///|
pub fn FixedRateLeg::with_ex_coupon_period(
  self : FixedRateLeg,
  period : @time.Period,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month~ : Bool = false,
) -> FixedRateLeg {
  self.ex_coupon_period = period.copy()
  self.ex_coupon_calendar = calendar
  self.ex_coupon_adjustment = convention
  self.ex_coupon_end_of_month = end_of_month
  self
}

///|
pub fn FixedRateLeg::build(self : FixedRateLeg) -> Leg raise @base.QlError {
  @base.ql_require(self.rates.length() > 0, "no coupon rates given")
  @base.ql_require(self.notionals.length() > 0, "no notional given")
  let size = self.schedule.size()
  let leg : Leg = []
  if size < 2 {
    return leg
  }
  for i in 0..<(size - 1) {
    let start = self.schedule.date(i)
    let end = self.schedule.date(i + 1)
    let rate_index = if i < self.rates.length() {
      i
    } else {
      self.rates.length() - 1
    }
    let notional_index = if i < self.notionals.length() {
      i
    } else {
      self.notionals.length() - 1
    }
    let source_rate = self.rates[rate_index]
    let day_counter = if i == 0 && !self.first_period_day_counter.empty() {
      self.first_period_day_counter
    } else if size > 2 && i == size - 2 && !self.last_period_day_counter.empty() {
      self.last_period_day_counter
    } else {
      source_rate.day_counter()
    }
    let rate = @curvebase.InterestRate::from_rate(
      source_rate.rate(),
      day_counter,
      source_rate.compounding(),
      source_rate.frequency(),
    )
    let payment_date = self.payment_calendar.advance(
      end,
      self.payment_lag,
      @time.Days,
      convention=self.payment_adjustment,
    )
    let ex_coupon_date = if self.ex_coupon_period == Default::default() {
      @base.null()
    } else {
      self.ex_coupon_calendar.advance_period(
        payment_date,
        -self.ex_coupon_period,
        convention=self.ex_coupon_adjustment,
        end_of_month=self.ex_coupon_end_of_month,
      )
    }
    let reference_start = if i == 0 &&
      self.schedule.has_tenor() &&
      self.schedule.has_is_regular() &&
      !self.schedule.is_regular(1) {
      self.schedule
      .calendar()
      .advance_period(
        end,
        -self.schedule.tenor(),
        convention=self.schedule.business_day_convention(),
        end_of_month=self.schedule.end_of_month(),
      )
    } else {
      start
    }
    let reference_end = if i == size - 2 &&
      size > 2 &&
      self.schedule.has_tenor() &&
      (!self.schedule.has_is_regular() || !self.schedule.is_regular(size - 1)) {
      self.schedule
      .calendar()
      .advance_period(
        start,
        self.schedule.tenor(),
        convention=self.schedule.business_day_convention(),
        end_of_month=self.schedule.end_of_month(),
      )
    } else {
      end
    }
    let coupon = FixedRateCoupon::with_interest_rate(
      payment_date,
      self.notionals[notional_index],
      rate,
      start,
      end,
      reference_period_start=reference_start,
      reference_period_end=reference_end,
      ex_coupon_date~,
    )
    leg.push(coupon)
  }
  leg
}
