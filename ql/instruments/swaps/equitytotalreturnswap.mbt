// Ported from QuantLib v1.44 ql/instruments/equitytotalreturnswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/equitytotalreturnswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Marcin Rybacki

///|
pub struct EquityTotalReturnSwap {
  priv base : @swap.SwapBase
  priv equity_index : @indexes.EquityIndex
  priv interest_rate_index : &@indexes.InterestRateIndex
  priv type_ : @swap.SwapType
  priv nominal : Double
  priv schedule : @schedules.Schedule
  priv day_counter : @time.DayCounter
  priv margin : Double
  priv gearing : Double
  priv payment_calendar : @time.Calendar
  priv payment_convention : @time.BusinessDayConvention
  priv payment_delay : Int32
}

///|
pub fn EquityTotalReturnSwap::new(
  type_ : @swap.SwapType,
  nominal : Double,
  schedule : @schedules.Schedule,
  equity_index : @indexes.EquityIndex,
  interest_rate_index : @indexes.IborIndex,
  day_counter : @time.DayCounter,
  margin : Double,
  gearing~ : Double = 1.0,
  payment_calendar~ : @time.Calendar = @time.Calendar::new(),
  payment_convention~ : @time.BusinessDayConvention = @time.Unadjusted,
  payment_delay~ : Int32 = 0,
) -> Self raise @base.QlError {
  @base.ql_require(!(nominal < 0.0), "Nominal cannot be negative")
  let calendar = equity_payment_calendar(schedule, payment_calendar)
  let leg = @coupons_swaps.IborLeg::new(schedule, interest_rate_index)
    .with_notional(nominal)
    .with_payment_day_counter(day_counter)
    .with_spread(margin)
    .with_gearing(gearing)
    .with_payment_calendar(calendar)
    .with_payment_adjustment(payment_convention)
    .with_payment_lag(payment_delay)
    .build()
  build_equity_total_return_swap(
    type_, nominal, schedule, equity_index, interest_rate_index, day_counter, margin,
    gearing, calendar, payment_convention, payment_delay, leg,
  )
}

///|
pub fn EquityTotalReturnSwap::with_overnight_index(
  type_ : @swap.SwapType,
  nominal : Double,
  schedule : @schedules.Schedule,
  equity_index : @indexes.EquityIndex,
  interest_rate_index : @indexes.OvernightIndex,
  day_counter : @time.DayCounter,
  margin : Double,
  gearing~ : Double = 1.0,
  payment_calendar~ : @time.Calendar = @time.Calendar::new(),
  payment_convention~ : @time.BusinessDayConvention = @time.Unadjusted,
  payment_delay~ : Int32 = 0,
) -> EquityTotalReturnSwap raise @base.QlError {
  @base.ql_require(!(nominal < 0.0), "Nominal cannot be negative")
  let calendar = equity_payment_calendar(schedule, payment_calendar)
  let leg = @coupons_swaps.OvernightLeg::new(schedule, interest_rate_index)
    .withNotional(nominal)
    .withPaymentDayCounter(day_counter)
    .withSpread(margin)
    .withGearing(gearing)
    .withPaymentCalendar(calendar)
    .withPaymentAdjustment(payment_convention)
    .withPaymentLag(payment_delay)
    .build()
  build_equity_total_return_swap(
    type_, nominal, schedule, equity_index, interest_rate_index, day_counter, margin,
    gearing, calendar, payment_convention, payment_delay, leg,
  )
}

///|
fn equity_payment_calendar(
  schedule : @schedules.Schedule,
  payment_calendar : @time.Calendar,
) -> @time.Calendar raise @base.QlError {
  if payment_calendar.empty() {
    @base.ql_require(
      !schedule.calendar().empty(),
      "Calendar in schedule cannot be empty",
    )
    schedule.calendar()
  } else {
    payment_calendar
  }
}

///|
fn build_equity_total_return_swap(
  type_ : @swap.SwapType,
  nominal : Double,
  schedule : @schedules.Schedule,
  equity_index : @indexes.EquityIndex,
  interest_rate_index : &@indexes.InterestRateIndex,
  day_counter : @time.DayCounter,
  margin : Double,
  gearing : Double,
  payment_calendar : @time.Calendar,
  payment_convention : @time.BusinessDayConvention,
  payment_delay : Int32,
  interest_leg : @core.Leg,
) -> EquityTotalReturnSwap raise @base.QlError {
  let payment_date = payment_calendar.advance(
    schedule.end_date(),
    payment_delay,
    @time.Days,
    convention=payment_convention,
    end_of_month=schedule.end_of_month(),
  )
  let equity_leg : @core.Leg = [
    @pricers.EquityCashFlow::new(
      nominal,
      equity_index,
      schedule.start_date(),
      schedule.end_date(),
      payment_date,
    ),
  ]
  let base = @swap.SwapBase::with_legs(
    [equity_leg, interest_leg],
    match type_ {
      @swap.Payer => [true, false]
      @swap.Receiver => [false, true]
    },
  )
  for flow in equity_leg {
    @observe.Node::register_with(
      base.instrument().node(),
      @observe.Observable::node(flow),
    )
  }
  for flow in interest_leg {
    @observe.Node::register_with(
      base.instrument().node(),
      @observe.Observable::node(flow),
    )
  }
  @observe.Node::register_with(
    base.instrument().node(),
    @observe.Observable::node(equity_index),
  )
  @observe.Node::register_with(
    base.instrument().node(),
    @observe.Observable::node(interest_rate_index),
  )
  {
    base,
    equity_index,
    interest_rate_index,
    type_,
    nominal,
    schedule,
    day_counter,
    margin,
    gearing,
    payment_calendar,
    payment_convention,
    payment_delay,
  }
}

///|
pub fn EquityTotalReturnSwap::type_(self : Self) -> @swap.SwapType {
  self.type_
}

///|
pub fn EquityTotalReturnSwap::nominal(self : Self) -> Double {
  self.nominal
}

///|
pub fn EquityTotalReturnSwap::equityIndex(self : Self) -> @indexes.EquityIndex {
  self.equity_index
}

///|
pub fn EquityTotalReturnSwap::interestRateIndex(
  self : Self,
) -> &@indexes.InterestRateIndex {
  self.interest_rate_index
}

///|
pub fn EquityTotalReturnSwap::schedule(self : Self) -> @schedules.Schedule {
  self.schedule
}

///|
pub fn EquityTotalReturnSwap::dayCounter(self : Self) -> @time.DayCounter {
  self.day_counter
}

///|
pub fn EquityTotalReturnSwap::margin(self : Self) -> Double {
  self.margin
}

///|
pub fn EquityTotalReturnSwap::gearing(self : Self) -> Double {
  self.gearing
}

///|
pub fn EquityTotalReturnSwap::paymentCalendar(self : Self) -> @time.Calendar {
  self.payment_calendar
}

///|
pub fn EquityTotalReturnSwap::paymentConvention(
  self : Self,
) -> @time.BusinessDayConvention {
  self.payment_convention
}

///|
pub fn EquityTotalReturnSwap::paymentDelay(self : Self) -> Int32 {
  self.payment_delay
}

///|
pub fn EquityTotalReturnSwap::equityLeg(
  self : Self,
) -> @core.Leg raise @base.QlError {
  @base.ql_wrap(() => @swap.Swap::leg(self, 0))
}

///|
pub fn EquityTotalReturnSwap::interestRateLeg(
  self : Self,
) -> @core.Leg raise @base.QlError {
  @base.ql_wrap(() => @swap.Swap::leg(self, 1))
}

///|
pub fn EquityTotalReturnSwap::equityLegNPV(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  @base.ql_wrap(() => @swap.Swap::leg_npv(self, 0))
}

///|
pub fn EquityTotalReturnSwap::interestRateLegNPV(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  @base.ql_wrap(() => @swap.Swap::leg_npv(self, 1))
}

///|
pub fn EquityTotalReturnSwap::fairMargin(
  self : Self,
) -> Double raise @base.QlError {
  let equity_npv = self.equityLegNPV()
  let interest_npv = self.interestRateLegNPV()
  let interest_bps = @base.ql_wrap(() => @swap.Swap::leg_bps(self, 1)) / 1.0e-4
  let ex_margin_npv = interest_npv - self.margin * interest_bps
  -(equity_npv + ex_margin_npv) / interest_bps
}

///|
pub impl @observe.Observable for EquityTotalReturnSwap with fn node(self) {
  self.base.instrument().node()
}

///|
pub impl @valuation.Instrument for EquityTotalReturnSwap with fn base(self) {
  self.base.instrument()
}

///|
pub impl @valuation.Instrument for EquityTotalReturnSwap with fn is_expired(
  self,
) raise {
  self.base.is_expired()
}

///|
pub impl @valuation.Instrument for EquityTotalReturnSwap with fn setup_expired(
  self,
) {
  self.base.setup_expired()
}

///|
pub impl @valuation.Instrument for EquityTotalReturnSwap with fn deep_update(
  self,
) {
  self.base.deep_update(self)
}

///|
pub impl @swap.Swap for EquityTotalReturnSwap with fn swap_base(self) {
  self.base
}
