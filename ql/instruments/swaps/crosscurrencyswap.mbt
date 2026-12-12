// Ported from QuantLib v1.44 ql/instruments/crosscurrencyswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/crosscurrencyswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Quaternion Risk Management Ltd
// Copyright (C) 2025 Paolo D'Elia
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// Generic cross-currency swap with per-leg currency results.
pub struct CrossCurrencySwap {
  priv base : @swap.SwapBase
  priv currencies_ : Array[@currency.Currency]
  priv mut in_ccy_leg_npv : Array[Double]
  priv mut in_ccy_leg_bps : Array[Double]
  priv mut npv_date_discounts : Array[Double]
}

///|
/// Cross-currency engine arguments corresponding to Swap::arguments.
pub(all) struct CrossCurrencySwapArguments {
  mut legs : Array[Array[&@core.CashFlow]]
  mut payer : Array[Double]
  mut currencies : Array[@currency.Currency]
}

///|
pub fn CrossCurrencySwapArguments::new() -> Self {
  { legs: [], payer: [], currencies: [], }
}

///|
pub impl @valuation.PricingEngineArguments for CrossCurrencySwapArguments with fn validate(
  self,
) raise {
  @base.ql_require(
    self.legs.length() == self.payer.length(),
    "number of legs and multipliers differ",
  )
  @base.ql_require(
    self.legs.length() == self.currencies.length(),
    "number of legs is not equal to number of currencies",
  )
}

///|
/// Additional results returned by a cross-currency pricing engine.
pub(all) struct CrossCurrencySwapResults {
  mut swap_results : @swap.SwapResults
  mut in_ccy_leg_npv : Array[Double]
  mut in_ccy_leg_bps : Array[Double]
  mut npv_date_discounts : Array[Double]
}

///|
pub fn CrossCurrencySwapResults::new() -> Self {
  {
    swap_results: @swap.SwapResults::new(),
    in_ccy_leg_npv: [],
    in_ccy_leg_bps: [],
    npv_date_discounts: [],
  }
}

///|
pub fn CrossCurrencySwapResults::reset(self : Self) -> Unit {
  self.swap_results.reset()
  self.in_ccy_leg_npv = []
  self.in_ccy_leg_bps = []
  self.npv_date_discounts = []
}

///|
pub impl @valuation.PricingEngineResults for CrossCurrencySwapResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for CrossCurrencySwapResults with fn instrument_results(
  self,
) {
  @valuation.InstrumentEngineResults::instrument_results(self.swap_results)
}

///|
pub(open) trait CrossCurrencySwapEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    CrossCurrencySwapArguments,
    CrossCurrencySwapResults,
  ]
}

///|
/// Extension interface for cross-currency swaps implemented in other packages.
/// The returned persistent value must share its SwapBase with the implementation
/// of Swap::swap_base and its InstrumentBase with Instrument::base.
pub(open) trait CrossCurrencySwapSubclass: @swap.Swap {
  fn cross_currency_swap(Self) -> CrossCurrencySwap
  fn subclass_is_expired(Self) -> Bool raise = _
  fn subclass_setup_expired(Self) -> Unit = _
  fn subclass_deep_update(Self) -> Unit = _
  fn subclass_setup_arguments(Self, CrossCurrencySwapArguments) -> Unit = _
  fn subclass_fetch_results(Self, CrossCurrencySwapResults) -> Unit raise = _
  fn reject_subclass_swap_arguments(Self, @swap.SwapArguments) -> Unit raise = _
  fn subclass_leg_currency(Self, Int32) -> @currency.Currency raise @base.QlError = _
  fn subclass_in_ccy_leg_npv(Self, Int32) -> Double raise @base.QlError = _
  fn subclass_in_ccy_leg_bps(Self, Int32) -> Double raise @base.QlError = _
  fn subclass_npv_date_discounts(Self, Int32) -> Double raise @base.QlError = _
}

///|
impl CrossCurrencySwapSubclass with fn subclass_is_expired(self) raise {
  @valuation.Instrument::is_expired(self.cross_currency_swap())
}

///|
impl CrossCurrencySwapSubclass with fn subclass_setup_expired(self) {
  let cross_currency_swap = self.cross_currency_swap()
  cross_currency_swap.base.setup_expired()
  cross_currency_swap.in_ccy_leg_npv.fill(0.0)
  cross_currency_swap.in_ccy_leg_bps.fill(0.0)
  cross_currency_swap.npv_date_discounts.fill(0.0)
}

///|
impl CrossCurrencySwapSubclass with fn subclass_deep_update(self) {
  self.cross_currency_swap().base.deep_update(self)
}

///|
impl CrossCurrencySwapSubclass with fn subclass_setup_arguments(self, arguments) {
  self.cross_currency_swap().setup_arguments(arguments)
}

///|
impl CrossCurrencySwapSubclass with fn subclass_fetch_results(self, results) raise {
  self.cross_currency_swap().fetch_results(results)
}

///|
impl CrossCurrencySwapSubclass with fn reject_subclass_swap_arguments(
  self,
  arguments,
) raise {
  let legs = @swap.Swap::legs(self)
  arguments.legs = legs
  arguments.payer = Array::makei(legs.length(), index => {
    if @swap.Swap::payer(self, index) {
      -1.0
    } else {
      1.0
    }
  })
  @base.ql_fail("The arguments are not of type cross currency swap")
}

///|
impl CrossCurrencySwapSubclass with fn subclass_leg_currency(self, index) raise {
  self.cross_currency_swap().leg_currency(index)
}

///|
impl CrossCurrencySwapSubclass with fn subclass_in_ccy_leg_npv(self, index) raise {
  let state = self.cross_currency_swap()
  calculate_cross_currency_leg(self, index, state.in_ccy_leg_npv.length())
  state.in_ccy_leg_npv[index]
}

///|
impl CrossCurrencySwapSubclass with fn subclass_in_ccy_leg_bps(self, index) raise {
  let state = self.cross_currency_swap()
  calculate_cross_currency_leg(self, index, state.in_ccy_leg_bps.length())
  state.in_ccy_leg_bps[index]
}

///|
impl CrossCurrencySwapSubclass with fn subclass_npv_date_discounts(self, index) raise {
  let state = self.cross_currency_swap()
  calculate_cross_currency_leg(self, index, state.npv_date_discounts.length())
  state.npv_date_discounts[index]
}

///|
pub fn CrossCurrencySwap::new(
  first_leg : Array[&@core.CashFlow],
  first_leg_currency : @currency.Currency,
  second_leg : Array[&@core.CashFlow],
  second_leg_currency : @currency.Currency,
) -> CrossCurrencySwap raise @base.QlError {
  new_cross_currency_swap([first_leg, second_leg], [true, false], [
    first_leg_currency, second_leg_currency,
  ])
}

///|
pub fn CrossCurrencySwap::with_legs(
  legs : Array[Array[&@core.CashFlow]],
  payer : Array[Bool],
  currencies : Array[@currency.Currency],
) -> Self raise @base.QlError {
  @base.ql_require(
    payer.length() == currencies.length(),
    "Size mismatch between payer (\{payer.length()}) and currencies (\{currencies.length()})",
  )
  new_cross_currency_swap(legs, payer, currencies)
}

///|
/// Protected C++ constructor for derived swaps that build their own legs.
pub fn CrossCurrencySwap::with_number_of_legs(
  number_of_legs : Int32,
) -> Self raise @base.QlError {
  @base.ql_require(number_of_legs >= 0, "negative number of legs")
  let base = @swap.SwapBase::with_number_of_legs(number_of_legs)
  {
    base,
    currencies_: Array::make(number_of_legs, Default::default()),
    in_ccy_leg_npv: Array::make(number_of_legs, 0.0),
    in_ccy_leg_bps: Array::make(number_of_legs, 0.0),
    npv_date_discounts: Array::make(number_of_legs, 0.0),
  }
}

///|
/// Initializes a leg and its currency for a derived cross-currency swap.
pub fn CrossCurrencySwap::set_leg(
  self : Self,
  index : Int32,
  leg : Array[&@core.CashFlow],
  pays : Bool,
  currency : @currency.Currency,
) -> Unit raise @base.QlError {
  require_cross_currency_leg(index, self.base.legs.length())
  for cashflow in leg {
    @observe.Node::register_with(
      self.base.instrument().node(),
      @observe.Observable::node(cashflow),
    )
  }
  self.base.legs[index] = leg.copy()
  self.base.payer[index] = if pays { -1.0 } else { 1.0 }
  self.currencies_[index] = currency
}

///|
fn new_cross_currency_swap(
  legs : Array[Array[&@core.CashFlow]],
  payer : Array[Bool],
  currencies : Array[@currency.Currency],
) -> CrossCurrencySwap raise @base.QlError {
  let base = @swap.SwapBase::with_legs(legs, payer)
  let size = legs.length()
  {
    base,
    currencies_: currencies.copy(),
    in_ccy_leg_npv: Array::make(size, 0.0),
    in_ccy_leg_bps: Array::make(size, 0.0),
    npv_date_discounts: Array::make(size, 0.0),
  }
}

///|
pub fn CrossCurrencySwap::leg_currency(
  self : Self,
  index : Int32,
) -> @currency.Currency raise @base.QlError {
  require_cross_currency_leg(index, self.currencies_.length())
  self.currencies_[index]
}

///|
pub fn CrossCurrencySwap::in_ccy_leg_npv(
  self : Self,
  index : Int32,
) -> Double raise @base.QlError {
  CrossCurrencySwapSubclass::subclass_in_ccy_leg_npv(self, index)
}

///|
pub fn CrossCurrencySwap::in_ccy_leg_bps(
  self : Self,
  index : Int32,
) -> Double raise @base.QlError {
  CrossCurrencySwapSubclass::subclass_in_ccy_leg_bps(self, index)
}

///|
pub fn CrossCurrencySwap::npv_date_discounts(
  self : Self,
  index : Int32,
) -> Double raise @base.QlError {
  CrossCurrencySwapSubclass::subclass_npv_date_discounts(self, index)
}

///|
fn calculate_cross_currency_leg(
  swap : &@valuation.Instrument,
  index : Int32,
  count : Int32,
) -> Unit raise @base.QlError {
  require_cross_currency_leg(index, count)
  @base.ql_wrap(() => @valuation.Instrument::calculate(swap))
}

///|
fn require_cross_currency_leg(
  index : Int32,
  count : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(index >= 0 && index < count, "leg# \{index} doesn't exist!")
}

///|
fn copy_cross_values(
  values : Array[Double],
  count : Int32,
  label : String,
) -> Array[Double] raise @base.QlError {
  if values.length() == 0 {
    Array::make(count, @base.null())
  } else {
    @base.ql_require(
      values.length() == count,
      "Wrong number of in currency leg \{label} returned by engine",
    )
    values.copy()
  }
}

///|
pub impl @observe.Observable for CrossCurrencySwap with fn node(self) {
  self.base.instrument().node()
}

///|
pub impl @valuation.Instrument for CrossCurrencySwap with fn base(self) {
  self.base.instrument()
}

///|
pub impl @valuation.Instrument for CrossCurrencySwap with fn is_expired(self) raise {
  self.base.is_expired()
}

///|
pub impl @valuation.Instrument for CrossCurrencySwap with fn setup_expired(self) {
  CrossCurrencySwapSubclass::subclass_setup_expired(self)
}

///|
pub impl @valuation.Instrument for CrossCurrencySwap with fn deep_update(self) {
  CrossCurrencySwapSubclass::subclass_deep_update(self)
}

///|
pub impl @swap.Swap for CrossCurrencySwap with fn swap_base(self) {
  self.base
}

///|
pub impl CrossCurrencySwapSubclass for CrossCurrencySwap with fn cross_currency_swap(
  self,
) {
  self
}

///|
pub impl @swap.Swap for CrossCurrencySwap with fn setup_arguments(
  self,
  arguments,
) raise {
  arguments.legs = self.base.legs.map(leg => leg.copy())
  arguments.payer = self.base.payer.copy()
  @base.ql_fail("The arguments are not of type cross currency swap")
}

///|
pub fn CrossCurrencySwap::setup_arguments(
  self : Self,
  arguments : CrossCurrencySwapArguments,
) -> Unit {
  arguments.legs = self.base.legs.map(leg => leg.copy())
  arguments.payer = self.base.payer.copy()
  arguments.currencies = self.currencies_.copy()
}

///|
pub fn CrossCurrencySwap::fetch_results(
  self : Self,
  results : CrossCurrencySwapResults,
) -> Unit raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @swap.Swap::fetch_results(self.base, results.swap_results)
  })
  self.in_ccy_leg_npv = copy_cross_values(
    results.in_ccy_leg_npv,
    self.in_ccy_leg_npv.length(),
    "NPVs",
  )
  self.in_ccy_leg_bps = copy_cross_values(
    results.in_ccy_leg_bps,
    self.in_ccy_leg_bps.length(),
    "BPSs",
  )
  self.npv_date_discounts = copy_cross_values(
    results.npv_date_discounts,
    self.npv_date_discounts.length(),
    "NPV date discounts",
  )
}

///|
pub impl @swap.Swap for CrossCurrencySwap with fn fetch_results(self, results) raise {
  @base.ql_wrap(fn() raise { @swap.Swap::fetch_results(self.base, results) })
  @base.ql_fail("The results are not of type cross currency swap")
}

///|
pub fn[T : CrossCurrencySwapSubclass] set_cross_currency_swap_pricing_engine(
  swap : T,
  engine : &CrossCurrencySwapEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    CrossCurrencySwapEngine::core(engine),
    fn(arguments) raise {
      CrossCurrencySwapSubclass::subclass_setup_arguments(swap, arguments)
    },
    results => CrossCurrencySwapSubclass::subclass_fetch_results(swap, results),
  )
  @valuation.Instrument::set_pricing_engine(swap, Some(binding))
}

///|
/// Adds initial and final notional exchanges to a leg. This is protected in C++.
pub fn CrossCurrencySwap::add_notional_exchanges_to_leg(
  leg : Array[&@core.CashFlow],
  calendar : @time.Calendar,
  earliest_date : @time.Date,
  maturity_date : @time.Date,
  convention : @time.BusinessDayConvention,
  nominal : Double,
  payment_lag~ : Int32 = 0,
) -> Unit raise @base.QlError {
  let initial_date = calendar.advance(
    earliest_date,
    payment_lag,
    @time.Days,
    convention~,
  )
  leg.insert(0, @core.SimpleCashFlow::new(-nominal, initial_date))
  let final_date = calendar.advance(
    maturity_date,
    payment_lag,
    @time.Days,
    convention~,
  )
  leg.push(@core.SimpleCashFlow::new(nominal, final_date))
  CrossCurrencySwap::sort_leg_by_date(leg)
}

///|
/// Sorts a cash-flow leg by payment date. This is protected in C++.
pub fn CrossCurrencySwap::sort_leg_by_date(
  leg : Array[&@core.CashFlow],
) -> Unit {
  leg.sort_by((left, right) => {
    let left_date = @observe.Event::date(left)
    let right_date = @observe.Event::date(right)
    if left_date < right_date {
      -1
    } else if left_date > right_date {
      1
    } else {
      0
    }
  })
}
