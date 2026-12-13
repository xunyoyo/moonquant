// Ported from QuantLib v1.44 ql/indexes/swap/chfliborswap.hpp.
// Ported from QuantLib v1.44 ql/indexes/swap/chfliborswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2011 Ferdinando Ametrano
// Copyright (C) 2006, 2007, 2008, 2011 Ferdinando Ametrano
// Copyright (C) 2006 Chiara Fornarola

///|
/// CHF LIBOR ISDAFIX swap-rate index.
pub struct ChfLiborSwapIsdaFix {
  priv base : @coupons_swaps.SwapIndexBase
}

///|
/// Constructs this swap index with forwarding and optional discounting curves.
pub fn ChfLiborSwapIsdaFix::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  discounting? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let one_year = @time.Period::new(1, @time.Years)
  let floating_tenor = if tenor.greater_than(one_year) {
    @time.Period::new(6, @time.Months)
  } else {
    @time.Period::new(3, @time.Months)
  }
  let base = @coupons_swaps.SwapIndexBase::new(
    "ChfLiborSwapIsdaFix",
    tenor,
    2,
    @currencies.chf_currency(),
    @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
    one_year,
    @time.ModifiedFollowing,
    @daycounters.Thirty360::new(BondBasis).to_day_counter(),
    @ibor.CHFLibor::new(floating_tenor, forwarding?).as_ibor_index(),
    discounting?,
  )
  { base, }
}

///|
pub fn ChfLiborSwapIsdaFix::underlying_vanilla_swap(
  self : Self,
  fixing : @time.Date,
) -> @coupons_swaps.VanillaSwap raise {
  self.base.underlying_vanilla_swap(fixing)
}

///|
pub fn ChfLiborSwapIsdaFix::clone_with_curves(
  self : Self,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  discounting : @observe.Handle[&@yield.YieldTermStructure],
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_curves(forwarding, discounting)
}

///|
pub fn ChfLiborSwapIsdaFix::clone_with_tenor(
  self : Self,
  tenor : @time.Period,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_tenor(tenor)
}

///|
pub impl @coupons_swaps.SwapIndex for ChfLiborSwapIsdaFix with fn fixedLegTenor(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegTenor(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for ChfLiborSwapIsdaFix with fn fixedLegConvention(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegConvention(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for ChfLiborSwapIsdaFix with fn exogenousDiscount(
  self,
) {
  @coupons_swaps.SwapIndex::exogenousDiscount(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for ChfLiborSwapIsdaFix with fn discountingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::discountingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for ChfLiborSwapIsdaFix with fn forwardingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::forwardingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for ChfLiborSwapIsdaFix with fn iborIndex(
  self,
) {
  @coupons_swaps.SwapIndex::iborIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for ChfLiborSwapIsdaFix with fn overnightIndex(
  self,
) {
  @coupons_swaps.SwapIndex::overnightIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for ChfLiborSwapIsdaFix with fn underlyingSwap(
  self,
  fixing,
) {
  @coupons_swaps.SwapIndex::underlyingSwap(self.base, fixing)
}

///|
pub impl @coupons_swaps.SwapIndex for ChfLiborSwapIsdaFix with fn clone(
  self,
  forwarding,
) {
  @coupons_swaps.SwapIndex::clone(self.base, forwarding)
}

///|
pub impl @indexes.InterestRateIndex for ChfLiborSwapIsdaFix with fn publish_self(
  self,
) {
  @coupons_swaps.publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for ChfLiborSwapIsdaFix with fn base(self) {
  @indexes.InterestRateIndex::base(self.base)
}

///|
pub impl @indexes.InterestRateIndex for ChfLiborSwapIsdaFix with fn maturity_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::maturity_date(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for ChfLiborSwapIsdaFix with fn forecast_fixing(
  self,
  date,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for ChfLiborSwapIsdaFix with fn value_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::value_date(self.base, date)
}

///|
pub impl @observe.Observable for ChfLiborSwapIsdaFix with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @curvebase.Index for ChfLiborSwapIsdaFix with fn name(self) {
  @curvebase.Index::name(self.base)
}

///|
pub impl @curvebase.Index for ChfLiborSwapIsdaFix with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.base)
}

///|
pub impl @curvebase.Index for ChfLiborSwapIsdaFix with fn is_valid_fixing_date(
  self,
  date,
) {
  @curvebase.Index::is_valid_fixing_date(self.base, date)
}

///|
pub impl @curvebase.Index for ChfLiborSwapIsdaFix with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) {
  @curvebase.Index::fixing(self.base, date, forecast_todays_fixing~)
}
