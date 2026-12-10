// Ported from QuantLib v1.44 ql/instruments/cpiswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/cpiswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2009, 2011 Chris Kenyon
// Copyright (C) 2009 StatPro Italia srl

///|
pub struct CPISwap {
  priv base : @swap.SwapBase
  priv type_ : @swap.SwapType
  priv nominal : Double
  priv subtract_inflation_nominal : Bool
  priv spread : Double
  priv float_day_count : @time.DayCounter
  priv float_schedule : @schedules.Schedule
  priv float_payment_roll : @time.BusinessDayConvention
  priv fixing_days : Int32
  priv float_index : @indexes.IborIndex
  priv fixed_rate : Double
  priv base_cpi : Double
  priv fixed_day_count : @time.DayCounter
  priv fixed_schedule : @schedules.Schedule
  priv fixed_payment_roll : @time.BusinessDayConvention
  priv observation_lag : @time.Period
  priv fixed_index : @inflation_index.ZeroInflationIndex
  priv observation_interpolation : @inflation_index.InterpolationType
  priv inflation_nominal : Double
  priv mut fair_rate : Double
  priv mut fair_spread : Double
}

///|
pub fn CPISwap::new(
  type_ : @swap.SwapType,
  nominal : Double,
  subtract_inflation_nominal : Bool,
  spread : Double,
  float_day_count : @time.DayCounter,
  float_schedule : @schedules.Schedule,
  float_payment_roll : @time.BusinessDayConvention,
  fixing_days : Int32,
  float_index : @indexes.IborIndex,
  fixed_rate : Double,
  base_cpi : Double,
  fixed_day_count : @time.DayCounter,
  fixed_schedule : @schedules.Schedule,
  fixed_payment_roll : @time.BusinessDayConvention,
  observation_lag : @time.Period,
  fixed_index : @inflation_index.ZeroInflationIndex,
  observation_interpolation~ : @inflation_index.InterpolationType = @inflation_index.Flat,
  inflation_nominal~ : Double = @base.null(),
) -> Self raise @base.QlError {
  @base.ql_require(!float_schedule.empty(), "empty float schedule")
  @base.ql_require(!fixed_schedule.empty(), "empty fixed schedule")
  let inflation_nominal = if @base.is_null(inflation_nominal) {
    nominal
  } else {
    inflation_nominal
  }
  let floating_leg : @core.Leg = if float_schedule.size() > 1 {
    @coupons_swaps.IborLeg::new(float_schedule, float_index)
    .with_notional(nominal)
    .with_spread(spread)
    .with_payment_day_counter(float_day_count)
    .with_payment_adjustment(float_payment_roll)
    .with_fixing_days(fixing_days)
    .build()
  } else {
    []
  }
  if float_schedule.size() == 1 ||
    !subtract_inflation_nominal ||
    (nominal - inflation_nominal).abs() > 0.00001 {
    let payment = if float_schedule.size() == 1 {
      float_schedule
      .calendar()
      .adjust(float_schedule.front(), convention=float_payment_roll)
    } else {
      @observe.Event::date(floating_leg[floating_leg.length() - 1])
    }
    let amount = if subtract_inflation_nominal {
      nominal - inflation_nominal
    } else {
      nominal
    }
    floating_leg.push(@core.SimpleCashFlow::new(amount, payment))
  }
  let indexed_leg = @inflation_cashflows.CPILeg::new(
      fixed_schedule,
      fixed_index,
      base_cpi,
      observation_lag.copy(),
    )
    .withNotionals(inflation_nominal)
    .withFixedRates(fixed_rate)
    .withPaymentDayCounter(fixed_day_count)
    .withPaymentAdjustment(fixed_payment_roll)
    .withObservationInterpolation(observation_interpolation)
    .withSubtractInflationNominal(subtract_inflation_nominal)
    .build()
  let base = @swap.SwapBase::with_legs([indexed_leg, floating_leg], [
    type_ == @swap.Receiver,
    type_ == @swap.Payer,
  ])
  {
    base,
    type_,
    nominal,
    subtract_inflation_nominal,
    spread,
    float_day_count,
    float_schedule,
    float_payment_roll,
    fixing_days,
    float_index,
    fixed_rate,
    base_cpi,
    fixed_day_count,
    fixed_schedule,
    fixed_payment_roll,
    observation_lag: observation_lag.copy(),
    fixed_index,
    observation_interpolation,
    inflation_nominal,
    fair_rate: @base.null(),
    fair_spread: @base.null(),
  }
}

///|
pub fn CPISwap::type_(self : Self) -> @swap.SwapType {
  self.type_
}

///|
pub fn CPISwap::nominal(self : Self) -> Double {
  self.nominal
}

///|
pub fn CPISwap::subtractInflationNominal(self : Self) -> Bool {
  self.subtract_inflation_nominal
}

///|
pub fn CPISwap::spread(self : Self) -> Double {
  self.spread
}

///|
pub fn CPISwap::floatDayCount(self : Self) -> @time.DayCounter {
  self.float_day_count
}

///|
pub fn CPISwap::floatSchedule(self : Self) -> @schedules.Schedule {
  self.float_schedule
}

///|
pub fn CPISwap::floatPaymentRoll(self : Self) -> @time.BusinessDayConvention {
  self.float_payment_roll
}

///|
pub fn CPISwap::fixingDays(self : Self) -> Int32 {
  self.fixing_days
}

///|
pub fn CPISwap::floatIndex(self : Self) -> @indexes.IborIndex {
  self.float_index
}

///|
pub fn CPISwap::fixedRate(self : Self) -> Double {
  self.fixed_rate
}

///|
pub fn CPISwap::baseCPI(self : Self) -> Double {
  self.base_cpi
}

///|
pub fn CPISwap::fixedDayCount(self : Self) -> @time.DayCounter {
  self.fixed_day_count
}

///|
pub fn CPISwap::fixedSchedule(self : Self) -> @schedules.Schedule {
  self.fixed_schedule
}

///|
pub fn CPISwap::fixedPaymentRoll(self : Self) -> @time.BusinessDayConvention {
  self.fixed_payment_roll
}

///|
pub fn CPISwap::observationLag(self : Self) -> @time.Period {
  self.observation_lag.copy()
}

///|
pub fn CPISwap::fixedIndex(self : Self) -> @inflation_index.ZeroInflationIndex {
  self.fixed_index
}

///|
pub fn CPISwap::observationInterpolation(
  self : Self,
) -> @inflation_index.InterpolationType {
  self.observation_interpolation
}

///|
pub fn CPISwap::inflationNominal(self : Self) -> Double {
  self.inflation_nominal
}

///|
pub fn CPISwap::cpiLeg(self : Self) -> @core.Leg {
  self.base.legs[0].copy()
}

///|
pub fn CPISwap::floatLeg(self : Self) -> @core.Leg {
  self.base.legs[1].copy()
}

///|
pub fn CPISwap::fixedLegNPV(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  checked_swap_result(self.base.leg_npv[0])
}

///|
pub fn CPISwap::floatLegNPV(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  checked_swap_result(self.base.leg_npv[1])
}

///|
pub fn CPISwap::fairRate(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  checked_swap_result(Some(self.fair_rate))
}

///|
pub fn CPISwap::fairSpread(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  checked_swap_result(Some(self.fair_spread))
}

///|
pub impl @observe.Observable for CPISwap with fn node(self) {
  self.base.instrument().node()
}

///|
pub impl @valuation.Instrument for CPISwap with fn base(self) {
  self.base.instrument()
}

///|
pub impl @valuation.Instrument for CPISwap with fn is_expired(self) {
  self.base.is_expired()
}

///|
pub impl @valuation.Instrument for CPISwap with fn deep_update(self) {
  self.base.deep_update(self)
}

///|
pub impl @valuation.Instrument for CPISwap with fn setup_expired(self) {
  self.base.setup_expired()
  self.fair_rate = @base.null()
  self.fair_spread = @base.null()
}

///|
pub impl @swap.Swap for CPISwap with fn swap_base(self) {
  self.base
}

///|
pub(all) struct CPISwapArguments {
  mut legs : Array[@core.Leg]
  mut payer : Array[Double]
  mut type_ : @swap.SwapType
  mut nominal : Double
}

///|
pub fn CPISwapArguments::new() -> Self {
  { legs: [], payer: [], type_: @swap.Receiver, nominal: @base.null(), }
}

///|
pub impl @valuation.PricingEngineArguments for CPISwapArguments with fn validate(
  self,
) {
  @base.ql_require(
    self.legs.length() == self.payer.length(),
    "number of legs and multipliers differ",
  )
}

///|
pub fn CPISwap::setup_arguments(self : Self, args : CPISwapArguments) -> Unit {
  args.legs = self.base.legs.map(leg => leg.copy())
  args.payer = self.base.payer.copy()
  // QuantLib only copies the Swap arguments, even for the specialized engine.
}

///|
pub(all) struct CPISwapResults {
  mut swap_results : @swap.SwapResults
  mut fair_rate : Double
  mut fair_spread : Double
}

///|
pub fn CPISwapResults::new() -> Self {
  {
    swap_results: @swap.SwapResults::new(),
    fair_rate: @base.null(),
    fair_spread: @base.null(),
  }
}

///|
pub fn CPISwapResults::reset(self : Self) -> Unit {
  self.swap_results.reset()
  self.fair_rate = @base.null()
  self.fair_spread = @base.null()
}

///|
pub impl @valuation.PricingEngineResults for CPISwapResults with fn reset(self) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for CPISwapResults with fn instrument_results(
  self,
) {
  self.swap_results.instrument_results
}

///|
fn CPISwap::apply_results(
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
pub fn CPISwap::fetch_results(
  self : Self,
  results : CPISwapResults,
) -> Unit raise {
  self.apply_results(
    results.swap_results,
    results.fair_rate,
    results.fair_spread,
  )
}

///|
pub impl @swap.Swap for CPISwap with fn fetch_results(self, results) {
  self.apply_results(results, @base.null(), @base.null())
}

///|
pub(open) trait CPISwapEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[CPISwapArguments, CPISwapResults]
}

///|
pub fn set_cpi_swap_pricing_engine(
  swap : CPISwap,
  engine : &CPISwapEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    CPISwapEngine::core(engine),
    args => swap.setup_arguments(args),
    results => swap.fetch_results(results),
  )
  @valuation.Instrument::set_pricing_engine(swap, Some(binding))
}

///|
fn inflation_swap_fair_quote(
  engine_quote : Double,
  quote : Double,
  npv : Double?,
  bps : Double?,
) -> Double {
  if @base.is_null(engine_quote) &&
    bps is Some(sensitivity) &&
    !@base.is_null(sensitivity) &&
    sensitivity != 0.0 {
    quote - npv.unwrap_or(@base.null()) / (sensitivity / 1.0e-4)
  } else {
    engine_quote
  }
}
