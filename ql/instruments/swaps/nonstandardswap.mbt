// Ported from QuantLib v1.44 ql/instruments/nonstandardswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/nonstandardswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013, 2016 Peter Caspers
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// A fixed versus floating swap with period-dependent notionals and rates.
pub struct NonstandardSwap {
  priv swap_base : @swap.SwapBase
  priv swap_type : @swap.SwapType
  priv fixed_nominal : Array[Double]
  priv floating_nominal : Array[Double]
  priv fixed_schedule : @schedules.Schedule
  priv fixed_rate : Array[Double]
  priv fixed_day_count : @time.DayCounter
  priv floating_schedule : @schedules.Schedule
  priv ibor_index : @indexes.IborIndex
  priv gearings : Array[Double]
  priv spreads : Array[Double]
  priv single_spread_and_gearing : Bool
  priv floating_day_count : @time.DayCounter
  priv payment_convention : @time.BusinessDayConvention
  priv payment_lag : Int32
  priv payment_calendar : @time.Calendar
}

///|
/// Converts a constant-notional fixed versus floating swap using its conventions.
pub fn NonstandardSwap::from_vanilla(
  source : &@swap.FixedVsFloatingSwap,
) -> Self raise {
  let swap_type = @swap.FixedVsFloatingSwap::type_(source)
  let fixed_count = @swap.FixedVsFloatingSwap::fixed_leg(source).length()
  let nominal = @swap.FixedVsFloatingSwap::nominal(source)
  let floating_count = @swap.FixedVsFloatingSwap::floating_leg(source).length()
  NonstandardSwap::build(
    swap_type,
    Array::make(fixed_count, nominal),
    Array::make(floating_count, nominal),
    @swap.FixedVsFloatingSwap::fixed_schedule(source),
    Array::make(fixed_count, @swap.FixedVsFloatingSwap::fixed_rate(source)),
    @swap.FixedVsFloatingSwap::fixed_day_count(source),
    @swap.FixedVsFloatingSwap::floating_schedule(source),
    @swap.FixedVsFloatingSwap::ibor_index(source),
    Array::make(floating_count, 1.0),
    Array::make(floating_count, @swap.FixedVsFloatingSwap::spread(source)),
    @swap.FixedVsFloatingSwap::floating_day_count(source),
    single_spread_and_gearing=true,
    intermediate_capital_exchange=false,
    final_capital_exchange=false,
    payment_convention=@swap.FixedVsFloatingSwap::payment_convention(source),
    payment_lag=@swap.FixedVsFloatingSwap::payment_lag(source),
    payment_calendar=@swap.FixedVsFloatingSwap::payment_calendar(source),
    overnight_source=@coupons_swaps.as_overnight_indexed_swap(source),
  )
}

///|
pub fn NonstandardSwap::new(
  swap_type : @swap.SwapType,
  fixed_nominal : Array[Double],
  floating_nominal : Array[Double],
  fixed_schedule : @schedules.Schedule,
  fixed_rate : Array[Double],
  fixed_day_count : @time.DayCounter,
  floating_schedule : @schedules.Schedule,
  ibor_index : @indexes.IborIndex,
  gearing : Double,
  spread : Double,
  floating_day_count : @time.DayCounter,
  intermediate_capital_exchange~ : Bool = false,
  final_capital_exchange~ : Bool = false,
  payment_convention? : @time.BusinessDayConvention,
  payment_lag~ : Int32 = 0,
  payment_calendar~ : @time.Calendar = @time.Calendar::new(),
) -> Self raise @base.QlError {
  NonstandardSwap::build(
    swap_type,
    fixed_nominal,
    floating_nominal,
    fixed_schedule,
    fixed_rate,
    fixed_day_count,
    floating_schedule,
    ibor_index,
    Array::make(floating_nominal.length(), gearing),
    Array::make(floating_nominal.length(), spread),
    floating_day_count,
    single_spread_and_gearing=true,
    intermediate_capital_exchange~,
    final_capital_exchange~,
    payment_convention=payment_convention.unwrap_or(
      floating_schedule.business_day_convention(),
    ),
    payment_lag~,
    payment_calendar~,
    overnight_source=None,
  )
}

///|
pub fn NonstandardSwap::with_gearings_and_spreads(
  swap_type : @swap.SwapType,
  fixed_nominal : Array[Double],
  floating_nominal : Array[Double],
  fixed_schedule : @schedules.Schedule,
  fixed_rate : Array[Double],
  fixed_day_count : @time.DayCounter,
  floating_schedule : @schedules.Schedule,
  ibor_index : @indexes.IborIndex,
  gearings : Array[Double],
  spreads : Array[Double],
  floating_day_count : @time.DayCounter,
  intermediate_capital_exchange~ : Bool = false,
  final_capital_exchange~ : Bool = false,
  payment_convention? : @time.BusinessDayConvention,
  payment_lag~ : Int32 = 0,
  payment_calendar~ : @time.Calendar = @time.Calendar::new(),
) -> Self raise @base.QlError {
  NonstandardSwap::build(
    swap_type,
    fixed_nominal,
    floating_nominal,
    fixed_schedule,
    fixed_rate,
    fixed_day_count,
    floating_schedule,
    ibor_index,
    gearings,
    spreads,
    floating_day_count,
    single_spread_and_gearing=false,
    intermediate_capital_exchange~,
    final_capital_exchange~,
    payment_convention=payment_convention.unwrap_or(
      floating_schedule.business_day_convention(),
    ),
    payment_lag~,
    payment_calendar~,
    overnight_source=None,
  )
}

///|
fn NonstandardSwap::build(
  swap_type : @swap.SwapType,
  fixed_nominal : Array[Double],
  floating_nominal : Array[Double],
  fixed_schedule : @schedules.Schedule,
  fixed_rate : Array[Double],
  fixed_day_count : @time.DayCounter,
  floating_schedule : @schedules.Schedule,
  ibor_index : @indexes.IborIndex,
  gearings : Array[Double],
  spreads : Array[Double],
  floating_day_count : @time.DayCounter,
  single_spread_and_gearing~ : Bool,
  intermediate_capital_exchange~ : Bool,
  final_capital_exchange~ : Bool,
  payment_convention~ : @time.BusinessDayConvention,
  payment_lag~ : Int32,
  payment_calendar~ : @time.Calendar,
  overnight_source~ : @coupons_swaps.OvernightIndexedSwap?,
) -> Self raise @base.QlError {
  let fixed_count = fixed_nominal.length()
  let floating_count = floating_nominal.length()
  @base.ql_require(
    fixed_count == fixed_rate.length(),
    "Fixed nominal size (\{fixed_count}) does not match fixed rate size (\{fixed_rate.length()})",
  )
  @base.ql_require(
    fixed_count == fixed_schedule.size() - 1,
    "Fixed nominal size (\{fixed_count}) does not match schedule size (\{fixed_schedule.size()}) - 1",
  )
  @base.ql_require(
    floating_count == floating_schedule.size() - 1,
    "Floating nominal size (\{floating_count}) does not match schedule size (\{floating_schedule.size()}) - 1",
  )
  @base.ql_require(
    floating_count == spreads.length(),
    "Floating nominal size (\{floating_count}) does not match spread size (\{spreads.length()})",
  )
  @base.ql_require(
    floating_count == gearings.length(),
    "Floating nominal size (\{floating_count}) does not match gearing size (\{gearings.length()})",
  )
  let fixed_nominal = fixed_nominal.copy()
  let floating_nominal = floating_nominal.copy()
  let fixed_rate = fixed_rate.copy()
  let spreads = spreads.copy()
  // A zero Ibor gearing would produce a fixed coupon on the floating leg.
  let gearings = gearings.map(gearing => {
    if @math.close(gearing, 0.0) {
      @base.QL_EPSILON
    } else {
      gearing
    }
  })
  let fixed_calendar = if payment_calendar.empty() {
    fixed_schedule.calendar()
  } else {
    payment_calendar
  }
  let fixed_leg = @core.FixedRateLeg::new(fixed_schedule)
    .with_notionals(fixed_nominal)
    .with_coupon_rates(fixed_rate, fixed_day_count)
    .with_payment_adjustment(payment_convention)
    .with_payment_lag(payment_lag)
    .with_payment_calendar(fixed_calendar)
    .build()
  let floating_leg = match
    @indexes.OvernightIndex::from_ibor_index(ibor_index) {
    Some(index) => {
      let builder = @coupons_swaps.OvernightLeg::new(floating_schedule, index)
        .withNotionals(floating_nominal)
        .withPaymentDayCounter(floating_day_count)
        .withPaymentAdjustment(payment_convention)
        .withPaymentLag(payment_lag)
        .withPaymentCalendar(payment_calendar)
        .withSpreads(spreads)
        .withGearings(gearings)
      if overnight_source is Some(source) {
        ignore(
          builder
          .withTelescopicValueDates(value=source.telescopic_value_dates())
          .withAveragingMethod(source.averaging_method())
          .withLookbackDays(source.lookback_days())
          .withLockoutDays(source.lockout_days())
          .withObservationShift(value=source.apply_observation_shift()),
        )
      }
      builder.build()
    }
    None =>
      @coupons_swaps.IborLeg::new(floating_schedule, ibor_index)
      .with_notionals(floating_nominal)
      .with_payment_day_counter(floating_day_count)
      .with_payment_adjustment(payment_convention)
      .with_payment_lag(payment_lag)
      .with_payment_calendar(payment_calendar)
      .with_spreads(spreads)
      .with_gearings(gearings)
      .build()
  }
  nonstandard_add_capital_exchanges(
    fixed_leg,
    fixed_nominal,
    Some(fixed_rate),
    intermediate_capital_exchange,
    final_capital_exchange,
  )
  nonstandard_add_capital_exchanges(
    floating_leg,
    floating_nominal,
    None,
    intermediate_capital_exchange,
    final_capital_exchange,
  )
  let swap_base = @swap.SwapBase::with_number_of_legs(2)
  swap_base.legs[0] = fixed_leg
  swap_base.legs[1] = floating_leg
  swap_base.payer[0] = if swap_type == @swap.Payer { -1.0 } else { 1.0 }
  swap_base.payer[1] = -swap_base.payer[0]
  let node = swap_base.instrument().node()
  for cashflow in floating_leg {
    node.register_with(@observe.Observable::node(cashflow))
  }
  {
    swap_base,
    swap_type,
    fixed_nominal,
    floating_nominal,
    fixed_schedule,
    fixed_rate,
    fixed_day_count,
    floating_schedule,
    ibor_index,
    gearings,
    spreads,
    single_spread_and_gearing,
    floating_day_count,
    payment_convention,
    payment_lag,
    payment_calendar,
  }
}

///|
fn nonstandard_add_capital_exchanges(
  leg : @core.Leg,
  notionals : Array[Double],
  rates : Array[Double]?,
  intermediate : Bool,
  final_exchange : Bool,
) -> Unit raise @base.QlError {
  if intermediate {
    for i = 0; i + 1 < leg.length(); {
      let amount = notionals[i] - notionals[i + 1]
      if @math.close(amount, 0.0) {
        continue i + 1
      }
      leg.insert(
        i + 1,
        @core.Redemption::new(amount, @observe.Event::date(leg[i])),
      )
      notionals.insert(i + 1, notionals[i])
      if rates is Some(fixed_rates) {
        fixed_rates.insert(i + 1, 0.0)
      }
      continue i + 2
    }
  }
  if final_exchange {
    let last = leg.length() - 1
    @base.ql_require(last >= 0, "cannot redeem the notional of an empty leg")
    leg.push(
      @core.Redemption::new(notionals[last], @observe.Event::date(leg[last])),
    )
    notionals.push(notionals[last])
    if rates is Some(fixed_rates) {
      fixed_rates.push(0.0)
    }
  }
}

///|
pub fn NonstandardSwap::type_(self : Self) -> @swap.SwapType {
  self.swap_type
}

///|
/// Array inspectors copy the C++ const vectors and legs (K0033).
pub fn NonstandardSwap::fixedNominal(self : Self) -> Array[Double] {
  self.fixed_nominal.copy()
}

///|
pub fn NonstandardSwap::floatingNominal(self : Self) -> Array[Double] {
  self.floating_nominal.copy()
}

///|
pub fn NonstandardSwap::fixedSchedule(self : Self) -> @schedules.Schedule {
  self.fixed_schedule
}

///|
pub fn NonstandardSwap::fixedRate(self : Self) -> Array[Double] {
  self.fixed_rate.copy()
}

///|
pub fn NonstandardSwap::fixedDayCount(self : Self) -> @time.DayCounter {
  self.fixed_day_count
}

///|
pub fn NonstandardSwap::floatingSchedule(self : Self) -> @schedules.Schedule {
  self.floating_schedule
}

///|
pub fn NonstandardSwap::iborIndex(self : Self) -> @indexes.IborIndex {
  self.ibor_index
}

///|
pub fn NonstandardSwap::spread(self : Self) -> Double raise @base.QlError {
  @base.ql_require(
    self.single_spread_and_gearing,
    "spread is a vector, use spreads inspector instead",
  )
  self.spreads[0]
}

///|
pub fn NonstandardSwap::gearing(self : Self) -> Double raise @base.QlError {
  @base.ql_require(
    self.single_spread_and_gearing,
    "gearing is a vector, use gearings inspector instead",
  )
  self.gearings[0]
}

///|
pub fn NonstandardSwap::spreads(self : Self) -> Array[Double] {
  self.spreads.copy()
}

///|
pub fn NonstandardSwap::gearings(self : Self) -> Array[Double] {
  self.gearings.copy()
}

///|
pub fn NonstandardSwap::floatingDayCount(self : Self) -> @time.DayCounter {
  self.floating_day_count
}

///|
pub fn NonstandardSwap::paymentConvention(
  self : Self,
) -> @time.BusinessDayConvention {
  self.payment_convention
}

///|
pub fn NonstandardSwap::paymentLag(self : Self) -> Int32 {
  self.payment_lag
}

///|
pub fn NonstandardSwap::paymentCalendar(self : Self) -> @time.Calendar {
  self.payment_calendar
}

///|
pub fn NonstandardSwap::fixedLeg(self : Self) -> @core.Leg {
  self.swap_base.legs[0].copy()
}

///|
pub fn NonstandardSwap::floatingLeg(self : Self) -> @core.Leg {
  self.swap_base.legs[1].copy()
}

///|
pub impl @observe.Observable for NonstandardSwap with fn node(self) {
  self.swap_base.instrument().node()
}

///|
pub impl @valuation.Instrument for NonstandardSwap with fn base(self) {
  self.swap_base.instrument()
}

///|
pub impl @valuation.Instrument for NonstandardSwap with fn is_expired(self) raise {
  @swap.Swap::swap_is_expired(self)
}

///|
pub impl @valuation.Instrument for NonstandardSwap with fn setup_expired(self) {
  @swap.Swap::setup_swap_expired(self)
}

///|
pub impl @valuation.Instrument for NonstandardSwap with fn deep_update(self) {
  @swap.Swap::deep_update_swap(self)
}

///|
pub impl @swap.Swap for NonstandardSwap with fn swap_base(self) {
  self.swap_base
}

///|
pub(all) struct NonstandardSwapArguments {
  swap_arguments : @swap.SwapArguments
  mut type_ : @swap.SwapType
  mut fixed_nominal : Array[Double]
  mut floating_nominal : Array[Double]
  mut fixed_reset_dates : Array[@time.Date]
  mut fixed_pay_dates : Array[@time.Date]
  mut floating_accrual_times : Array[Double]
  mut floating_reset_dates : Array[@time.Date]
  mut floating_fixing_dates : Array[@time.Date]
  mut floating_pay_dates : Array[@time.Date]
  mut fixed_coupons : Array[Double]
  mut fixed_rate : Array[Double]
  mut floating_spreads : Array[Double]
  mut floating_gearings : Array[Double]
  mut floating_coupons : Array[Double]
  mut ibor_index : @indexes.IborIndex?
  mut fixed_is_redemption_flow : Array[Bool]
  mut floating_is_redemption_flow : Array[Bool]
}

///|
pub fn NonstandardSwapArguments::new() -> Self {
  {
    swap_arguments: @swap.SwapArguments::new(),
    type_: @swap.Receiver,
    fixed_nominal: [],
    floating_nominal: [],
    fixed_reset_dates: [],
    fixed_pay_dates: [],
    floating_accrual_times: [],
    floating_reset_dates: [],
    floating_fixing_dates: [],
    floating_pay_dates: [],
    fixed_coupons: [],
    fixed_rate: [],
    floating_spreads: [],
    floating_gearings: [],
    floating_coupons: [],
    ibor_index: None,
    fixed_is_redemption_flow: [],
    floating_is_redemption_flow: [],
  }
}

///|
pub fn NonstandardSwapArguments::validate(
  self : Self,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => {
    @valuation.PricingEngineArguments::validate(self.swap_arguments)
  })
  let fixed_count = self.fixed_pay_dates.length()
  let floating_count = self.floating_pay_dates.length()
  @base.ql_require(
    self.fixed_nominal.length() == fixed_count,
    "number of fixed leg nominals plus redemption flows different from number of payment dates",
  )
  @base.ql_require(
    self.fixed_rate.length() == fixed_count,
    "number of fixed rates plus redemption flows different from number of payment dates",
  )
  @base.ql_require(
    self.floating_nominal.length() == floating_count,
    "number of float leg nominals different from number of payment dates",
  )
  @base.ql_require(
    self.fixed_reset_dates.length() == fixed_count,
    "number of fixed start dates different from number of fixed payment dates",
  )
  @base.ql_require(
    self.fixed_coupons.length() == fixed_count,
    "number of fixed payment dates different from number of fixed coupon amounts",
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
    "number of floating accrual Times different from number of payment dates",
  )
  @base.ql_require(
    self.floating_spreads.length() == floating_count,
    "number of floating spreads different from number of payment dates",
  )
  @base.ql_require(
    self.floating_coupons.length() == floating_count,
    "number of floating payment dates different from number of floating coupon amounts",
  )
}

///|
pub impl @valuation.PricingEngineArguments for NonstandardSwapArguments with fn validate(
  self,
) {
  self.validate()
}

///|
pub fn NonstandardSwap::setup_arguments(
  self : Self,
  args : NonstandardSwapArguments,
) -> Unit raise {
  @swap.Swap::setup_arguments(self, args.swap_arguments)
  args.type_ = self.swap_type
  args.fixed_nominal = self.fixedNominal()
  args.floating_nominal = self.floatingNominal()
  args.fixed_rate = self.fixedRate()

  let fixed_leg = self.swap_base.legs[0]
  let fixed_count = fixed_leg.length()
  args.fixed_reset_dates = Array::make(fixed_count, Default::default())
  args.fixed_pay_dates = Array::make(fixed_count, Default::default())
  args.fixed_coupons = Array::make(fixed_count, 0.0)
  args.fixed_is_redemption_flow = Array::make(fixed_count, false)
  for i, cashflow in fixed_leg {
    if @core.as_fixed_rate_coupon(cashflow) is Some(coupon) {
      args.fixed_pay_dates[i] = @observe.Event::date(coupon)
      args.fixed_reset_dates[i] = @core.Coupon::accrual_start_date(coupon)
      args.fixed_coupons[i] = coupon.amount()
    } else {
      let date = @observe.Event::date(cashflow)
      let coupon_index = args.fixed_pay_dates.search(date).unwrap_or(-1)
      @base.ql_require(
        coupon_index >= 0,
        "nominal redemption on \{date}has no corresponding coupon",
      )
      args.fixed_is_redemption_flow[i] = true
      args.fixed_coupons[i] = @core.CashFlow::amount(cashflow)
      args.fixed_reset_dates[i] = args.fixed_reset_dates[coupon_index]
      args.fixed_pay_dates[i] = date
    }
  }

  let floating_leg = self.swap_base.legs[1]
  let floating_count = floating_leg.length()
  args.floating_reset_dates = Array::make(floating_count, Default::default())
  args.floating_pay_dates = Array::make(floating_count, Default::default())
  args.floating_fixing_dates = Array::make(floating_count, Default::default())
  args.floating_accrual_times = Array::make(floating_count, 0.0)
  args.floating_spreads = Array::make(floating_count, 0.0)
  args.floating_gearings = Array::make(floating_count, 0.0)
  args.floating_coupons = Array::make(floating_count, 0.0)
  args.floating_is_redemption_flow = Array::make(floating_count, false)
  for i, cashflow in floating_leg {
    if @coupons_swaps.as_floating_rate_coupon(cashflow) is Some(coupon) {
      args.floating_reset_dates[i] = @core.Coupon::accrual_start_date(coupon)
      args.floating_pay_dates[i] = @observe.Event::date(coupon)
      args.floating_fixing_dates[i] = @coupons_swaps.FloatingRateCoupon::fixingDate(
        coupon,
      )
      args.floating_accrual_times[i] = @core.Coupon::accrual_period(coupon)
      args.floating_spreads[i] = @coupons_swaps.FloatingRateCoupon::spread(
        coupon,
      )
      args.floating_gearings[i] = @coupons_swaps.FloatingRateCoupon::gearing(
        coupon,
      )
      args.floating_coupons[i] = @core.CashFlow::amount(coupon) catch {
        _ => @base.null()
      }
    } else {
      let date = @observe.Event::date(cashflow)
      let coupon_index = args.floating_pay_dates.search(date).unwrap_or(-1)
      @base.ql_require(
        coupon_index >= 0,
        "nominal redemption on \{date}has no corresponding coupon",
      )
      args.floating_is_redemption_flow[i] = true
      args.floating_coupons[i] = @core.CashFlow::amount(cashflow)
      args.floating_reset_dates[i] = args.floating_reset_dates[coupon_index]
      args.floating_fixing_dates[i] = args.floating_fixing_dates[coupon_index]
      args.floating_accrual_times[i] = 0.0
      args.floating_spreads[i] = 0.0
      args.floating_gearings[i] = 1.0
      args.floating_pay_dates[i] = date
    }
  }
  args.ibor_index = Some(self.ibor_index)
}

///|
pub(all) struct NonstandardSwapResults {
  swap_results : @swap.SwapResults
}

///|
pub fn NonstandardSwapResults::new() -> Self {
  { swap_results: @swap.SwapResults::new(), }
}

///|
pub fn NonstandardSwapResults::reset(self : Self) -> Unit {
  self.swap_results.reset()
}

///|
pub impl @valuation.PricingEngineResults for NonstandardSwapResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for NonstandardSwapResults with fn instrument_results(
  self,
) {
  self.swap_results.instrument_results
}

///|
pub fn NonstandardSwap::fetch_results(
  self : Self,
  results : NonstandardSwapResults,
) -> Unit raise {
  @swap.Swap::fetch_results(self, results.swap_results)
}

///|
pub(open) trait NonstandardSwapEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    NonstandardSwapArguments,
    NonstandardSwapResults,
  ]
}

///|
/// Binds the nonstandard argument and result family at compile time (K0035).
pub fn set_nonstandard_swap_pricing_engine(
  swap : NonstandardSwap,
  engine : &NonstandardSwapEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    NonstandardSwapEngine::core(engine),
    args => swap.setup_arguments(args),
    results => swap.fetch_results(results),
  )
  @valuation.Instrument::set_pricing_engine(swap, Some(binding))
}
