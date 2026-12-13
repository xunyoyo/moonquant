// Ported from QuantLib v1.44 ql/indexes/swap/eurliborswap.hpp.
// Ported from QuantLib v1.44 ql/indexes/swap/eurliborswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2009 Ferdinando Ametrano
// Copyright (C) 2006, 2007, 2008 Ferdinando Ametrano
// Copyright (C) 2006 Chiara Fornarola

///|
fn new_eurliborswap(
  family_name : String,
  tenor : @time.Period,
  forwarding : @observe.Handle[&@yield.YieldTermStructure]?,
  discounting : @observe.Handle[&@yield.YieldTermStructure]?,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  let one_year = @time.Period::new(1, @time.Years)
  let floating_tenor = if tenor.greater_than(one_year) {
    @time.Period::new(6, @time.Months)
  } else {
    @time.Period::new(3, @time.Months)
  }
  @coupons_swaps.SwapIndexBase::new(
    family_name,
    tenor,
    2,
    @currencies.eur_currency(),
    @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
    one_year,
    @time.ModifiedFollowing,
    @daycounters.Thirty360::new(BondBasis).to_day_counter(),
    @ibor.EURLibor::new(floating_tenor, forwarding?).as_ibor_index(),
    discounting?,
  )
}

///|
/// EUR LIBOR ISDAFIX A swap-rate index.
pub struct EurLiborSwapIsdaFixA {
  priv base : @coupons_swaps.SwapIndexBase
}

///|
/// Constructs this swap index with forwarding and optional discounting curves.
pub fn EurLiborSwapIsdaFixA::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  discounting? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  {
    base: new_eurliborswap(
      "EurLiborSwapIsdaFixA", tenor, forwarding, discounting,
    ),
  }
}

///|
pub fn EurLiborSwapIsdaFixA::underlying_vanilla_swap(
  self : Self,
  fixing : @time.Date,
) -> @coupons_swaps.VanillaSwap raise {
  self.base.underlying_vanilla_swap(fixing)
}

///|
pub fn EurLiborSwapIsdaFixA::clone_with_curves(
  self : Self,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  discounting : @observe.Handle[&@yield.YieldTermStructure],
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_curves(forwarding, discounting)
}

///|
pub fn EurLiborSwapIsdaFixA::clone_with_tenor(
  self : Self,
  tenor : @time.Period,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_tenor(tenor)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixA with fn fixedLegTenor(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegTenor(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixA with fn fixedLegConvention(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegConvention(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixA with fn exogenousDiscount(
  self,
) {
  @coupons_swaps.SwapIndex::exogenousDiscount(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixA with fn discountingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::discountingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixA with fn forwardingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::forwardingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixA with fn iborIndex(
  self,
) {
  @coupons_swaps.SwapIndex::iborIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixA with fn overnightIndex(
  self,
) {
  @coupons_swaps.SwapIndex::overnightIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixA with fn underlyingSwap(
  self,
  fixing,
) {
  @coupons_swaps.SwapIndex::underlyingSwap(self.base, fixing)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixA with fn clone(
  self,
  forwarding,
) {
  @coupons_swaps.SwapIndex::clone(self.base, forwarding)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIsdaFixA with fn publish_self(
  self,
) {
  @coupons_swaps.publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIsdaFixA with fn base(self) {
  @indexes.InterestRateIndex::base(self.base)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIsdaFixA with fn maturity_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::maturity_date(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIsdaFixA with fn forecast_fixing(
  self,
  date,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIsdaFixA with fn value_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::value_date(self.base, date)
}

///|
pub impl @observe.Observable for EurLiborSwapIsdaFixA with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @curvebase.Index for EurLiborSwapIsdaFixA with fn name(self) {
  @curvebase.Index::name(self.base)
}

///|
pub impl @curvebase.Index for EurLiborSwapIsdaFixA with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.base)
}

///|
pub impl @curvebase.Index for EurLiborSwapIsdaFixA with fn is_valid_fixing_date(
  self,
  date,
) {
  @curvebase.Index::is_valid_fixing_date(self.base, date)
}

///|
pub impl @curvebase.Index for EurLiborSwapIsdaFixA with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) {
  @curvebase.Index::fixing(self.base, date, forecast_todays_fixing~)
}

///|
/// EUR LIBOR ISDAFIX B swap-rate index.
pub struct EurLiborSwapIsdaFixB {
  priv base : @coupons_swaps.SwapIndexBase
}

///|
/// Constructs this swap index with forwarding and optional discounting curves.
pub fn EurLiborSwapIsdaFixB::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  discounting? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  {
    base: new_eurliborswap(
      "EurLiborSwapIsdaFixB", tenor, forwarding, discounting,
    ),
  }
}

///|
pub fn EurLiborSwapIsdaFixB::underlying_vanilla_swap(
  self : Self,
  fixing : @time.Date,
) -> @coupons_swaps.VanillaSwap raise {
  self.base.underlying_vanilla_swap(fixing)
}

///|
pub fn EurLiborSwapIsdaFixB::clone_with_curves(
  self : Self,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  discounting : @observe.Handle[&@yield.YieldTermStructure],
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_curves(forwarding, discounting)
}

///|
pub fn EurLiborSwapIsdaFixB::clone_with_tenor(
  self : Self,
  tenor : @time.Period,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_tenor(tenor)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixB with fn fixedLegTenor(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegTenor(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixB with fn fixedLegConvention(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegConvention(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixB with fn exogenousDiscount(
  self,
) {
  @coupons_swaps.SwapIndex::exogenousDiscount(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixB with fn discountingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::discountingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixB with fn forwardingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::forwardingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixB with fn iborIndex(
  self,
) {
  @coupons_swaps.SwapIndex::iborIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixB with fn overnightIndex(
  self,
) {
  @coupons_swaps.SwapIndex::overnightIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixB with fn underlyingSwap(
  self,
  fixing,
) {
  @coupons_swaps.SwapIndex::underlyingSwap(self.base, fixing)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIsdaFixB with fn clone(
  self,
  forwarding,
) {
  @coupons_swaps.SwapIndex::clone(self.base, forwarding)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIsdaFixB with fn publish_self(
  self,
) {
  @coupons_swaps.publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIsdaFixB with fn base(self) {
  @indexes.InterestRateIndex::base(self.base)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIsdaFixB with fn maturity_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::maturity_date(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIsdaFixB with fn forecast_fixing(
  self,
  date,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIsdaFixB with fn value_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::value_date(self.base, date)
}

///|
pub impl @observe.Observable for EurLiborSwapIsdaFixB with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @curvebase.Index for EurLiborSwapIsdaFixB with fn name(self) {
  @curvebase.Index::name(self.base)
}

///|
pub impl @curvebase.Index for EurLiborSwapIsdaFixB with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.base)
}

///|
pub impl @curvebase.Index for EurLiborSwapIsdaFixB with fn is_valid_fixing_date(
  self,
  date,
) {
  @curvebase.Index::is_valid_fixing_date(self.base, date)
}

///|
pub impl @curvebase.Index for EurLiborSwapIsdaFixB with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) {
  @curvebase.Index::fixing(self.base, date, forecast_todays_fixing~)
}

///|
/// IFR Markets EUR LIBOR swap-rate index.
pub struct EurLiborSwapIfrFix {
  priv base : @coupons_swaps.SwapIndexBase
}

///|
/// Constructs this swap index with forwarding and optional discounting curves.
pub fn EurLiborSwapIfrFix::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  discounting? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  {
    base: new_eurliborswap("EurLiborSwapIfrFix", tenor, forwarding, discounting),
  }
}

///|
pub fn EurLiborSwapIfrFix::underlying_vanilla_swap(
  self : Self,
  fixing : @time.Date,
) -> @coupons_swaps.VanillaSwap raise {
  self.base.underlying_vanilla_swap(fixing)
}

///|
pub fn EurLiborSwapIfrFix::clone_with_curves(
  self : Self,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  discounting : @observe.Handle[&@yield.YieldTermStructure],
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_curves(forwarding, discounting)
}

///|
pub fn EurLiborSwapIfrFix::clone_with_tenor(
  self : Self,
  tenor : @time.Period,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_tenor(tenor)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIfrFix with fn fixedLegTenor(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegTenor(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIfrFix with fn fixedLegConvention(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegConvention(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIfrFix with fn exogenousDiscount(
  self,
) {
  @coupons_swaps.SwapIndex::exogenousDiscount(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIfrFix with fn discountingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::discountingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIfrFix with fn forwardingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::forwardingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIfrFix with fn iborIndex(self) {
  @coupons_swaps.SwapIndex::iborIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIfrFix with fn overnightIndex(
  self,
) {
  @coupons_swaps.SwapIndex::overnightIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIfrFix with fn underlyingSwap(
  self,
  fixing,
) {
  @coupons_swaps.SwapIndex::underlyingSwap(self.base, fixing)
}

///|
pub impl @coupons_swaps.SwapIndex for EurLiborSwapIfrFix with fn clone(
  self,
  forwarding,
) {
  @coupons_swaps.SwapIndex::clone(self.base, forwarding)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIfrFix with fn publish_self(
  self,
) {
  @coupons_swaps.publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIfrFix with fn base(self) {
  @indexes.InterestRateIndex::base(self.base)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIfrFix with fn maturity_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::maturity_date(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIfrFix with fn forecast_fixing(
  self,
  date,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for EurLiborSwapIfrFix with fn value_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::value_date(self.base, date)
}

///|
pub impl @observe.Observable for EurLiborSwapIfrFix with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @curvebase.Index for EurLiborSwapIfrFix with fn name(self) {
  @curvebase.Index::name(self.base)
}

///|
pub impl @curvebase.Index for EurLiborSwapIfrFix with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.base)
}

///|
pub impl @curvebase.Index for EurLiborSwapIfrFix with fn is_valid_fixing_date(
  self,
  date,
) {
  @curvebase.Index::is_valid_fixing_date(self.base, date)
}

///|
pub impl @curvebase.Index for EurLiborSwapIfrFix with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) {
  @curvebase.Index::fixing(self.base, date, forecast_todays_fixing~)
}
