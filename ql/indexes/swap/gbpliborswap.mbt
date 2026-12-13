// Ported from QuantLib v1.44 ql/indexes/swap/gbpliborswap.hpp.
// Ported from QuantLib v1.44 ql/indexes/swap/gbpliborswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2011 Ferdinando Ametrano
// Copyright (C) 2006, 2007, 2008, 2011 Ferdinando Ametrano
// Copyright (C) 2006 Chiara Fornarola

///|
/// GBP LIBOR ISDAFIX swap-rate index.
pub struct GbpLiborSwapIsdaFix {
  priv base : @coupons_swaps.SwapIndexBase
}

///|
/// Constructs the index with a forwarding curve and optional separate discounting.
pub fn GbpLiborSwapIsdaFix::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  discounting? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let one_year = @time.Period::new(1, @time.Years)
  let six_months = @time.Period::new(6, @time.Months)
  let (fixed_tenor, floating_tenor) = if tenor.greater_than(one_year) {
    (six_months, six_months)
  } else {
    (one_year, @time.Period::new(3, @time.Months))
  }
  let base = @coupons_swaps.SwapIndexBase::new(
    "GbpLiborSwapIsdaFix",
    tenor,
    0,
    @currencies.gbp_currency(),
    @time.Calendar::new(
      implementation=Some(@calendars.UnitedKingdom::new(market=Exchange)),
    ),
    fixed_tenor,
    @time.ModifiedFollowing,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    @ibor.GBPLibor::new(floating_tenor, forwarding?).as_ibor_index(),
    discounting?,
  )
  { base, }
}

///|
pub fn GbpLiborSwapIsdaFix::underlying_vanilla_swap(
  self : Self,
  fixing : @time.Date,
) -> @coupons_swaps.VanillaSwap raise {
  self.base.underlying_vanilla_swap(fixing)
}

///|
pub fn GbpLiborSwapIsdaFix::clone_with_curves(
  self : Self,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  discounting : @observe.Handle[&@yield.YieldTermStructure],
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_curves(forwarding, discounting)
}

///|
pub fn GbpLiborSwapIsdaFix::clone_with_tenor(
  self : Self,
  tenor : @time.Period,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_tenor(tenor)
}

///|
pub impl @coupons_swaps.SwapIndex for GbpLiborSwapIsdaFix with fn fixedLegTenor(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegTenor(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for GbpLiborSwapIsdaFix with fn fixedLegConvention(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegConvention(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for GbpLiborSwapIsdaFix with fn exogenousDiscount(
  self,
) {
  @coupons_swaps.SwapIndex::exogenousDiscount(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for GbpLiborSwapIsdaFix with fn discountingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::discountingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for GbpLiborSwapIsdaFix with fn forwardingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::forwardingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for GbpLiborSwapIsdaFix with fn iborIndex(
  self,
) {
  @coupons_swaps.SwapIndex::iborIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for GbpLiborSwapIsdaFix with fn overnightIndex(
  self,
) {
  @coupons_swaps.SwapIndex::overnightIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for GbpLiborSwapIsdaFix with fn underlyingSwap(
  self,
  fixing,
) {
  @coupons_swaps.SwapIndex::underlyingSwap(self.base, fixing)
}

///|
pub impl @coupons_swaps.SwapIndex for GbpLiborSwapIsdaFix with fn clone(
  self,
  forwarding,
) {
  @coupons_swaps.SwapIndex::clone(self.base, forwarding)
}

///|
pub impl @indexes.InterestRateIndex for GbpLiborSwapIsdaFix with fn publish_self(
  self,
) {
  @coupons_swaps.publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for GbpLiborSwapIsdaFix with fn base(self) {
  @indexes.InterestRateIndex::base(self.base)
}

///|
pub impl @indexes.InterestRateIndex for GbpLiborSwapIsdaFix with fn maturity_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::maturity_date(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for GbpLiborSwapIsdaFix with fn forecast_fixing(
  self,
  date,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.base, date)
}

///|
pub impl @observe.Observable for GbpLiborSwapIsdaFix with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @curvebase.Index for GbpLiborSwapIsdaFix with fn name(self) {
  @curvebase.Index::name(self.base)
}

///|
pub impl @curvebase.Index for GbpLiborSwapIsdaFix with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.base)
}

///|
pub impl @curvebase.Index for GbpLiborSwapIsdaFix with fn is_valid_fixing_date(
  self,
  date,
) {
  @curvebase.Index::is_valid_fixing_date(self.base, date)
}

///|
pub impl @curvebase.Index for GbpLiborSwapIsdaFix with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) {
  @curvebase.Index::fixing(self.base, date, forecast_todays_fixing~)
}
