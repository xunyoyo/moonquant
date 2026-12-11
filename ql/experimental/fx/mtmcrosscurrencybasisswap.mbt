// Ported from QuantLib v1.44 ql/experimental/fx/mtmcrosscurrencybasisswap.hpp.
// Ported from QuantLib v1.44 ql/experimental/fx/mtmcrosscurrencybasisswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Kyrylo Protsenko

///|
#derive(Eq)
pub(all) enum Type {
  PayFxBaseCurrency
  ReceiveFxBaseCurrency
}

///|
pub struct MtMCrossCurrencyBasisSwap {
  priv base : @swaps.CrossCurrencySwap
  priv type_ : Type
  priv fx_base_nominal : Double
  priv fx_base_currency : @currency.Currency
  priv fx_base_schedule : @schedules.Schedule
  priv fx_base_index : @indexes.IborIndex
  priv fx_base_spread : Double
  priv fx_base_gearing : Double
  priv fx_base_stub_index_selection : @coupons_swaps.StubIndexSelection
  priv fx_quote_nominal : Double
  priv fx_quote_currency : @currency.Currency
  priv fx_quote_schedule : @schedules.Schedule
  priv fx_quote_index : @indexes.IborIndex
  priv fx_quote_spread : Double
  priv fx_quote_gearing : Double
  priv fx_quote_stub_index_selection : @coupons_swaps.StubIndexSelection
  priv is_fx_base_currency_leg_resettable : Bool
  priv fx_reset_convention : FxResetConvention
  priv fx_base_payment_convention : @time.BusinessDayConvention
  priv fx_quote_payment_convention : @time.BusinessDayConvention
  priv mut fair_fx_base_spread : Double
  priv mut fair_fx_quote_spread : Double
  priv mut fx_reset_rates : Array[Double]
  priv mut fx_reset_notionals : Array[Double]
}

///|
pub(all) struct MtMCrossCurrencyBasisSwapArguments {
  mut swap_arguments : @swaps.CrossCurrencySwapArguments
  mut resetting_leg_index : Int32
  mut constant_leg_index : Int32
  mut fx_reset_fixing_days : Int32
  mut fx_reset_fixing_calendar : @time.Calendar
  mut fx_base_spread : Double
  mut fx_quote_spread : Double
}

///|
pub fn MtMCrossCurrencyBasisSwapArguments::new() -> Self {
  {
    swap_arguments: @swaps.CrossCurrencySwapArguments::new(),
    resetting_leg_index: @base.null(),
    constant_leg_index: @base.null(),
    fx_reset_fixing_days: 0,
    fx_reset_fixing_calendar: @time.Calendar::new(),
    fx_base_spread: @base.null(),
    fx_quote_spread: @base.null(),
  }
}

///|
pub impl @valuation.PricingEngineArguments for MtMCrossCurrencyBasisSwapArguments with fn validate(
  self,
) raise {
  @valuation.PricingEngineArguments::validate(self.swap_arguments)
  @base.ql_require(
    !@base.is_null(self.resetting_leg_index),
    "Resetting leg index cannot be null",
  )
  @base.ql_require(
    !@base.is_null(self.constant_leg_index),
    "Constant leg index cannot be null",
  )
  @base.ql_require(
    self.resetting_leg_index < self.swap_arguments.legs.length(),
    "Resetting leg index out of range",
  )
  @base.ql_require(
    self.constant_leg_index < self.swap_arguments.legs.length(),
    "Constant leg index out of range",
  )
  @base.ql_require(
    self.resetting_leg_index != self.constant_leg_index,
    "Resetting leg and constant leg must be different",
  )
  @base.ql_require(
    !@base.is_null(self.fx_base_spread),
    "FX-base spread cannot be null",
  )
  @base.ql_require(
    !@base.is_null(self.fx_quote_spread),
    "FX-quote spread cannot be null",
  )
}

///|
pub(all) struct MtMCrossCurrencyBasisSwapResults {
  mut swap_results : @swaps.CrossCurrencySwapResults
  mut fair_fx_base_spread : Double
  mut fair_fx_quote_spread : Double
  mut fx_reset_rates : Array[Double]
  mut fx_reset_notionals : Array[Double]
}

///|
pub fn MtMCrossCurrencyBasisSwapResults::new() -> Self {
  {
    swap_results: @swaps.CrossCurrencySwapResults::new(),
    fair_fx_base_spread: @base.null(),
    fair_fx_quote_spread: @base.null(),
    fx_reset_rates: [],
    fx_reset_notionals: [],
  }
}

///|
pub fn MtMCrossCurrencyBasisSwapResults::reset(self : Self) -> Unit {
  self.swap_results.reset()
  self.fair_fx_base_spread = @base.null()
  self.fair_fx_quote_spread = @base.null()
  self.fx_reset_rates = []
  self.fx_reset_notionals = []
}

///|
pub impl @valuation.PricingEngineResults for MtMCrossCurrencyBasisSwapResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for MtMCrossCurrencyBasisSwapResults with fn instrument_results(
  self,
) {
  @valuation.InstrumentEngineResults::instrument_results(self.swap_results)
}

///|
pub(open) trait MtMCrossCurrencyBasisSwapEngine: @valuation.AbstractPricingEngine {
  fn mtm_core(Self) -> @valuation.GenericEngine[
    MtMCrossCurrencyBasisSwapArguments,
    MtMCrossCurrencyBasisSwapResults,
  ]
}

///|
/// Requires the MtM argument and result types at compile time (K0035).
/// QuantLib checks the argument type during setupArguments.
pub fn set_mtm_cross_currency_basis_swap_pricing_engine(
  swap : MtMCrossCurrencyBasisSwap,
  engine : &MtMCrossCurrencyBasisSwapEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    MtMCrossCurrencyBasisSwapEngine::mtm_core(engine),
    args => swap.setupArguments(args),
    results => swap.fetchResults(results),
  )
  @valuation.Instrument::set_pricing_engine(swap, Some(binding))
}

///|
pub fn MtMCrossCurrencyBasisSwap::new(
  type_ : Type,
  fx_base_nominal : Double,
  fx_base_currency : @currency.Currency,
  fx_base_schedule : @schedules.Schedule,
  fx_base_index : @indexes.IborIndex,
  fx_base_spread : Double,
  fx_base_gearing : Double,
  fx_quote_nominal : Double,
  fx_quote_currency : @currency.Currency,
  fx_quote_schedule : @schedules.Schedule,
  fx_quote_index : @indexes.IborIndex,
  fx_quote_spread : Double,
  fx_quote_gearing : Double,
  is_fx_base_currency_leg_resettable : Bool,
  fx_reset_fixing_days~ : Int32 = 0,
  fx_reset_fixing_calendar~ : @time.Calendar = @time.Calendar::new(),
  fx_base_payment_lag~ : Int32 = 0,
  fx_quote_payment_lag~ : Int32 = 0,
  fx_base_payment_convention~ : @time.BusinessDayConvention = @time.Following,
  fx_quote_payment_convention~ : @time.BusinessDayConvention = @time.Following,
  fx_base_compound_spread~ : Bool = false,
  fx_base_lookback_days~ : Int32 = @base.null(),
  fx_base_observation_shift~ : Bool = false,
  fx_base_lockout_days~ : Int32 = 0,
  fx_base_averaging_method~ : @core.RateAveraging = @core.Compound,
  fx_quote_compound_spread~ : Bool = false,
  fx_quote_lookback_days~ : Int32 = @base.null(),
  fx_quote_observation_shift~ : Bool = false,
  fx_quote_lockout_days~ : Int32 = 0,
  fx_quote_averaging_method~ : @core.RateAveraging = @core.Compound,
  telescopic_value_dates~ : Bool = false,
  use_indexed_coupons~ : Bool? = None,
  fx_base_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
  fx_quote_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
) -> Self raise @base.QlError {
  let fixing_calendar = if fx_reset_fixing_days != 0 &&
    fx_reset_fixing_calendar.empty() {
    if is_fx_base_currency_leg_resettable {
      fx_base_schedule.calendar()
    } else {
      fx_quote_schedule.calendar()
    }
  } else {
    fx_reset_fixing_calendar
  }
  let reset_convention = FxResetConvention::new(
    fixing_days=fx_reset_fixing_days,
    fixing_calendar~,
  )
  let base_leg = build_mtm_float_leg(
    fx_base_schedule, fx_base_index, fx_base_nominal, fx_base_spread, fx_base_gearing,
    fx_base_payment_lag, fx_base_payment_convention, fx_base_compound_spread, fx_base_lookback_days,
    fx_base_observation_shift, fx_base_lockout_days, fx_base_averaging_method, telescopic_value_dates,
    use_indexed_coupons, fx_base_stub_index_selection,
  )
  let quote_leg = build_mtm_float_leg(
    fx_quote_schedule, fx_quote_index, fx_quote_nominal, fx_quote_spread, fx_quote_gearing,
    fx_quote_payment_lag, fx_quote_payment_convention, fx_quote_compound_spread,
    fx_quote_lookback_days, fx_quote_observation_shift, fx_quote_lockout_days, fx_quote_averaging_method,
    telescopic_value_dates, use_indexed_coupons, fx_quote_stub_index_selection,
  )
  let base_start = @core.CashFlows::startDate(base_leg)
  let quote_start = @core.CashFlows::startDate(quote_leg)
  let earliest = if base_start < quote_start { base_start } else { quote_start }
  let base_end = @core.CashFlows::maturityDate(base_leg)
  let quote_end = @core.CashFlows::maturityDate(quote_leg)
  let maturity = if base_end > quote_end { base_end } else { quote_end }
  let constant_notional = if is_fx_base_currency_leg_resettable {
    fx_quote_nominal
  } else {
    fx_base_nominal
  }
  @base.ql_require(
    !@base.is_null(constant_notional),
    "Constant leg notional cannot be null",
  )
  @base.ql_require(
    constant_notional != 0.0,
    "Constant leg notional cannot be zero",
  )
  let resetting_schedule = if is_fx_base_currency_leg_resettable {
    fx_base_schedule
  } else {
    fx_quote_schedule
  }
  let resetting_convention = if is_fx_base_currency_leg_resettable {
    fx_base_payment_convention
  } else {
    fx_quote_payment_convention
  }
  let reset_index = if is_fx_base_currency_leg_resettable { 0 } else { 1 }
  let reset_leg : @core.Leg = []
  let mut previous_reset : FxReset? = None
  for flow in (if reset_index == 0 { base_leg } else { quote_leg }) {
    let coupon = match @coupons_swaps.as_floating_rate_coupon(flow) {
      Some(coupon) => coupon
      None =>
        @base.ql_fail("unexpected non-coupon cash flow on the resettable leg")
    }
    let reset = reset_convention.reset(@core.Coupon::accrual_start_date(coupon))
    let exchange_date = match previous_reset {
      Some(_) => reset.valueDate()
      None =>
        resetting_schedule
        .calendar()
        .adjust(earliest, convention=resetting_convention)
    }
    reset_leg.push(
      FxResetNotionalExchange::new(
        exchange_date,
        constant_notional,
        previous_reset,
        Some(reset),
      ),
    )
    reset_leg.push(FxResetCoupon::new(coupon, constant_notional, reset))
    previous_reset = Some(reset)
  }
  reset_leg.push(
    FxResetNotionalExchange::new(
      resetting_schedule
      .calendar()
      .adjust(maturity, convention=resetting_convention),
      constant_notional,
      previous_reset,
      None,
    ),
  )
  @swaps.CrossCurrencySwap::sort_leg_by_date(reset_leg)
  let base_leg = if reset_index == 0 {
    reset_leg
  } else {
    @swaps.CrossCurrencySwap::add_notional_exchanges_to_leg(
      base_leg,
      fx_base_schedule.calendar(),
      earliest,
      maturity,
      fx_base_payment_convention,
      fx_base_nominal,
    )
    base_leg
  }
  let quote_leg = if reset_index == 1 {
    reset_leg
  } else {
    @swaps.CrossCurrencySwap::add_notional_exchanges_to_leg(
      quote_leg,
      fx_quote_schedule.calendar(),
      earliest,
      maturity,
      fx_quote_payment_convention,
      fx_quote_nominal,
    )
    quote_leg
  }
  let pays_base = type_ == PayFxBaseCurrency
  let base = @swaps.CrossCurrencySwap::with_legs(
    [base_leg, quote_leg],
    [pays_base, !pays_base],
    [fx_base_currency, fx_quote_currency],
  )
  {
    base,
    type_,
    fx_base_nominal,
    fx_base_currency,
    fx_base_schedule,
    fx_base_index,
    fx_base_spread,
    fx_base_gearing,
    fx_base_stub_index_selection,
    fx_quote_nominal,
    fx_quote_currency,
    fx_quote_schedule,
    fx_quote_index,
    fx_quote_spread,
    fx_quote_gearing,
    fx_quote_stub_index_selection,
    is_fx_base_currency_leg_resettable,
    fx_reset_convention: reset_convention,
    fx_base_payment_convention,
    fx_quote_payment_convention,
    fair_fx_base_spread: @base.null(),
    fair_fx_quote_spread: @base.null(),
    fx_reset_rates: [],
    fx_reset_notionals: [],
  }
}

///|
fn build_mtm_float_leg(
  schedule : @schedules.Schedule,
  index : @indexes.IborIndex,
  nominal : Double,
  spread : Double,
  gearing : Double,
  payment_lag : Int32,
  payment_convention : @time.BusinessDayConvention,
  compound_spread : Bool,
  lookback_days : Int32,
  observation_shift : Bool,
  lockout_days : Int32,
  averaging_method : @core.RateAveraging,
  telescopic_value_dates : Bool,
  use_indexed_coupons : Bool?,
  stub_selection : @coupons_swaps.StubIndexSelection,
) -> @core.Leg raise @base.QlError {
  match @indexes.OvernightIndex::from_ibor_index(index) {
    Some(overnight) =>
      @coupons_swaps.OvernightLeg::new(schedule, overnight)
      .withNotionals([nominal])
      .withSpreads([spread])
      .withGearings([gearing])
      .withPaymentAdjustment(payment_convention)
      .withPaymentCalendar(schedule.calendar())
      .withPaymentLag(payment_lag)
      .compoundingSpreadDaily(value=compound_spread)
      .withLookbackDays(lookback_days)
      .withObservationShift(value=observation_shift)
      .withLockoutDays(lockout_days)
      .withAveragingMethod(averaging_method)
      .withTelescopicValueDates(value=telescopic_value_dates)
      .build()
    None => {
      let leg = @coupons_swaps.IborLeg::new(schedule, index)
        .with_notionals([nominal])
        .with_spreads([spread])
        .with_gearings([gearing])
        .with_payment_adjustment(payment_convention)
        .with_payment_calendar(schedule.calendar())
        .with_payment_lag(payment_lag)
        .with_stub_index_selection(stub_selection)
      let leg = match use_indexed_coupons {
        Some(enabled) => leg.with_indexed_coupons(indexed=enabled)
        None => leg
      }
      leg.build()
    }
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::type_(self : Self) -> Type {
  self.type_
}

///|
pub fn MtMCrossCurrencyBasisSwap::paysFxBaseCurrency(self : Self) -> Bool {
  self.type_ == PayFxBaseCurrency
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxBaseNominal(self : Self) -> Double {
  self.fx_base_nominal
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxBaseCurrency(
  self : Self,
) -> @currency.Currency {
  self.fx_base_currency
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxBaseSchedule(
  self : Self,
) -> @schedules.Schedule {
  self.fx_base_schedule
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxBaseIndex(
  self : Self,
) -> @indexes.IborIndex {
  self.fx_base_index
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxBaseSpread(self : Self) -> Double {
  self.fx_base_spread
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxBaseGearing(self : Self) -> Double {
  self.fx_base_gearing
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxBaseStubIndexSelection(
  self : Self,
) -> @coupons_swaps.StubIndexSelection {
  self.fx_base_stub_index_selection
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxQuoteNominal(self : Self) -> Double {
  self.fx_quote_nominal
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxQuoteCurrency(
  self : Self,
) -> @currency.Currency {
  self.fx_quote_currency
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxQuoteSchedule(
  self : Self,
) -> @schedules.Schedule {
  self.fx_quote_schedule
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxQuoteIndex(
  self : Self,
) -> @indexes.IborIndex {
  self.fx_quote_index
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxQuoteSpread(self : Self) -> Double {
  self.fx_quote_spread
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxQuoteGearing(self : Self) -> Double {
  self.fx_quote_gearing
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxQuoteStubIndexSelection(
  self : Self,
) -> @coupons_swaps.StubIndexSelection {
  self.fx_quote_stub_index_selection
}

///|
pub fn MtMCrossCurrencyBasisSwap::payNominal(self : Self) -> Double {
  if self.paysFxBaseCurrency() {
    self.fx_base_nominal
  } else {
    self.fx_quote_nominal
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::payCurrency(
  self : Self,
) -> @currency.Currency {
  if self.paysFxBaseCurrency() {
    self.fx_base_currency
  } else {
    self.fx_quote_currency
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::paySchedule(
  self : Self,
) -> @schedules.Schedule {
  if self.paysFxBaseCurrency() {
    self.fx_base_schedule
  } else {
    self.fx_quote_schedule
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::payIndex(self : Self) -> @indexes.IborIndex {
  if self.paysFxBaseCurrency() {
    self.fx_base_index
  } else {
    self.fx_quote_index
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::paySpread(self : Self) -> Double {
  if self.paysFxBaseCurrency() {
    self.fx_base_spread
  } else {
    self.fx_quote_spread
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::payGearing(self : Self) -> Double {
  if self.paysFxBaseCurrency() {
    self.fx_base_gearing
  } else {
    self.fx_quote_gearing
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::recNominal(self : Self) -> Double {
  if self.paysFxBaseCurrency() {
    self.fx_quote_nominal
  } else {
    self.fx_base_nominal
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::recCurrency(
  self : Self,
) -> @currency.Currency {
  if self.paysFxBaseCurrency() {
    self.fx_quote_currency
  } else {
    self.fx_base_currency
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::recSchedule(
  self : Self,
) -> @schedules.Schedule {
  if self.paysFxBaseCurrency() {
    self.fx_quote_schedule
  } else {
    self.fx_base_schedule
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::recIndex(self : Self) -> @indexes.IborIndex {
  if self.paysFxBaseCurrency() {
    self.fx_quote_index
  } else {
    self.fx_base_index
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::recSpread(self : Self) -> Double {
  if self.paysFxBaseCurrency() {
    self.fx_quote_spread
  } else {
    self.fx_base_spread
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::recGearing(self : Self) -> Double {
  if self.paysFxBaseCurrency() {
    self.fx_quote_gearing
  } else {
    self.fx_base_gearing
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::isFxBaseCurrencyLegResettable(
  self : Self,
) -> Bool {
  self.is_fx_base_currency_leg_resettable
}

///|
pub fn MtMCrossCurrencyBasisSwap::resettingLegIndex(self : Self) -> Int32 {
  if self.is_fx_base_currency_leg_resettable {
    0
  } else {
    1
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::constantLegIndex(self : Self) -> Int32 {
  if self.is_fx_base_currency_leg_resettable {
    1
  } else {
    0
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::resettingLeg(self : Self) -> @core.Leg {
  @swap.Swap::legs(self.base)[self.resettingLegIndex()]
}

///|
pub fn MtMCrossCurrencyBasisSwap::constantLeg(self : Self) -> @core.Leg {
  @swap.Swap::legs(self.base)[self.constantLegIndex()]
}

///|
pub fn MtMCrossCurrencyBasisSwap::constantLegNotional(self : Self) -> Double {
  if self.is_fx_base_currency_leg_resettable {
    self.fx_quote_nominal
  } else {
    self.fx_base_nominal
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxResetFixingDays(self : Self) -> Int32 {
  self.fx_reset_convention.fixingDays()
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxResetFixingCalendar(
  self : Self,
) -> @time.Calendar {
  self.fx_reset_convention.fixingCalendar()
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxBasePaymentConvention(
  self : Self,
) -> @time.BusinessDayConvention {
  self.fx_base_payment_convention
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxQuotePaymentConvention(
  self : Self,
) -> @time.BusinessDayConvention {
  self.fx_quote_payment_convention
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxResetRates(
  self : Self,
) -> Array[Double] raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  self.fx_reset_rates.copy()
}

///|
pub fn MtMCrossCurrencyBasisSwap::fxResetNotionals(
  self : Self,
) -> Array[Double] raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  self.fx_reset_notionals.copy()
}

///|
pub fn MtMCrossCurrencyBasisSwap::fairFxBaseSpread(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  @base.ql_require(
    !@base.is_null(self.fair_fx_base_spread),
    "Fair FX-base spread is not available",
  )
  self.fair_fx_base_spread
}

///|
pub fn MtMCrossCurrencyBasisSwap::fairFxQuoteSpread(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  @base.ql_require(
    !@base.is_null(self.fair_fx_quote_spread),
    "Fair FX-quote spread is not available",
  )
  self.fair_fx_quote_spread
}

///|
pub fn MtMCrossCurrencyBasisSwap::fairPaySpread(
  self : Self,
) -> Double raise @base.QlError {
  if self.paysFxBaseCurrency() {
    self.fairFxBaseSpread()
  } else {
    self.fairFxQuoteSpread()
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::fairRecSpread(
  self : Self,
) -> Double raise @base.QlError {
  if self.paysFxBaseCurrency() {
    self.fairFxQuoteSpread()
  } else {
    self.fairFxBaseSpread()
  }
}

///|
pub fn MtMCrossCurrencyBasisSwap::setupArguments(
  self : Self,
  arguments : MtMCrossCurrencyBasisSwapArguments,
) -> Unit {
  self.base.setup_arguments(arguments.swap_arguments)
  arguments.resetting_leg_index = self.resettingLegIndex()
  arguments.constant_leg_index = self.constantLegIndex()
  arguments.fx_reset_fixing_days = self.fxResetFixingDays()
  arguments.fx_reset_fixing_calendar = self.fxResetFixingCalendar()
  arguments.fx_base_spread = self.fx_base_spread
  arguments.fx_quote_spread = self.fx_quote_spread
}

///|
pub fn MtMCrossCurrencyBasisSwap::fetchResults(
  self : Self,
  results : MtMCrossCurrencyBasisSwapResults,
) -> Unit raise @base.QlError {
  self.base.fetch_results(results.swap_results)
  self.fair_fx_base_spread = results.fair_fx_base_spread
  self.fair_fx_quote_spread = results.fair_fx_quote_spread
  self.fx_reset_rates = results.fx_reset_rates.copy()
  self.fx_reset_notionals = results.fx_reset_notionals.copy()
  self.fill_missing_fair_spreads(results.swap_results.swap_results)
}

///|
/// Handles the CrossCurrencySwap::results branch of C++ fetchResults.
pub fn MtMCrossCurrencyBasisSwap::fetch_cross_currency_results(
  self : Self,
  results : @swaps.CrossCurrencySwapResults,
) -> Unit raise @base.QlError {
  self.base.fetch_results(results)
  self.clear_mtm_results()
  self.fill_missing_fair_spreads(results.swap_results)
}

///|
fn MtMCrossCurrencyBasisSwap::fill_missing_fair_spreads(
  self : Self,
  results : @swap.SwapResults,
) -> Unit raise @base.QlError {
  let npv = results.instrument_results.value.unwrap_or(@base.null())
  if @base.is_null(self.fair_fx_base_spread) {
    self.fair_fx_base_spread = fair_spread_from_bps(
      self.fx_base_spread,
      npv,
      results.leg_bps.get(0),
      "cannot calculate fair FX-base spread: null leg BPS",
    )
  }
  if @base.is_null(self.fair_fx_quote_spread) {
    self.fair_fx_quote_spread = fair_spread_from_bps(
      self.fx_quote_spread,
      npv,
      results.leg_bps.get(1),
      "cannot calculate fair FX-quote spread: null leg BPS",
    )
  }
}

///|
fn fair_spread_from_bps(
  spread : Double,
  npv : Double,
  leg_bps : Double?,
  zero_bps_message : String,
) -> Double raise @base.QlError {
  match leg_bps {
    Some(bps) if !@base.is_null(bps) => {
      @base.ql_require(bps != 0.0, zero_bps_message)
      spread - npv / (bps / 1.0e-4)
    }
    _ => @base.null()
  }
}

///|
fn MtMCrossCurrencyBasisSwap::clear_mtm_results(self : Self) -> Unit {
  self.fair_fx_base_spread = @base.null()
  self.fair_fx_quote_spread = @base.null()
  self.fx_reset_rates = []
  self.fx_reset_notionals = []
}

///|
pub fn MtMCrossCurrencyBasisSwapArguments::validate(
  self : MtMCrossCurrencyBasisSwapArguments,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => @valuation.PricingEngineArguments::validate(self))
}

///|
pub impl @observe.Observable for MtMCrossCurrencyBasisSwap with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @swap.Swap for MtMCrossCurrencyBasisSwap with fn swap_base(self) {
  @swap.Swap::swap_base(self.base)
}

///|
pub impl @swap.Swap for MtMCrossCurrencyBasisSwap with fn setup_arguments(
  self,
  args,
) raise {
  @swap.Swap::setup_arguments(self.base, args)
}

///|
pub impl @swap.Swap for MtMCrossCurrencyBasisSwap with fn fetch_results(
  self,
  results,
) raise {
  @swap.Swap::fetch_results(self.base, results)
}

///|
/// Currency of the leg at the given FX-pair index.
pub fn MtMCrossCurrencyBasisSwap::leg_currency(
  self : Self,
  index : Int32,
) -> @currency.Currency raise @base.QlError {
  self.base.leg_currency(index)
}

///|
pub fn MtMCrossCurrencyBasisSwap::in_ccy_leg_npv(
  self : Self,
  index : Int32,
) -> Double raise @base.QlError {
  ignore(self.base.leg_currency(index))
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  self.base.in_ccy_leg_npv(index)
}

///|
pub fn MtMCrossCurrencyBasisSwap::in_ccy_leg_bps(
  self : Self,
  index : Int32,
) -> Double raise @base.QlError {
  ignore(self.base.leg_currency(index))
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  self.base.in_ccy_leg_bps(index)
}

///|
pub fn MtMCrossCurrencyBasisSwap::npv_date_discounts(
  self : Self,
  index : Int32,
) -> Double raise @base.QlError {
  ignore(self.base.leg_currency(index))
  @base.ql_wrap(() => @valuation.Instrument::calculate(self))
  self.base.npv_date_discounts(index)
}

///|
pub impl @valuation.Instrument for MtMCrossCurrencyBasisSwap with fn base(self) {
  @valuation.Instrument::base(self.base)
}

///|
pub impl @valuation.Instrument for MtMCrossCurrencyBasisSwap with fn is_expired(
  self,
) raise {
  @base.ql_wrap(() => @valuation.Instrument::is_expired(self.base))
}

///|
pub impl @valuation.Instrument for MtMCrossCurrencyBasisSwap with fn setup_expired(
  self,
) raise {
  @base.ql_wrap(() => @valuation.Instrument::setup_expired(self.base))
  self.clear_mtm_results()
}

///|
pub impl @valuation.Instrument for MtMCrossCurrencyBasisSwap with fn deep_update(
  self,
) {
  @valuation.Instrument::deep_update(self.base)
}

///|
pub impl @valuation.Instrument for MtMCrossCurrencyBasisSwap
