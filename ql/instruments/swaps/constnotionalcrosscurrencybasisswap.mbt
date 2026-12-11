// Ported from QuantLib v1.44 ql/instruments/constnotionalcrosscurrencybasisswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/constnotionalcrosscurrencybasisswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Quaternion Risk Management Ltd
// Copyright (C) 2025 Paolo D'Elia
// Copyright (C) 2026 Kyrylo Protsenko

///|
pub struct ConstNotionalCrossCurrencyBasisSwap {
  priv base : ConstNotionalCrossCurrencySwap
  priv pay_nominal : Double
  priv pay_currency : @currency.Currency
  priv pay_schedule : @schedules.Schedule
  priv pay_index : @indexes.IborIndex
  priv pay_spread : Double
  priv pay_gearing : Double
  priv rec_nominal : Double
  priv rec_currency : @currency.Currency
  priv rec_schedule : @schedules.Schedule
  priv rec_index : @indexes.IborIndex
  priv rec_spread : Double
  priv rec_gearing : Double
  priv pay_stub_index_selection : @coupons_swaps.StubIndexSelection
  priv rec_stub_index_selection : @coupons_swaps.StubIndexSelection
  priv mut fair_pay_spread : Double
  priv mut fair_rec_spread : Double
}

///|
pub(all) struct ConstNotionalCrossCurrencyBasisSwapArguments {
  mut swap_arguments : CrossCurrencySwapArguments
  mut pay_spread : Double
  mut rec_spread : Double
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwapArguments::new() -> Self {
  {
    swap_arguments: CrossCurrencySwapArguments::new(),
    pay_spread: @base.null(),
    rec_spread: @base.null(),
  }
}

///|
pub impl @valuation.PricingEngineArguments for ConstNotionalCrossCurrencyBasisSwapArguments with fn validate(
  self,
) raise {
  @valuation.PricingEngineArguments::validate(self.swap_arguments)
  @base.ql_require(!@base.is_null(self.pay_spread), "Pay spread cannot be null")
  @base.ql_require(!@base.is_null(self.rec_spread), "Rec spread cannot be null")
}

///|
pub(all) struct ConstNotionalCrossCurrencyBasisSwapResults {
  mut swap_results : CrossCurrencySwapResults
  mut fair_pay_spread : Double
  mut fair_rec_spread : Double
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwapResults::new() -> Self {
  {
    swap_results: CrossCurrencySwapResults::new(),
    fair_pay_spread: @base.null(),
    fair_rec_spread: @base.null(),
  }
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwapResults::reset(self : Self) -> Unit {
  self.swap_results.reset()
  self.fair_pay_spread = @base.null()
  self.fair_rec_spread = @base.null()
}

///|
pub impl @valuation.PricingEngineResults for ConstNotionalCrossCurrencyBasisSwapResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for ConstNotionalCrossCurrencyBasisSwapResults with fn instrument_results(
  self,
) {
  @valuation.InstrumentEngineResults::instrument_results(self.swap_results)
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::new(
  pay_nominal : Double,
  pay_currency : @currency.Currency,
  pay_schedule : @schedules.Schedule,
  pay_index : @indexes.IborIndex,
  pay_spread : Double,
  pay_gearing : Double,
  rec_nominal : Double,
  rec_currency : @currency.Currency,
  rec_schedule : @schedules.Schedule,
  rec_index : @indexes.IborIndex,
  rec_spread : Double,
  rec_gearing : Double,
  pay_payment_lag~ : Int32 = 0,
  rec_payment_lag~ : Int32 = 0,
  pay_compound_spread~ : Bool = false,
  pay_lookback_days~ : Int32 = @base.null(),
  pay_observation_shift~ : Bool = false,
  pay_lockout_days~ : Int32 = 0,
  pay_averaging_method~ : @core.RateAveraging = @core.Compound,
  rec_compound_spread~ : Bool = false,
  rec_lookback_days~ : Int32 = @base.null(),
  rec_observation_shift~ : Bool = false,
  rec_lockout_days~ : Int32 = 0,
  rec_averaging_method~ : @core.RateAveraging = @core.Compound,
  telescopic_value_dates~ : Bool = false,
  use_indexed_coupons~ : Bool? = None,
  payment_lag_on_notional_exchanges~ : Bool = false,
  pay_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
  rec_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
) -> Self raise @base.QlError {
  @base.ql_require(!pay_schedule.empty(), "empty pay schedule")
  @base.ql_require(!rec_schedule.empty(), "empty rec schedule")
  let pay_leg = build_cross_currency_float_leg(
    pay_schedule, pay_index, pay_nominal, pay_spread, pay_gearing, pay_payment_lag,
    pay_compound_spread, pay_lookback_days, pay_observation_shift, pay_lockout_days,
    pay_averaging_method, telescopic_value_dates, use_indexed_coupons, pay_stub_index_selection,
  )
  let rec_leg = build_cross_currency_float_leg(
    rec_schedule, rec_index, rec_nominal, rec_spread, rec_gearing, rec_payment_lag,
    rec_compound_spread, rec_lookback_days, rec_observation_shift, rec_lockout_days,
    rec_averaging_method, telescopic_value_dates, use_indexed_coupons, rec_stub_index_selection,
  )
  let pay_start = @core.CashFlows::startDate(pay_leg)
  let rec_start = @core.CashFlows::startDate(rec_leg)
  let earliest = if pay_start < rec_start { pay_start } else { rec_start }
  let pay_end = @core.CashFlows::maturityDate(pay_leg)
  let rec_end = @core.CashFlows::maturityDate(rec_leg)
  let maturity = if pay_end > rec_end { pay_end } else { rec_end }
  CrossCurrencySwap::add_notional_exchanges_to_leg(
    pay_leg,
    pay_schedule.calendar(),
    earliest,
    maturity,
    pay_schedule.business_day_convention(),
    pay_nominal,
    payment_lag=if payment_lag_on_notional_exchanges {
      pay_payment_lag
    } else {
      0
    },
  )
  CrossCurrencySwap::add_notional_exchanges_to_leg(
    rec_leg,
    rec_schedule.calendar(),
    earliest,
    maturity,
    rec_schedule.business_day_convention(),
    rec_nominal,
    payment_lag=if payment_lag_on_notional_exchanges {
      rec_payment_lag
    } else {
      0
    },
  )
  let base = ConstNotionalCrossCurrencySwap::with_legs(
    [pay_leg, rec_leg],
    [true, false],
    [pay_currency, rec_currency],
  )
  for flow in pay_leg {
    @observe.Node::register_with(
      @valuation.Instrument::base(base).node(),
      @observe.Observable::node(flow),
    )
  }
  for flow in rec_leg {
    @observe.Node::register_with(
      @valuation.Instrument::base(base).node(),
      @observe.Observable::node(flow),
    )
  }
  {
    base,
    pay_nominal,
    pay_currency,
    pay_schedule,
    pay_index,
    pay_spread,
    pay_gearing,
    rec_nominal,
    rec_currency,
    rec_schedule,
    rec_index,
    rec_spread,
    rec_gearing,
    pay_stub_index_selection,
    rec_stub_index_selection,
    fair_pay_spread: @base.null(),
    fair_rec_spread: @base.null(),
  }
}

///|
fn build_cross_currency_float_leg(
  schedule : @schedules.Schedule,
  index : @indexes.IborIndex,
  nominal : Double,
  spread : Double,
  gearing : Double,
  payment_lag : Int32,
  compound_spread : Bool,
  lookback_days : Int32,
  observation_shift : Bool,
  lockout_days : Int32,
  averaging_method : @core.RateAveraging,
  telescopic_value_dates : Bool,
  use_indexed_coupons : Bool?,
  stub_selection : @coupons_swaps.StubIndexSelection,
  payment_bdc~ : @time.BusinessDayConvention? = None,
  payment_calendar~ : @time.Calendar? = None,
) -> @core.Leg raise @base.QlError {
  match @indexes.OvernightIndex::from_ibor_index(index) {
    Some(on) => {
      let leg = @coupons_swaps.OvernightLeg::new(schedule, on)
        .withNotional(nominal)
        .withSpread(spread)
        .withGearing(gearing)
        .withPaymentLag(payment_lag)
        .withLookbackDays(lookback_days)
        .withLockoutDays(lockout_days)
        .withAveragingMethod(averaging_method)
      let leg = match payment_bdc {
        Some(value) => leg.withPaymentAdjustment(value)
        None => leg
      }
      let leg = match payment_calendar {
        Some(value) => leg.withPaymentCalendar(value)
        None => leg
      }
      let leg = if compound_spread { leg.compoundingSpreadDaily() } else { leg }
      let leg = if observation_shift { leg.withObservationShift() } else { leg }
      let leg = if telescopic_value_dates {
        leg.withTelescopicValueDates()
      } else {
        leg
      }
      leg.build()
    }
    None => {
      let leg = @coupons_swaps.IborLeg::new(schedule, index)
        .with_notional(nominal)
        .with_spread(spread)
        .with_gearing(gearing)
        .with_payment_lag(payment_lag)
        .with_stub_index_selection(stub_selection)
      let leg = match use_indexed_coupons {
        Some(v) => leg.with_indexed_coupons(indexed=v)
        None => leg
      }
      let leg = match payment_bdc {
        Some(value) => leg.with_payment_adjustment(value)
        None => leg
      }
      let leg = match payment_calendar {
        Some(value) => leg.with_payment_calendar(value)
        None => leg
      }
      leg.build()
    }
  }
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::payNominal(self : Self) -> Double {
  self.pay_nominal
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::payCurrency(
  self : Self,
) -> @currency.Currency {
  self.pay_currency
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::paySchedule(
  self : Self,
) -> @schedules.Schedule {
  self.pay_schedule
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::payIndex(
  self : Self,
) -> @indexes.IborIndex {
  self.pay_index
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::paySpread(self : Self) -> Double {
  self.pay_spread
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::payGearing(self : Self) -> Double {
  self.pay_gearing
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::recNominal(self : Self) -> Double {
  self.rec_nominal
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::recCurrency(
  self : Self,
) -> @currency.Currency {
  self.rec_currency
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::recSchedule(
  self : Self,
) -> @schedules.Schedule {
  self.rec_schedule
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::recIndex(
  self : Self,
) -> @indexes.IborIndex {
  self.rec_index
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::recSpread(self : Self) -> Double {
  self.rec_spread
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::recGearing(self : Self) -> Double {
  self.rec_gearing
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::payStubIndexSelection(
  self : Self,
) -> @coupons_swaps.StubIndexSelection {
  self.pay_stub_index_selection
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::recStubIndexSelection(
  self : Self,
) -> @coupons_swaps.StubIndexSelection {
  self.rec_stub_index_selection
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::fairPaySpread(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  @base.ql_require(
    !@base.is_null(self.fair_pay_spread),
    "Fair pay spread is not available",
  )
  self.fair_pay_spread
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::fairRecSpread(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  @base.ql_require(
    !@base.is_null(self.fair_rec_spread),
    "Fair pay spread is not available",
  )
  self.fair_rec_spread
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::setup_arguments(
  self : Self,
  arguments : ConstNotionalCrossCurrencyBasisSwapArguments,
) -> Unit {
  self.base.setup_arguments(arguments.swap_arguments)
  arguments.pay_spread = self.pay_spread
  arguments.rec_spread = self.rec_spread
}

///|
pub fn ConstNotionalCrossCurrencyBasisSwap::fetch_results(
  self : Self,
  results : ConstNotionalCrossCurrencyBasisSwapResults,
) -> Unit raise @base.QlError {
  self.base.fetch_results(results.swap_results)
  self.fair_pay_spread = results.fair_pay_spread
  self.fair_rec_spread = results.fair_rec_spread
  let bps = @base.ql_wrap(() => @swap.Swap::leg_bps(self.base, 0))
  if @base.is_null(self.fair_pay_spread) && !@base.is_null(bps) {
    self.fair_pay_spread = self.pay_spread -
      @base.ql_wrap(() => @valuation.Instrument::npv(self)) / (bps / 1.0e-4)
  }
  let bps = @base.ql_wrap(() => @swap.Swap::leg_bps(self.base, 1))
  if @base.is_null(self.fair_rec_spread) && !@base.is_null(bps) {
    self.fair_rec_spread = self.rec_spread -
      @base.ql_wrap(() => @valuation.Instrument::npv(self)) / (bps / 1.0e-4)
  }
}

///|
pub impl @observe.Observable for ConstNotionalCrossCurrencyBasisSwap with fn node(
  self,
) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencyBasisSwap with fn base(
  self,
) {
  @valuation.Instrument::base(self.base)
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencyBasisSwap with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.base)
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencyBasisSwap with fn setup_expired(
  self,
) {
  @valuation.Instrument::setup_expired(self.base)
  self.fair_pay_spread = @base.null()
  self.fair_rec_spread = @base.null()
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencyBasisSwap with fn deep_update(
  self,
) {
  @valuation.Instrument::deep_update(self.base)
}

///|
pub impl @swap.Swap for ConstNotionalCrossCurrencyBasisSwap with fn swap_base(
  self,
) {
  @swap.Swap::swap_base(self.base)
}

///|
pub impl @swap.Swap for ConstNotionalCrossCurrencyBasisSwap with fn setup_arguments(
  self,
  arguments,
) raise {
  @swap.Swap::setup_arguments(self.base, arguments)
}

///|
pub impl @swap.Swap for ConstNotionalCrossCurrencyBasisSwap with fn fetch_results(
  self,
  results,
) raise {
  @swap.Swap::fetch_results(self.base, results)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyBasisSwap with fn cross_currency_swap(
  self,
) {
  CrossCurrencySwapSubclass::cross_currency_swap(self.base)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyBasisSwap with fn subclass_is_expired(
  self,
) raise {
  CrossCurrencySwapSubclass::subclass_is_expired(self.base)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyBasisSwap with fn subclass_setup_expired(
  self,
) {
  CrossCurrencySwapSubclass::subclass_setup_expired(self.base)
  self.fair_pay_spread = @base.null()
  self.fair_rec_spread = @base.null()
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyBasisSwap with fn subclass_deep_update(
  self,
) {
  CrossCurrencySwapSubclass::subclass_deep_update(self.base)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyBasisSwap with fn subclass_setup_arguments(
  self,
  args,
) {
  CrossCurrencySwapSubclass::subclass_setup_arguments(self.base, args)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyBasisSwap with fn subclass_fetch_results(
  self,
  results,
) raise {
  CrossCurrencySwapSubclass::subclass_fetch_results(self.base, results)
  let npv = results.swap_results.instrument_results.value.unwrap_or(
    @base.null(),
  )
  let pay_bps = @base.ql_wrap(() => @swap.Swap::leg_bps(self.base, 0))
  let rec_bps = @base.ql_wrap(() => @swap.Swap::leg_bps(self.base, 1))
  self.fair_pay_spread = @base.null()
  self.fair_rec_spread = @base.null()
  if !@base.is_null(pay_bps) && pay_bps != 0.0 {
    self.fair_pay_spread = self.pay_spread - npv / (pay_bps / 1.0e-4)
  }
  if !@base.is_null(rec_bps) && rec_bps != 0.0 {
    self.fair_rec_spread = self.rec_spread - npv / (rec_bps / 1.0e-4)
  }
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyBasisSwap with fn subclass_leg_currency(
  self,
  index,
) raise {
  CrossCurrencySwapSubclass::subclass_leg_currency(self.base, index)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyBasisSwap with fn subclass_in_ccy_leg_npv(
  self,
  index,
) raise {
  CrossCurrencySwapSubclass::subclass_in_ccy_leg_npv(self.base, index)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyBasisSwap with fn subclass_in_ccy_leg_bps(
  self,
  index,
) raise {
  CrossCurrencySwapSubclass::subclass_in_ccy_leg_bps(self.base, index)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencyBasisSwap with fn subclass_npv_date_discounts(
  self,
  index,
) raise {
  CrossCurrencySwapSubclass::subclass_npv_date_discounts(self.base, index)
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencyBasisSwap
