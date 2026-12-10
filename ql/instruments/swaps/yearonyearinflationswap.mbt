// Ported from QuantLib v1.44 ql/instruments/yearonyearinflationswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/yearonyearinflationswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2009 Chris Kenyon
// Copyright (C) 2009 StatPro Italia srl

///|
pub struct YearOnYearInflationSwap {
  priv base : @swap.SwapBase
  priv type_ : @swap.SwapType
  priv nominal : Double
  priv fixed_schedule : @schedules.Schedule
  priv fixed_rate : Double
  priv fixed_day_count : @time.DayCounter
  priv yoy_schedule : @schedules.Schedule
  priv yoy_inflation_index : @inflation_index.YoYInflationIndex
  priv observation_lag : @time.Period
  priv spread : Double
  priv yoy_day_count : @time.DayCounter
  priv payment_calendar : @time.Calendar
  priv payment_convention : @time.BusinessDayConvention
  priv mut fair_rate : Double
  priv mut fair_spread : Double
}

///|
pub fn YearOnYearInflationSwap::new(
  type_ : @swap.SwapType,
  nominal : Double,
  fixed_schedule : @schedules.Schedule,
  fixed_rate : Double,
  fixed_day_count : @time.DayCounter,
  yoy_schedule : @schedules.Schedule,
  yoy_inflation_index : @inflation_index.YoYInflationIndex,
  observation_lag : @time.Period,
  interpolation : @inflation_index.InterpolationType,
  spread : Double,
  yoy_day_count : @time.DayCounter,
  payment_calendar : @time.Calendar,
  payment_convention~ : @time.BusinessDayConvention = @time.ModifiedFollowing,
) -> Self raise @base.QlError {
  let fixed_leg = @core.FixedRateLeg::new(fixed_schedule)
    .with_notional(nominal)
    .with_coupon_rate(fixed_rate, fixed_day_count)
    .with_payment_adjustment(payment_convention)
    .build()
  let yoy_leg = @inflation_cashflows.yoyInflationLeg(
      yoy_schedule,
      payment_calendar,
      yoy_inflation_index,
      observation_lag.copy(),
      interpolation,
    )
    .withNotionals(nominal)
    .withPaymentDayCounter(yoy_day_count)
    .withPaymentAdjustment(payment_convention)
    .withSpreads(spread)
    .build()
  let base = @swap.SwapBase::with_number_of_legs(2)
  base.legs[0] = fixed_leg
  base.legs[1] = yoy_leg
  base.payer[0] = if type_ == @swap.Payer { -1.0 } else { 1.0 }
  base.payer[1] = -base.payer[0]
  for cashflow in yoy_leg {
    base.instrument().node().register_with(@observe.Observable::node(cashflow))
  }
  {
    base,
    type_,
    nominal,
    fixed_schedule,
    fixed_rate,
    fixed_day_count,
    yoy_schedule,
    yoy_inflation_index,
    observation_lag: observation_lag.copy(),
    spread,
    yoy_day_count,
    payment_calendar,
    payment_convention,
    fair_rate: @base.null(),
    fair_spread: @base.null(),
  }
}

///|
pub fn YearOnYearInflationSwap::type_(self : Self) -> @swap.SwapType {
  self.type_
}

///|
pub fn YearOnYearInflationSwap::nominal(self : Self) -> Double {
  self.nominal
}

///|
pub fn YearOnYearInflationSwap::fixedSchedule(
  self : Self,
) -> @schedules.Schedule {
  self.fixed_schedule
}

///|
pub fn YearOnYearInflationSwap::fixedRate(self : Self) -> Double {
  self.fixed_rate
}

///|
pub fn YearOnYearInflationSwap::fixedDayCount(self : Self) -> @time.DayCounter {
  self.fixed_day_count
}

///|
pub fn YearOnYearInflationSwap::yoySchedule(self : Self) -> @schedules.Schedule {
  self.yoy_schedule
}

///|
pub fn YearOnYearInflationSwap::yoyInflationIndex(
  self : Self,
) -> @inflation_index.YoYInflationIndex {
  self.yoy_inflation_index
}

///|
pub fn YearOnYearInflationSwap::observationLag(self : Self) -> @time.Period {
  self.observation_lag.copy()
}

///|
pub fn YearOnYearInflationSwap::spread(self : Self) -> Double {
  self.spread
}

///|
pub fn YearOnYearInflationSwap::yoyDayCount(self : Self) -> @time.DayCounter {
  self.yoy_day_count
}

///|
pub fn YearOnYearInflationSwap::paymentCalendar(self : Self) -> @time.Calendar {
  self.payment_calendar
}

///|
pub fn YearOnYearInflationSwap::paymentConvention(
  self : Self,
) -> @time.BusinessDayConvention {
  self.payment_convention
}

///|
pub fn YearOnYearInflationSwap::fixedLeg(self : Self) -> @core.Leg {
  self.base.legs[0].copy()
}

///|
pub fn YearOnYearInflationSwap::yoyLeg(self : Self) -> @core.Leg {
  self.base.legs[1].copy()
}

///|
pub fn YearOnYearInflationSwap::fixedLegNPV(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  checked_swap_result(self.base.leg_npv[0])
}

///|
pub fn YearOnYearInflationSwap::yoyLegNPV(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  checked_swap_result(self.base.leg_npv[1])
}

///|
pub fn YearOnYearInflationSwap::fairRate(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  checked_swap_result(Some(self.fair_rate))
}

///|
pub fn YearOnYearInflationSwap::fairSpread(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  checked_swap_result(Some(self.fair_spread))
}

///|
pub impl @observe.Observable for YearOnYearInflationSwap with fn node(self) {
  self.base.instrument().node()
}

///|
pub impl @valuation.Instrument for YearOnYearInflationSwap with fn base(self) {
  self.base.instrument()
}

///|
pub impl @valuation.Instrument for YearOnYearInflationSwap with fn is_expired(
  self,
) {
  self.base.is_expired()
}

///|
pub impl @valuation.Instrument for YearOnYearInflationSwap with fn deep_update(
  self,
) {
  self.base.deep_update(self)
}

///|
pub impl @valuation.Instrument for YearOnYearInflationSwap with fn setup_expired(
  self,
) {
  self.base.setup_expired()
  self.fair_rate = @base.null()
  self.fair_spread = @base.null()
}

///|
pub impl @swap.Swap for YearOnYearInflationSwap with fn swap_base(self) {
  self.base
}

///|
pub(all) struct YearOnYearInflationSwapArguments {
  mut legs : Array[@core.Leg]
  mut payer : Array[Double]
  mut type_ : @swap.SwapType
  mut nominal : Double
  mut fixed_reset_dates : Array[@time.Date]
  mut fixed_pay_dates : Array[@time.Date]
  mut fixed_coupons : Array[Double]
  mut yoy_reset_dates : Array[@time.Date]
  mut yoy_pay_dates : Array[@time.Date]
  mut yoy_fixing_dates : Array[@time.Date]
  mut yoy_accrual_times : Array[Double]
  mut yoy_spreads : Array[Double]
  mut yoy_coupons : Array[Double]
}

///|
pub fn YearOnYearInflationSwapArguments::new() -> Self {
  {
    legs: [],
    payer: [],
    type_: @swap.Receiver,
    nominal: @base.null(),
    fixed_reset_dates: [],
    fixed_pay_dates: [],
    fixed_coupons: [],
    yoy_reset_dates: [],
    yoy_pay_dates: [],
    yoy_fixing_dates: [],
    yoy_accrual_times: [],
    yoy_spreads: [],
    yoy_coupons: [],
  }
}

///|
pub impl @valuation.PricingEngineArguments for YearOnYearInflationSwapArguments with fn validate(
  self,
) {
  @base.ql_require(
    self.legs.length() == self.payer.length(),
    "number of legs and multipliers differ",
  )
  @base.ql_require(!@base.is_null(self.nominal), "nominal null or not set")
  @base.ql_require(
    self.fixed_reset_dates.length() == self.fixed_pay_dates.length(),
    "number of fixed start dates different from number of fixed payment dates",
  )
  @base.ql_require(
    self.fixed_pay_dates.length() == self.fixed_coupons.length(),
    "number of fixed payment dates different from number of fixed coupon amounts",
  )
  @base.ql_require(
    self.yoy_reset_dates.length() == self.yoy_pay_dates.length(),
    "number of yoy start dates different from number of yoy payment dates",
  )
  @base.ql_require(
    self.yoy_fixing_dates.length() == self.yoy_pay_dates.length(),
    "number of yoy fixing dates different from number of yoy payment dates",
  )
  @base.ql_require(
    self.yoy_accrual_times.length() == self.yoy_pay_dates.length(),
    "number of yoy accrual Times different from number of yoy payment dates",
  )
  @base.ql_require(
    self.yoy_spreads.length() == self.yoy_pay_dates.length(),
    "number of yoy spreads different from number of yoy payment dates",
  )
  @base.ql_require(
    self.yoy_pay_dates.length() == self.yoy_coupons.length(),
    "number of yoy payment dates different from number of yoy coupon amounts",
  )
}

///|
pub fn YearOnYearInflationSwap::setup_arguments(
  self : Self,
  args : YearOnYearInflationSwapArguments,
) -> Unit raise @base.QlError {
  args.legs = self.base.legs.map(leg => leg.copy())
  args.payer = self.base.payer.copy()
  args.type_ = self.type_
  args.nominal = self.nominal
  args.fixed_reset_dates = []
  args.fixed_pay_dates = []
  args.fixed_coupons = []
  args.yoy_reset_dates = []
  args.yoy_pay_dates = []
  args.yoy_fixing_dates = []
  args.yoy_accrual_times = []
  args.yoy_spreads = []
  args.yoy_coupons = []
  for cf in self.base.legs[0] {
    guard @core.CashFlow::as_coupon(cf) is Some(coupon) else {
      @base.ql_fail("expected fixed coupon")
    }
    args.fixed_pay_dates.push(@observe.Event::date(cf))
    args.fixed_reset_dates.push(@core.Coupon::accrual_start_date(coupon))
    args.fixed_coupons.push(@core.CashFlow::amount(cf))
  }
  for cf in self.base.legs[1] {
    guard @inflation_cashflows.as_inflation_coupon(cf) is Some(inflation) else {
      @base.ql_fail("expected inflation coupon")
    }
    guard @inflation_cashflows.InflationCoupon::as_yoy_coupon(inflation)
      is Some(coupon) else {
      @base.ql_fail("expected YoY coupon")
    }
    args.yoy_reset_dates.push(@core.Coupon::accrual_start_date(coupon))
    args.yoy_pay_dates.push(@observe.Event::date(cf))
    args.yoy_fixing_dates.push(
      @inflation_cashflows.InflationCoupon::fixingDate(coupon),
    )
    args.yoy_accrual_times.push(@core.Coupon::accrual_period(coupon))
    args.yoy_spreads.push(
      @inflation_cashflows.YoYInflationCoupon::spread(coupon),
    )
    let amount = @core.CashFlow::amount(cf) catch { _ => @base.null() }
    args.yoy_coupons.push(amount)
  }
}

///|
pub(all) struct YearOnYearInflationSwapResults {
  mut swap_results : @swap.SwapResults
  mut fair_rate : Double
  mut fair_spread : Double
}

///|
pub fn YearOnYearInflationSwapResults::new() -> Self {
  {
    swap_results: @swap.SwapResults::new(),
    fair_rate: @base.null(),
    fair_spread: @base.null(),
  }
}

///|
pub fn YearOnYearInflationSwapResults::reset(self : Self) -> Unit {
  self.swap_results.reset()
  self.fair_rate = @base.null()
  self.fair_spread = @base.null()
}

///|
pub impl @valuation.PricingEngineResults for YearOnYearInflationSwapResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for YearOnYearInflationSwapResults with fn instrument_results(
  self,
) {
  self.swap_results.instrument_results
}

///|
fn YearOnYearInflationSwap::apply_results(
  self : Self,
  results : @swap.SwapResults,
  fair_rate : Double,
  fair_spread : Double,
) -> Unit raise {
  self.base.fetch_base_results(results)
  self.fair_rate = inflation_swap_fair_quote(
    fair_rate,
    self.fixed_rate,
    results.instrument_results.value,
    self.base.leg_bps[0],
  )
  self.fair_spread = inflation_swap_fair_quote(
    fair_spread,
    self.spread,
    results.instrument_results.value,
    self.base.leg_bps[1],
  )
}

///|
pub fn YearOnYearInflationSwap::fetch_results(
  self : Self,
  results : YearOnYearInflationSwapResults,
) -> Unit raise {
  self.apply_results(
    results.swap_results,
    results.fair_rate,
    results.fair_spread,
  )
}

///|
pub impl @swap.Swap for YearOnYearInflationSwap with fn fetch_results(
  self,
  results,
) {
  self.apply_results(results, @base.null(), @base.null())
}

///|
pub(open) trait YearOnYearInflationSwapEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    YearOnYearInflationSwapArguments,
    YearOnYearInflationSwapResults,
  ]
}

///|
pub fn set_year_on_year_inflation_swap_pricing_engine(
  swap : YearOnYearInflationSwap,
  engine : &YearOnYearInflationSwapEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    YearOnYearInflationSwapEngine::core(engine),
    args => swap.setup_arguments(args),
    results => swap.fetch_results(results),
  )
  @valuation.Instrument::set_pricing_engine(swap, Some(binding))
}
