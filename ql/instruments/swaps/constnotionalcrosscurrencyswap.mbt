// Ported from QuantLib v1.44 ql/instruments/constnotionalcrosscurrencyswap.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Quaternion Risk Management Ltd
// Copyright (C) 2025 Paolo D'Elia
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// Generic constant-notional cross-currency swap.
pub struct ConstNotionalCrossCurrencySwap {
  priv cross_currency_swap_ : CrossCurrencySwap
}

///|
/// These aliases retain the inherited C++ arguments/results contract.
pub type ConstNotionalCrossCurrencySwapArguments = CrossCurrencySwapArguments

///|
pub type ConstNotionalCrossCurrencySwapResults = CrossCurrencySwapResults

///|
pub(open) trait ConstNotionalCrossCurrencySwapEngine: CrossCurrencySwapEngine {}

///|
pub fn ConstNotionalCrossCurrencySwap::new(
  first_leg : Array[&@core.CashFlow],
  first_leg_currency : @currency.Currency,
  second_leg : Array[&@core.CashFlow],
  second_leg_currency : @currency.Currency,
) -> Self raise @base.QlError {
  {
    cross_currency_swap_: CrossCurrencySwap::new(
      first_leg, first_leg_currency, second_leg, second_leg_currency,
    ),
  }
}

///|
pub fn ConstNotionalCrossCurrencySwap::with_legs(
  legs : Array[Array[&@core.CashFlow]],
  payer : Array[Bool],
  currencies : Array[@currency.Currency],
) -> Self raise @base.QlError {
  {
    cross_currency_swap_: CrossCurrencySwap::with_legs(legs, payer, currencies),
  }
}

///|
/// Protected C++ constructor used by derived swaps that build their own legs.
pub fn ConstNotionalCrossCurrencySwap::with_number_of_legs(
  number_of_legs : Int32,
) -> Self raise @base.QlError {
  {
    cross_currency_swap_: CrossCurrencySwap::with_number_of_legs(number_of_legs),
  }
}

///|
/// Sets a leg and its currency on a swap created with `with_number_of_legs`.
pub fn ConstNotionalCrossCurrencySwap::set_leg(
  self : Self,
  index : Int32,
  leg : Array[&@core.CashFlow],
  pays : Bool,
  currency : @currency.Currency,
) -> Unit raise @base.QlError {
  self.cross_currency_swap_.set_leg(index, leg, pays, currency)
}

///|
pub fn ConstNotionalCrossCurrencySwap::leg_currency(
  self : Self,
  index : Int32,
) -> @currency.Currency raise @base.QlError {
  self.cross_currency_swap_.leg_currency(index)
}

///|
pub fn ConstNotionalCrossCurrencySwap::in_ccy_leg_npv(
  self : Self,
  index : Int32,
) -> Double raise @base.QlError {
  self.cross_currency_swap_.in_ccy_leg_npv(index)
}

///|
pub fn ConstNotionalCrossCurrencySwap::in_ccy_leg_bps(
  self : Self,
  index : Int32,
) -> Double raise @base.QlError {
  self.cross_currency_swap_.in_ccy_leg_bps(index)
}

///|
pub fn ConstNotionalCrossCurrencySwap::npv_date_discounts(
  self : Self,
  index : Int32,
) -> Double raise @base.QlError {
  self.cross_currency_swap_.npv_date_discounts(index)
}

///|
pub impl @observe.Observable for ConstNotionalCrossCurrencySwap with fn node(
  self,
) {
  @observe.Observable::node(self.cross_currency_swap_)
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencySwap with fn base(
  self,
) {
  @valuation.Instrument::base(self.cross_currency_swap_)
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencySwap with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.cross_currency_swap_)
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencySwap with fn setup_expired(
  self,
) {
  @valuation.Instrument::setup_expired(self.cross_currency_swap_)
}

///|
pub impl @valuation.Instrument for ConstNotionalCrossCurrencySwap with fn deep_update(
  self,
) {
  @valuation.Instrument::deep_update(self.cross_currency_swap_)
}

///|
pub impl @swap.Swap for ConstNotionalCrossCurrencySwap with fn swap_base(self) {
  @swap.Swap::swap_base(self.cross_currency_swap_)
}

///|
pub impl CrossCurrencySwapSubclass for ConstNotionalCrossCurrencySwap with fn cross_currency_swap(
  self,
) {
  self.cross_currency_swap_
}

///|
pub impl @swap.Swap for ConstNotionalCrossCurrencySwap with fn setup_arguments(
  self,
  arguments,
) raise {
  @swap.Swap::setup_arguments(self.cross_currency_swap_, arguments)
}

///|
pub impl @swap.Swap for ConstNotionalCrossCurrencySwap with fn fetch_results(
  self,
  results,
) raise {
  @swap.Swap::fetch_results(self.cross_currency_swap_, results)
}

///|
pub fn ConstNotionalCrossCurrencySwap::setup_arguments(
  self : Self,
  arguments : ConstNotionalCrossCurrencySwapArguments,
) -> Unit {
  self.cross_currency_swap_.setup_arguments(arguments)
}

///|
pub fn ConstNotionalCrossCurrencySwap::fetch_results(
  self : Self,
  results : ConstNotionalCrossCurrencySwapResults,
) -> Unit raise @base.QlError {
  self.cross_currency_swap_.fetch_results(results)
}

///|
pub fn[T : CrossCurrencySwapSubclass] set_const_notional_cross_currency_swap_pricing_engine(
  swap : T,
  engine : &ConstNotionalCrossCurrencySwapEngine,
) -> Unit raise @base.QlError {
  set_cross_currency_swap_pricing_engine(swap, engine)
}
