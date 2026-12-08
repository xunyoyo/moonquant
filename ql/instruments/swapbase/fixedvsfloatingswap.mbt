// Ported from QuantLib v1.44 ql/instruments/fixedvsfloatingswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/fixedvsfloatingswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2006, 2008 Ferdinando Ametrano
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// Pricing-engine arguments for a fixed versus floating swap.
pub(all) struct FixedVsFloatingSwapArguments {
  mut legs : Array[@core.Leg]
  mut payer : Array[Double]
  mut swap_type : SwapType
  mut nominal : Double
  mut fixed_nominals : Array[Double]
  mut fixed_reset_dates : Array[@time.Date]
  mut fixed_pay_dates : Array[@time.Date]
  mut floating_nominals : Array[Double]
  mut floating_accrual_times : Array[Double]
  mut floating_reset_dates : Array[@time.Date]
  mut floating_fixing_dates : Array[@time.Date]
  mut floating_pay_dates : Array[@time.Date]
  mut fixed_coupons : Array[Double]
  mut floating_spreads : Array[Double]
  mut floating_coupons : Array[Double]
}

///|
pub fn FixedVsFloatingSwapArguments::new() -> Self {
  {
    legs: [],
    payer: [],
    swap_type: Receiver,
    nominal: @base.null(),
    fixed_nominals: [],
    fixed_reset_dates: [],
    fixed_pay_dates: [],
    floating_nominals: [],
    floating_accrual_times: [],
    floating_reset_dates: [],
    floating_fixing_dates: [],
    floating_pay_dates: [],
    fixed_coupons: [],
    floating_spreads: [],
    floating_coupons: [],
  }
}

///|
pub impl @valuation.PricingEngineArguments for FixedVsFloatingSwapArguments with fn validate(
  self,
) raise {
  @valuation.PricingEngineArguments::validate({
    legs: self.legs,
    payer: self.payer,
  })
  let fixed_count = self.fixed_pay_dates.length()
  @base.ql_require(
    self.fixed_nominals.length() == fixed_count,
    "number of fixed nominals different from number of fixed payment dates",
  )
  @base.ql_require(
    self.fixed_reset_dates.length() == fixed_count,
    "number of fixed start dates different from number of fixed payment dates",
  )
  @base.ql_require(
    self.fixed_coupons.length() == fixed_count,
    "number of fixed payment dates different from number of fixed coupon amounts",
  )
  let floating_count = self.floating_pay_dates.length()
  @base.ql_require(
    self.floating_nominals.length() == floating_count,
    "number of floating nominals different from number of floating payment dates",
  )
  @base.ql_require(
    self.floating_reset_dates.length() == floating_count,
    "number of floating start dates different from number of floating payment dates",
  )
  @base.ql_require(
    self.floating_fixing_dates.length() == floating_count,
    "number of floating fixing dates different from number of floating payment dates",
  )
  @base.ql_require(
    self.floating_accrual_times.length() == floating_count,
    "number of floating accrual Times different from number of floating payment dates",
  )
  @base.ql_require(
    self.floating_spreads.length() == floating_count,
    "number of floating spreads different from number of floating payment dates",
  )
  @base.ql_require(
    self.floating_coupons.length() == floating_count,
    "number of floating payment dates different from number of floating coupon amounts",
  )
}

///|
/// Engine results that add fair rate and spread to the standard swap results.
pub(all) struct FixedVsFloatingSwapResults {
  mut swap_results : SwapResults
  mut fair_rate : Double
  mut fair_spread : Double
}

///|
pub fn FixedVsFloatingSwapResults::new() -> Self {
  {
    swap_results: SwapResults::new(),
    fair_rate: @base.null(),
    fair_spread: @base.null(),
  }
}

///|
pub fn FixedVsFloatingSwapResults::reset(self : Self) -> Unit {
  self.swap_results.reset()
  self.fair_rate = @base.null()
  self.fair_spread = @base.null()
}

///|
pub impl @valuation.PricingEngineResults for FixedVsFloatingSwapResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for FixedVsFloatingSwapResults with fn instrument_results(
  self,
) {
  self.swap_results.instrument_results
}

///|
/// Protected state for C++ FixedVsFloatingSwap. Implementations supply the
/// floating-leg-specific engine arguments through the required hook below.
pub(all) struct FixedVsFloatingSwapBase {
  mut swap_base : SwapBase
  swap_type : SwapType
  fixed_nominals : Array[Double]
  fixed_schedule : @schedules.Schedule
  fixed_rate : Double
  fixed_day_count : @time.DayCounter
  floating_nominals : Array[Double]
  floating_schedule : @schedules.Schedule
  ibor_index : @indexes.IborIndex
  spread : Double
  floating_day_count : @time.DayCounter
  payment_convention : @time.BusinessDayConvention
  payment_lag : Int32
  payment_calendar : @time.Calendar
  mut fair_rate : Double
  mut fair_spread : Double
  constant_nominals : Bool
  same_nominals : Bool
}

///|
/// Constructs the fixed leg and swap state. The C++ class is abstract and
/// derived implementations supply the floating leg and argument hook.
pub fn FixedVsFloatingSwapBase::new(
  swap_type : SwapType,
  fixed_nominals : Array[Double],
  fixed_schedule : @schedules.Schedule,
  fixed_rate : Double,
  fixed_day_count : @time.DayCounter,
  floating_nominals : Array[Double],
  floating_schedule : @schedules.Schedule,
  ibor_index : @indexes.IborIndex,
  spread : Double,
  floating_day_count : @time.DayCounter,
  payment_convention? : @time.BusinessDayConvention,
  payment_lag? : Int32,
  payment_calendar? : @time.Calendar,
) -> Self raise @base.QlError {
  let fixed_nominals = fixed_nominals.copy()
  let floating_nominals = floating_nominals.copy()
  let fixed_day_count = if fixed_day_count.empty() {
    @indexes.InterestRateIndex::day_counter(ibor_index)
  } else {
    fixed_day_count
  }
  let payment_convention = payment_convention.unwrap_or(
    floating_schedule.business_day_convention(),
  )
  let requested_payment_calendar = payment_calendar.unwrap_or(
    @time.Calendar::new(),
  )
  let actual_payment_calendar = if requested_payment_calendar.empty() {
    fixed_schedule.calendar()
  } else {
    requested_payment_calendar
  }
  let fixed_leg = @core.FixedRateLeg::new(fixed_schedule)
    .with_notionals(fixed_nominals)
    .with_coupon_rate(fixed_rate, fixed_day_count)
    .with_payment_adjustment(payment_convention)
    .with_payment_lag(payment_lag.unwrap_or(0))
    .with_payment_calendar(actual_payment_calendar)
    .build()
  let swap_base = SwapBase::with_number_of_legs(2)
  swap_base.legs[0] = fixed_leg
  swap_base.payer[0] = match swap_type {
    Payer => -1.0
    Receiver => 1.0
  }
  swap_base.payer[1] = -swap_base.payer[0]
  register_legs(swap_base.instrument(), swap_base.legs)
  let same_nominals = fixed_nominals == floating_nominals
  let mut constant_nominals = same_nominals
  if same_nominals {
    let front = fixed_nominals[0]
    for value in fixed_nominals {
      if value != front {
        constant_nominals = false
        break
      }
    }
  }
  {
    swap_base,
    swap_type,
    fixed_nominals,
    fixed_schedule,
    fixed_rate,
    fixed_day_count,
    floating_nominals,
    floating_schedule,
    ibor_index,
    spread,
    floating_day_count,
    payment_convention,
    payment_lag: payment_lag.unwrap_or(0),
    payment_calendar: requested_payment_calendar,
    fair_rate: @base.null(),
    fair_spread: @base.null(),
    constant_nominals,
    same_nominals,
  }
}

///|
/// Open behavior corresponding to the abstract C++ FixedVsFloatingSwap.
/// Implement Swap::fetch_results by delegating to FixedVsFloatingSwapBase::fetch_results
/// and Instrument::setup_expired by delegating to FixedVsFloatingSwapBase::setup_expired (K0055).
pub(open) trait FixedVsFloatingSwap: Swap {
  fn fixed_vs_floating_base(Self) -> FixedVsFloatingSwapBase
  fn setup_floating_arguments(Self, FixedVsFloatingSwapArguments) -> Unit raise
  fn type_(Self) -> SwapType = _
  fn nominal(Self) -> Double raise = _
  fn nominals(Self) -> Array[Double] raise = _
  fn fixed_nominals(Self) -> Array[Double] = _
  fn fixed_schedule(Self) -> @schedules.Schedule = _
  fn fixed_rate(Self) -> Double = _
  fn fixed_day_count(Self) -> @time.DayCounter = _
  fn floating_nominals(Self) -> Array[Double] = _
  fn floating_schedule(Self) -> @schedules.Schedule = _
  fn ibor_index(Self) -> @indexes.IborIndex = _
  fn spread(Self) -> Double = _
  fn floating_day_count(Self) -> @time.DayCounter = _
  fn payment_convention(Self) -> @time.BusinessDayConvention = _
  fn payment_lag(Self) -> Int32 = _
  fn payment_calendar(Self) -> @time.Calendar = _
  fn fixed_leg(Self) -> @core.Leg = _
  fn floating_leg(Self) -> @core.Leg = _
  fn fixed_leg_bps(Self) -> Double raise = _
  fn fixed_leg_npv(Self) -> Double raise = _
  fn floating_leg_bps(Self) -> Double raise = _
  fn floating_leg_npv(Self) -> Double raise = _
  fn fair_rate(Self) -> Double raise = _
  fn fair_spread(Self) -> Double raise = _
  fn setup_fixed_vs_floating_arguments(Self, FixedVsFloatingSwapArguments) -> Unit raise = _
  fn fetch_fixed_vs_floating_results(Self, FixedVsFloatingSwapResults) -> Unit raise = _
}

///|
pub fn FixedVsFloatingSwapBase::setup_expired(self : Self) -> Unit {
  self.swap_base.setup_expired()
  self.fair_rate = @base.null()
  self.fair_spread = @base.null()
}

///|
impl FixedVsFloatingSwap with fn type_(self) -> SwapType {
  self.fixed_vs_floating_base().swap_type
}

///|
impl FixedVsFloatingSwap with fn nominal(self) -> Double raise {
  let base = self.fixed_vs_floating_base()
  @base.ql_require(base.constant_nominals, "nominal is not constant")
  base.fixed_nominals[0]
}

///|
impl FixedVsFloatingSwap with fn nominals(self) -> Array[Double] raise {
  let base = self.fixed_vs_floating_base()
  @base.ql_require(
    base.same_nominals,
    "different nominals on fixed and floating leg",
  )
  base.fixed_nominals.copy()
}

///|
impl FixedVsFloatingSwap with fn fixed_nominals(self) -> Array[Double] {
  self.fixed_vs_floating_base().fixed_nominals.copy()
}

///|
impl FixedVsFloatingSwap with fn fixed_schedule(self) -> @schedules.Schedule {
  self.fixed_vs_floating_base().fixed_schedule
}

///|
impl FixedVsFloatingSwap with fn fixed_rate(self) -> Double {
  self.fixed_vs_floating_base().fixed_rate
}

///|
impl FixedVsFloatingSwap with fn fixed_day_count(self) -> @time.DayCounter {
  self.fixed_vs_floating_base().fixed_day_count
}

///|
impl FixedVsFloatingSwap with fn floating_nominals(self) -> Array[Double] {
  self.fixed_vs_floating_base().floating_nominals.copy()
}

///|
impl FixedVsFloatingSwap with fn floating_schedule(self) -> @schedules.Schedule {
  self.fixed_vs_floating_base().floating_schedule
}

///|
impl FixedVsFloatingSwap with fn ibor_index(self) -> @indexes.IborIndex {
  self.fixed_vs_floating_base().ibor_index
}

///|
impl FixedVsFloatingSwap with fn spread(self) -> Double {
  self.fixed_vs_floating_base().spread
}

///|
impl FixedVsFloatingSwap with fn floating_day_count(self) -> @time.DayCounter {
  self.fixed_vs_floating_base().floating_day_count
}

///|
impl FixedVsFloatingSwap with fn payment_convention(self) -> @time.BusinessDayConvention {
  self.fixed_vs_floating_base().payment_convention
}

///|
impl FixedVsFloatingSwap with fn payment_lag(self) -> Int32 {
  self.fixed_vs_floating_base().payment_lag
}

///|
impl FixedVsFloatingSwap with fn payment_calendar(self) -> @time.Calendar {
  self.fixed_vs_floating_base().payment_calendar
}

///|
impl FixedVsFloatingSwap with fn fixed_leg(self) -> @core.Leg {
  self.fixed_vs_floating_base().swap_base.legs[0].copy()
}

///|
impl FixedVsFloatingSwap with fn floating_leg(self) -> @core.Leg {
  self.fixed_vs_floating_base().swap_base.legs[1].copy()
}

///|
impl FixedVsFloatingSwap with fn fixed_leg_bps(self) -> Double raise {
  Swap::leg_bps(self, 0)
}

///|
impl FixedVsFloatingSwap with fn fixed_leg_npv(self) -> Double raise {
  Swap::leg_npv(self, 0)
}

///|
impl FixedVsFloatingSwap with fn floating_leg_bps(self) -> Double raise {
  Swap::leg_bps(self, 1)
}

///|
impl FixedVsFloatingSwap with fn floating_leg_npv(self) -> Double raise {
  Swap::leg_npv(self, 1)
}

///|
impl FixedVsFloatingSwap with fn fair_rate(self) -> Double raise {
  @valuation.Instrument::calculate(self)
  let value = self.fixed_vs_floating_base().fair_rate
  @base.ql_require(!@base.is_null(value), "result not available")
  value
}

///|
impl FixedVsFloatingSwap with fn fair_spread(self) -> Double raise {
  @valuation.Instrument::calculate(self)
  let value = self.fixed_vs_floating_base().fair_spread
  @base.ql_require(!@base.is_null(value), "result not available")
  value
}

///|
impl FixedVsFloatingSwap with fn setup_fixed_vs_floating_arguments(
  self,
  arguments : FixedVsFloatingSwapArguments,
) -> Unit raise {
  let swap_arguments = SwapArguments::new()
  Swap::setup_arguments(self, swap_arguments)
  arguments.legs = swap_arguments.legs
  arguments.payer = swap_arguments.payer
  arguments.swap_type = FixedVsFloatingSwap::type_(self)
  let base = self.fixed_vs_floating_base()
  arguments.nominal = if base.constant_nominals {
    FixedVsFloatingSwap::nominal(self)
  } else {
    @base.null()
  }
  let fixed_leg = FixedVsFloatingSwap::fixed_leg(self)
  let count = fixed_leg.length()
  arguments.fixed_reset_dates = Array::make(count, Default::default())
  arguments.fixed_pay_dates = Array::make(count, Default::default())
  arguments.fixed_coupons = Array::make(count, 0.0)
  arguments.fixed_nominals = Array::make(count, 0.0)
  for index in 0..<count {
    let coupon = match @core.CashFlow::as_coupon(fixed_leg[index]) {
      Some(coupon) => coupon
      None => @base.ql_fail("fixed leg cash flow is not a coupon")
    }
    arguments.fixed_pay_dates[index] = @observe.Event::date(coupon)
    arguments.fixed_reset_dates[index] = @core.Coupon::accrual_start_date(
      coupon,
    )
    arguments.fixed_coupons[index] = @core.CashFlow::amount(coupon)
    arguments.fixed_nominals[index] = @core.Coupon::nominal(coupon)
  }
  FixedVsFloatingSwap::setup_floating_arguments(self, arguments)
}

///|
impl FixedVsFloatingSwap with fn fetch_fixed_vs_floating_results(
  self,
  results : FixedVsFloatingSwapResults,
) -> Unit raise {
  self
  .fixed_vs_floating_base()
  .fetch_with_fair_values(
    results.swap_results,
    results.fair_rate,
    results.fair_spread,
  )
}

///|
/// Implementation of the C++ fetchResults override for a regular SwapEngine.
pub fn FixedVsFloatingSwapBase::fetch_results(
  self : Self,
  results : SwapResults,
) -> Unit raise {
  self.fetch_with_fair_values(results, @base.null(), @base.null())
}

///|
fn FixedVsFloatingSwapBase::fetch_with_fair_values(
  self : Self,
  results : SwapResults,
  fair_rate : Double,
  fair_spread : Double,
) -> Unit raise {
  self.swap_base.fetch_base_results(results)
  self.fair_rate = fair_rate
  self.fair_spread = fair_spread
  if @base.is_null(self.fair_rate) &&
    self.swap_base.leg_bps[0] is Some(bps) &&
    bps != 0.0 {
    let npv = results.instrument_results.value.unwrap_or(@base.null())
    self.fair_rate = self.fixed_rate - npv / (bps / 1.0e-4)
  }
  if @base.is_null(self.fair_spread) &&
    self.swap_base.leg_bps[1] is Some(bps) &&
    bps != 0.0 {
    let npv = results.instrument_results.value.unwrap_or(@base.null())
    self.fair_spread = self.spread - npv / (bps / 1.0e-4)
  }
}

///|
/// The typed engine family corresponding to C++ FixedVsFloatingSwap::engine.
pub(open) trait FixedVsFloatingSwapEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    FixedVsFloatingSwapArguments,
    FixedVsFloatingSwapResults,
  ]
}

///|
/// Binds an engine with fixed-versus-floating swap arguments and results.
/// EngineBinding uses the typed engine family for the C++ casts (K0035).
pub fn set_fixed_vs_floating_swap_pricing_engine(
  swap : &FixedVsFloatingSwap,
  engine : &FixedVsFloatingSwapEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    FixedVsFloatingSwapEngine::core(engine),
    arguments => {
      FixedVsFloatingSwap::setup_fixed_vs_floating_arguments(swap, arguments)
    },
    results => {
      FixedVsFloatingSwap::fetch_fixed_vs_floating_results(swap, results)
    },
  )
  @valuation.Instrument::set_pricing_engine(swap, Some(binding))
}
