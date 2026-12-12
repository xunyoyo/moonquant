// Ported from QuantLib v1.44 ql/instruments/zerocouponinflationswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/zerocouponinflationswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2009 Chris Kenyon
// Copyright (C) 2009 StatPro Italia srl
// Copyright (C) 2021 Ralf Konrad Eckel

///|
/// Zero-coupon inflation-indexed swap.
pub struct ZeroCouponInflationSwap {
  priv base : @swap.SwapBase
  priv type_ : @swap.SwapType
  priv nominal_ : Double
  priv start_date_ : @time.Date
  priv maturity_date_ : @time.Date
  priv fixed_calendar_ : @time.Calendar
  priv fixed_convention_ : @time.BusinessDayConvention
  priv fixed_rate_ : Double
  priv inflation_index_ : @inflation_index.ZeroInflationIndex
  priv observation_lag_ : @time.Period
  priv observation_interpolation_ : @inflation_index.InterpolationType
  priv adjust_observation_dates_ : Bool
  priv inflation_calendar_ : @time.Calendar
  priv inflation_convention_ : @time.BusinessDayConvention
  priv day_counter_ : @time.DayCounter
  priv base_date_ : @time.Date
  priv observation_date_ : @time.Date
  priv inflation_cashflow : @inflation_cashflows.ZeroInflationCashFlow
}

///|
/// Engine arguments add the quoted fixed rate to the ordinary swap data.
pub(all) struct ZeroCouponInflationSwapArguments {
  mut legs : Array[Array[&@core.CashFlow]]
  mut payer : Array[Double]
  mut fixed_rate : Double
}

///|
pub fn ZeroCouponInflationSwapArguments::new() -> Self {
  { legs: [], payer: [], fixed_rate: 0.0, }
}

///|
pub impl @valuation.PricingEngineArguments for ZeroCouponInflationSwapArguments with fn validate(
  self,
) raise {
  @base.ql_require(
    self.legs.length() == self.payer.length(),
    "number of legs and multipliers differ",
  )
}

///|
pub(open) trait ZeroCouponInflationSwapEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    ZeroCouponInflationSwapArguments,
    @swap.SwapResults,
  ]
}

///|
pub fn ZeroCouponInflationSwap::new(
  type_ : @swap.SwapType,
  nominal : Double,
  start_date : @time.Date,
  maturity : @time.Date,
  fixed_calendar : @time.Calendar,
  fixed_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  fixed_rate : Double,
  inflation_index : @inflation_index.ZeroInflationIndex,
  observation_lag : @time.Period,
  observation_interpolation : @inflation_index.InterpolationType,
  adjust_observation_dates~ : Bool = false,
  inflation_calendar? : @time.Calendar,
  inflation_convention? : @time.BusinessDayConvention,
) -> Self raise @base.QlError {
  let effective_interpolation = match observation_interpolation {
    @inflation_index.AsIndex => @inflation_index.Flat
    other => other
  }
  if effective_interpolation == @inflation_index.Linear {
    let period_shift = @time.Period::from_frequency(
      @inflation_index.InflationIndex::frequency(inflation_index),
    )
    @base.ql_require(
      observation_lag
      .sub_checked(period_shift)
      .greater_equal(
        @inflation_index.InflationIndex::availability_lag(inflation_index),
      ),
      "inconsistency between swap observation lag, interpolated index period and index availability: need (obsLag-index period) >= availLag",
    )
  } else {
    @base.ql_require(
      @inflation_index.InflationIndex::availability_lag(inflation_index).less_equal(
        observation_lag,
      ),
      "index tries to observe inflation fixings that do not yet exist: availability lag versus observation lag",
    )
  }
  let inflation_calendar = match inflation_calendar {
    Some(calendar) if !calendar.empty() => calendar
    _ => fixed_calendar
  }
  let inflation_convention = match inflation_convention {
    Some(@time.Following) | None => fixed_convention
    Some(convention) => convention
  }
  let inflation_payment_date = inflation_calendar.adjust(
    maturity,
    convention=inflation_convention,
  )
  let fixed_payment_date = fixed_calendar.adjust(
    maturity,
    convention=fixed_convention,
  )
  let inflation_cashflow = @inflation_cashflows.ZeroInflationCashFlow::new(
    nominal,
    inflation_index,
    observation_interpolation,
    start_date,
    maturity,
    observation_lag,
    inflation_payment_date,
    growth_only=true,
  )
  let fixed_time = day_counter.year_fraction(start_date, maturity)
  let fixed_amount = nominal *
    (@core_math.pow(1.0 + fixed_rate, fixed_time) - 1.0)
  let fixed_cashflow = @core.SimpleCashFlow::new(
    fixed_amount, fixed_payment_date,
  )
  let payer = match type_ {
    @swap.Payer => [false, true]
    @swap.Receiver => [true, false]
  }
  let base = @swap.SwapBase::with_legs(
    [[fixed_cashflow], [inflation_cashflow]],
    payer,
  )
  {
    base,
    type_,
    nominal_: nominal,
    start_date_: start_date,
    maturity_date_: maturity,
    fixed_calendar_: fixed_calendar,
    fixed_convention_: fixed_convention,
    fixed_rate_: fixed_rate,
    inflation_index_: inflation_index,
    observation_lag_: observation_lag.copy(),
    observation_interpolation_: observation_interpolation,
    adjust_observation_dates_: adjust_observation_dates,
    inflation_calendar_: inflation_calendar,
    inflation_convention_: inflation_convention,
    day_counter_: day_counter,
    base_date_: inflation_cashflow.base_date(),
    observation_date_: inflation_cashflow.fixing_date(),
    inflation_cashflow,
  }
}

///|
pub fn ZeroCouponInflationSwap::type_(self : Self) -> @swap.SwapType {
  self.type_
}

///|
pub fn ZeroCouponInflationSwap::nominal(self : Self) -> Double {
  self.nominal_
}

///|
pub fn ZeroCouponInflationSwap::start_date(self : Self) -> @time.Date {
  self.start_date_
}

///|
pub fn ZeroCouponInflationSwap::maturity_date(self : Self) -> @time.Date {
  self.maturity_date_
}

///|
pub fn ZeroCouponInflationSwap::fixed_calendar(self : Self) -> @time.Calendar {
  self.fixed_calendar_
}

///|
pub fn ZeroCouponInflationSwap::fixed_convention(
  self : Self,
) -> @time.BusinessDayConvention {
  self.fixed_convention_
}

///|
pub fn ZeroCouponInflationSwap::day_counter(self : Self) -> @time.DayCounter {
  self.day_counter_
}

///|
pub fn ZeroCouponInflationSwap::fixed_rate(self : Self) -> Double {
  self.fixed_rate_
}

///|
pub fn ZeroCouponInflationSwap::inflation_index(
  self : Self,
) -> @inflation_index.ZeroInflationIndex {
  self.inflation_index_
}

///|
pub fn ZeroCouponInflationSwap::observation_lag(self : Self) -> @time.Period {
  self.observation_lag_.copy()
}

///|
pub fn ZeroCouponInflationSwap::observation_interpolation(
  self : Self,
) -> @inflation_index.InterpolationType {
  self.observation_interpolation_
}

///|
pub fn ZeroCouponInflationSwap::adjust_observation_dates(self : Self) -> Bool {
  self.adjust_observation_dates_
}

///|
pub fn ZeroCouponInflationSwap::inflation_calendar(
  self : Self,
) -> @time.Calendar {
  self.inflation_calendar_
}

///|
pub fn ZeroCouponInflationSwap::inflation_convention(
  self : Self,
) -> @time.BusinessDayConvention {
  self.inflation_convention_
}

///|
pub fn ZeroCouponInflationSwap::fixed_leg(
  self : Self,
) -> Array[&@core.CashFlow] {
  self.base.legs[0].copy()
}

///|
pub fn ZeroCouponInflationSwap::inflation_leg(
  self : Self,
) -> Array[&@core.CashFlow] {
  self.base.legs[1].copy()
}

///|
pub fn ZeroCouponInflationSwap::fixed_leg_npv(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  checked_swap_result(self.base.leg_npv[0])
}

///|
pub fn ZeroCouponInflationSwap::inflation_leg_npv(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  checked_swap_result(self.base.leg_npv[1])
}

///|
fn checked_swap_result(value : Double?) -> Double raise @base.QlError {
  @base.ql_require(
    value is Some(result) && !@base.is_null(result),
    "result not available",
  )
  value.unwrap()
}

///|
pub fn ZeroCouponInflationSwap::fixed_leg_bps(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  let end_discount = self.base.end_discounts[0]
  @base.ql_require(
    end_discount is Some(value) && !@base.is_null(value),
    "cannot calculate fixedLegBPS because end discount is not populated",
  )
  let time = self.day_counter_.year_fraction(
    self.start_date_,
    self.maturity_date_,
  )
  let discount = self.base.payer[0] * end_discount.unwrap()
  discount *
  self.nominal_ *
  (
    @core_math.pow(1.0 + self.fixed_rate_ + 1.0e-4, time) -
    @core_math.pow(1.0 + self.fixed_rate_, time)
  )
}

///|
pub fn ZeroCouponInflationSwap::fair_rate(
  self : Self,
) -> Double raise @base.QlError {
  let amount = @core.CashFlow::amount(self.inflation_cashflow)
  let indexed = self.inflation_cashflow.indexed_cash_flow()
  let growth = amount / indexed.notional() + 1.0
  let time = self.day_counter_.year_fraction(
    self.start_date_,
    self.maturity_date_,
  )
  @core_math.pow(growth, 1.0 / time) - 1.0
}

///|
pub impl @observe.Observable for ZeroCouponInflationSwap with fn node(self) {
  self.base.instrument().node()
}

///|
pub impl @valuation.Instrument for ZeroCouponInflationSwap with fn base(self) {
  self.base.instrument()
}

///|
pub impl @valuation.Instrument for ZeroCouponInflationSwap with fn is_expired(
  self,
) raise {
  self.base.is_expired()
}

///|
pub impl @valuation.Instrument for ZeroCouponInflationSwap with fn setup_expired(
  self,
) {
  self.base.setup_expired()
}

///|
pub impl @valuation.Instrument for ZeroCouponInflationSwap with fn deep_update(
  self,
) {
  self.base.deep_update(self)
}

///|
pub impl @swap.Swap for ZeroCouponInflationSwap with fn swap_base(self) {
  self.base
}

///|
pub impl @swap.Swap for ZeroCouponInflationSwap with fn start_date(self) raise {
  self.start_date_
}

///|
pub impl @swap.Swap for ZeroCouponInflationSwap with fn maturity_date(self) raise {
  self.maturity_date_
}

///|
pub impl @swap.Swap for ZeroCouponInflationSwap with fn setup_arguments(
  self,
  arguments,
) {
  arguments.legs = self.base.legs.map(leg => leg.copy())
  arguments.payer = self.base.payer.copy()
}

///|
pub impl @swap.Swap for ZeroCouponInflationSwap with fn fetch_results(
  self,
  results,
) raise {
  @base.ql_wrap(fn() raise { @swap.Swap::fetch_results(self.base, results) })
}

///|
pub fn ZeroCouponInflationSwap::setup_arguments(
  self : Self,
  arguments : ZeroCouponInflationSwapArguments,
) -> Unit {
  arguments.legs = self.base.legs.map(leg => leg.copy())
  arguments.payer = self.base.payer.copy()
  arguments.fixed_rate = self.fixed_rate_
}

///|
pub fn set_zero_coupon_inflation_swap_pricing_engine(
  swap : ZeroCouponInflationSwap,
  engine : &ZeroCouponInflationSwapEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    ZeroCouponInflationSwapEngine::core(engine),
    fn(arguments) raise { swap.setup_arguments(arguments) },
    results => {
      @base.ql_wrap(fn() raise { @swap.Swap::fetch_results(swap, results) })
    },
  )
  @valuation.Instrument::set_pricing_engine(swap, Some(binding))
}
