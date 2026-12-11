// Ported from QuantLib v1.44 ql/instruments/constnotionalcrosscurrencyfixedvsfloatingswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/constnotionalcrosscurrencyfixedvsfloatingswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Quaternion Risk Management Ltd
// Copyright (C) 2025 Paolo D'Elia
// Copyright (C) 2026 Kyrylo Protsenko

///|
pub struct ConstNotionalCrossCurrencyFixedVsFloatingSwap {
  priv base : ConstNotionalCrossCurrencySwap
  priv type_ : @swap.SwapType
  priv fixed_nominal : Double
  priv fixed_currency : @currency.Currency
  priv fixed_schedule : @schedules.Schedule
  priv fixed_rate : Double
  priv fixed_day_count : @time.DayCounter
  priv fixed_payment_bdc : @time.BusinessDayConvention
  priv fixed_payment_lag : Int32
  priv fixed_payment_calendar : @time.Calendar
  priv float_nominal : Double
  priv float_currency : @currency.Currency
  priv float_schedule : @schedules.Schedule
  priv float_index : @indexes.IborIndex
  priv float_spread : Double
  priv float_payment_bdc : @time.BusinessDayConvention
  priv float_payment_lag : Int32
  priv float_payment_calendar : @time.Calendar
  priv float_compound_spread : Bool
  priv float_lookback_days : Int32
  priv float_lockout_days : Int32
  priv float_averaging_method : @core.RateAveraging
  priv float_stub_index_selection : @coupons_swaps.StubIndexSelection
  priv mut fair_rate : Double
  priv mut fair_spread : Double
}

///|
pub(all) struct ConstNotionalCrossCurrencyFixedVsFloatingSwapArguments {
  mut swap_arguments : CrossCurrencySwapArguments
  mut fixed_rate : Double
  mut spread : Double
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwapArguments::new() -> Self {
  {
    swap_arguments: CrossCurrencySwapArguments::new(),
    fixed_rate: @base.null(),
    spread: @base.null(),
  }
}

///|
pub impl @valuation.PricingEngineArguments for ConstNotionalCrossCurrencyFixedVsFloatingSwapArguments with fn validate(
  self,
) raise {
  @valuation.PricingEngineArguments::validate(self.swap_arguments)
  @base.ql_require(!@base.is_null(self.fixed_rate), "Fixed rate cannot be null")
  @base.ql_require(!@base.is_null(self.spread), "Spread cannot be null")
}

///|
pub(all) struct ConstNotionalCrossCurrencyFixedVsFloatingSwapResults {
  mut swap_results : CrossCurrencySwapResults
  mut fair_fixed_rate : Double
  mut fair_spread : Double
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwapResults::new() -> Self {
  {
    swap_results: CrossCurrencySwapResults::new(),
    fair_fixed_rate: @base.null(),
    fair_spread: @base.null(),
  }
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwapResults::reset(
  self : Self,
) -> Unit {
  self.swap_results.reset()
  self.fair_fixed_rate = @base.null()
  self.fair_spread = @base.null()
}

///|
pub impl @valuation.PricingEngineResults for ConstNotionalCrossCurrencyFixedVsFloatingSwapResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for ConstNotionalCrossCurrencyFixedVsFloatingSwapResults with fn instrument_results(
  self,
) {
  @valuation.InstrumentEngineResults::instrument_results(self.swap_results)
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::new(
  type_ : @swap.SwapType,
  fixed_nominal : Double,
  fixed_currency : @currency.Currency,
  fixed_schedule : @schedules.Schedule,
  fixed_rate : Double,
  fixed_day_count : @time.DayCounter,
  fixed_payment_bdc : @time.BusinessDayConvention,
  fixed_payment_lag : Int32,
  fixed_payment_calendar : @time.Calendar,
  float_nominal : Double,
  float_currency : @currency.Currency,
  float_schedule : @schedules.Schedule,
  float_index : @indexes.IborIndex,
  float_spread : Double,
  float_payment_bdc : @time.BusinessDayConvention,
  float_payment_lag : Int32,
  float_payment_calendar : @time.Calendar,
  telescopic_value_dates~ : Bool = false,
  float_compound_spread~ : Bool = false,
  float_lookback_days~ : Int32 = @base.null(),
  float_observation_shift~ : Bool = false,
  float_lockout_days~ : Int32 = 0,
  float_averaging_method~ : @core.RateAveraging = @core.Compound,
  use_indexed_coupons~ : Bool? = None,
  float_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
) -> Self raise @base.QlError {
  @base.ql_require(!fixed_schedule.empty(), "empty fixed schedule")
  @base.ql_require(!float_schedule.empty(), "empty float schedule")
  let float_leg = build_cross_currency_float_leg(
    float_schedule,
    float_index,
    float_nominal,
    float_spread,
    1.0,
    float_payment_lag,
    float_compound_spread,
    float_lookback_days,
    float_observation_shift,
    float_lockout_days,
    float_averaging_method,
    telescopic_value_dates,
    use_indexed_coupons,
    float_stub_index_selection,
    payment_bdc=Some(float_payment_bdc),
    payment_calendar=Some(float_payment_calendar),
  )
  let fixed_leg = @core.FixedRateLeg::new(fixed_schedule)
    .with_notional(fixed_nominal)
    .with_coupon_rate(fixed_rate, fixed_day_count)
    .with_payment_adjustment(fixed_payment_bdc)
    .with_payment_lag(fixed_payment_lag)
    .with_payment_calendar(fixed_payment_calendar)
    .build()
  let float_start = @core.CashFlows::startDate(float_leg)
  let fixed_start = @core.CashFlows::startDate(fixed_leg)
  let earliest = if float_start < fixed_start {
    float_start
  } else {
    fixed_start
  }
  let float_end = @core.CashFlows::maturityDate(float_leg)
  let fixed_end = @core.CashFlows::maturityDate(fixed_leg)
  let maturity = if float_end > fixed_end { float_end } else { fixed_end }
  CrossCurrencySwap::add_notional_exchanges_to_leg(
    float_leg, float_payment_calendar, earliest, maturity, float_payment_bdc, float_nominal,
  )
  CrossCurrencySwap::add_notional_exchanges_to_leg(
    fixed_leg, fixed_payment_calendar, earliest, maturity, fixed_payment_bdc, fixed_nominal,
  )
  let (first_leg, first_currency, second_leg, second_currency) = match type_ {
    @swap.Payer => (fixed_leg, fixed_currency, float_leg, float_currency)
    @swap.Receiver => (float_leg, float_currency, fixed_leg, fixed_currency)
  }
  let base = ConstNotionalCrossCurrencySwap::new(
    first_leg, first_currency, second_leg, second_currency,
  )
  for flow in first_leg {
    @observe.Node::register_with(
      @valuation.Instrument::base(base).node(),
      @observe.Observable::node(flow),
    )
  }
  for flow in second_leg {
    @observe.Node::register_with(
      @valuation.Instrument::base(base).node(),
      @observe.Observable::node(flow),
    )
  }
  {
    base,
    type_,
    fixed_nominal,
    fixed_currency,
    fixed_schedule,
    fixed_rate,
    fixed_day_count,
    fixed_payment_bdc,
    fixed_payment_lag,
    fixed_payment_calendar,
    float_nominal,
    float_currency,
    float_schedule,
    float_index,
    float_spread,
    float_payment_bdc,
    float_payment_lag,
    float_payment_calendar,
    float_compound_spread,
    float_lookback_days,
    float_lockout_days,
    float_averaging_method,
    float_stub_index_selection,
    fair_rate: @base.null(),
    fair_spread: @base.null(),
  }
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::type_(
  self : Self,
) -> @swap.SwapType {
  self.type_
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::fixedNominal(
  self : Self,
) -> Double {
  self.fixed_nominal
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::fixedCurrency(
  self : Self,
) -> @currency.Currency {
  self.fixed_currency
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::fixedSchedule(
  self : Self,
) -> @schedules.Schedule {
  self.fixed_schedule
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::fixedRate(
  self : Self,
) -> Double {
  self.fixed_rate
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::fixedDayCount(
  self : Self,
) -> @time.DayCounter {
  self.fixed_day_count
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::fixedPaymentBdc(
  self : Self,
) -> @time.BusinessDayConvention {
  self.fixed_payment_bdc
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::fixedPaymentLag(
  self : Self,
) -> Int32 {
  self.fixed_payment_lag
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::fixedPaymentCalendar(
  self : Self,
) -> @time.Calendar {
  self.fixed_payment_calendar
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::floatNominal(
  self : Self,
) -> Double {
  self.float_nominal
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::floatCurrency(
  self : Self,
) -> @currency.Currency {
  self.float_currency
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::floatSchedule(
  self : Self,
) -> @schedules.Schedule {
  self.float_schedule
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::floatIndex(
  self : Self,
) -> @indexes.IborIndex {
  self.float_index
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::floatSpread(
  self : Self,
) -> Double {
  self.float_spread
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::floatPaymentBdc(
  self : Self,
) -> @time.BusinessDayConvention {
  self.float_payment_bdc
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::floatPaymentLag(
  self : Self,
) -> Int32 {
  self.float_payment_lag
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::floatPaymentCalendar(
  self : Self,
) -> @time.Calendar {
  self.float_payment_calendar
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::floatCompoundSpread(
  self : Self,
) -> Bool {
  self.float_compound_spread
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::floatLookbackDays(
  self : Self,
) -> Int32 {
  self.float_lookback_days
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::floatLockoutDays(
  self : Self,
) -> Int32 {
  self.float_lockout_days
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::floatAveragingMethod(
  self : Self,
) -> @core.RateAveraging {
  self.float_averaging_method
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::floatStubIndexSelection(
  self : Self,
) -> @coupons_swaps.StubIndexSelection {
  self.float_stub_index_selection
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::fairRate(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  @base.ql_require(
    !@base.is_null(self.fair_rate),
    "Fair fixed rate is not available",
  )
  self.fair_rate
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::fairSpread(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  @base.ql_require(
    !@base.is_null(self.fair_spread),
    "Fair spread is not available",
  )
  self.fair_spread
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::setup_arguments(
  self : Self,
  args : ConstNotionalCrossCurrencyFixedVsFloatingSwapArguments,
) -> Unit {
  self.base.setup_arguments(args.swap_arguments)
  args.fixed_rate = self.fixed_rate
  args.spread = self.float_spread
}

///|
pub fn ConstNotionalCrossCurrencyFixedVsFloatingSwap::fetch_results(
  self : Self,
  results : ConstNotionalCrossCurrencyFixedVsFloatingSwapResults,
) -> Unit raise @base.QlError {
  self.base.fetch_results(results.swap_results)
  self.fair_rate = results.fair_fixed_rate
  self.fair_spread = results.fair_spread
  let fixed_leg = if self.type_ == @swap.Payer { 0 } else { 1 }
  let float_leg = 1 - fixed_leg
  let npv = results.swap_results.swap_results.instrument_results.value.unwrap_or(
    @base.null(),
  )
  let fixed_bps = @base.ql_wrap(() => self.base.in_ccy_leg_bps(fixed_leg))
  let float_bps = @base.ql_wrap(() => self.base.in_ccy_leg_bps(float_leg))
  if @base.is_null(self.fair_rate) && !@base.is_null(fixed_bps) {
    self.fair_rate = self.fixed_rate - npv / (fixed_bps / 1.0e-4)
  }
  if @base.is_null(self.fair_spread) && !@base.is_null(float_bps) {
    self.fair_spread = self.float_spread - npv / (float_bps / 1.0e-4)
  }
}

///|
pub impl @observe.Observable for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn node(
  self,
) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn base(
  self,
) {
  @valuation.Instrument::base(self.base)
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.base)
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn setup_expired(
  self,
) {
  @valuation.Instrument::setup_expired(self.base)
  self.fair_rate = @base.null()
  self.fair_spread = @base.null()
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn deep_update(
  self,
) {
  @valuation.Instrument::deep_update(self.base)
}

///|
pub impl @swap.Swap for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn swap_base(
  self,
) {
  @swap.Swap::swap_base(self.base)
}

///|
pub impl @swap.Swap for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn setup_arguments(
  self,
  args,
) raise {
  @swap.Swap::setup_arguments(self.base, args)
}

///|
pub impl @swap.Swap for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn fetch_results(
  self,
  results,
) raise {
  @swap.Swap::fetch_results(self.base, results)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn cross_currency_swap(
  self,
) {
  CrossCurrencySwapSubclass::cross_currency_swap(self.base)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn subclass_is_expired(
  self,
) raise {
  CrossCurrencySwapSubclass::subclass_is_expired(self.base)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn subclass_setup_expired(
  self,
) {
  CrossCurrencySwapSubclass::subclass_setup_expired(self.base)
  self.fair_rate = @base.null()
  self.fair_spread = @base.null()
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn subclass_deep_update(
  self,
) {
  CrossCurrencySwapSubclass::subclass_deep_update(self.base)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn subclass_setup_arguments(
  self,
  args,
) {
  CrossCurrencySwapSubclass::subclass_setup_arguments(self.base, args)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn subclass_fetch_results(
  self,
  results,
) raise {
  CrossCurrencySwapSubclass::subclass_fetch_results(self.base, results)
  self.fair_rate = @base.null()
  self.fair_spread = @base.null()
  let fixed_leg = if self.type_ == @swap.Payer { 0 } else { 1 }
  let float_leg = 1 - fixed_leg
  let npv = results.swap_results.instrument_results.value.unwrap_or(
    @base.null(),
  )
  let fixed_bps = @base.ql_wrap(() => @swap.Swap::leg_bps(self.base, fixed_leg))
  let float_bps = @base.ql_wrap(() => @swap.Swap::leg_bps(self.base, float_leg))
  if !@base.is_null(fixed_bps) && fixed_bps != 0.0 {
    self.fair_rate = self.fixed_rate - npv / (fixed_bps / 1.0e-4)
  }
  if !@base.is_null(float_bps) && float_bps != 0.0 {
    self.fair_spread = self.float_spread - npv / (float_bps / 1.0e-4)
  }
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn subclass_leg_currency(
  self,
  index,
) raise {
  CrossCurrencySwapSubclass::subclass_leg_currency(self.base, index)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn subclass_in_ccy_leg_npv(
  self,
  index,
) raise {
  CrossCurrencySwapSubclass::subclass_in_ccy_leg_npv(self.base, index)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn subclass_in_ccy_leg_bps(
  self,
  index,
) raise {
  CrossCurrencySwapSubclass::subclass_in_ccy_leg_bps(self.base, index)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyFixedVsFloatingSwap with fn subclass_npv_date_discounts(
  self,
  index,
) raise {
  CrossCurrencySwapSubclass::subclass_npv_date_discounts(self.base, index)
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencyFixedVsFloatingSwap
