// Ported from QuantLib v1.44 ql/indexes/swap/euriborswap.hpp.
// Ported from QuantLib v1.44 ql/indexes/swap/euriborswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2009 Ferdinando Ametrano
// Copyright (C) 2006, 2007, 2008, 2009 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni

///|
fn new_euribor_swap(
  family_name : String,
  tenor : @time.Period,
  forwarding : @observe.Handle[&@yield.YieldTermStructure]?,
  discounting : @observe.Handle[&@yield.YieldTermStructure]?,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  let fixed_tenor = @time.Period::new(1, @time.Years)
  let floating_tenor = if tenor.greater_than(fixed_tenor) {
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
    fixed_tenor,
    @time.ModifiedFollowing,
    @daycounters.Thirty360::new(BondBasis).to_day_counter(),
    @ibor.Euribor::new(floating_tenor, forwarding?).as_ibor_index(),
    discounting?,
  )
}

///|
/// Euribor ISDAFIX A swap-rate index.
pub struct EuriborSwapIsdaFixA {
  priv base : @coupons_swaps.SwapIndexBase
}

///|
/// Constructs the index with a forwarding curve and optional separate discounting.
pub fn EuriborSwapIsdaFixA::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  discounting? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  {
    base: new_euribor_swap(
      "EuriborSwapIsdaFixA", tenor, forwarding, discounting,
    ),
  }
}

///|
pub fn EuriborSwapIsdaFixA::underlying_vanilla_swap(
  self : Self,
  fixing : @time.Date,
) -> @coupons_swaps.VanillaSwap raise {
  self.base.underlying_vanilla_swap(fixing)
}

///|
pub fn EuriborSwapIsdaFixA::clone_with_curves(
  self : Self,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  discounting : @observe.Handle[&@yield.YieldTermStructure],
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_curves(forwarding, discounting)
}

///|
pub fn EuriborSwapIsdaFixA::clone_with_tenor(
  self : Self,
  tenor : @time.Period,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_tenor(tenor)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixA with fn fixedLegTenor(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegTenor(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixA with fn fixedLegConvention(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegConvention(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixA with fn exogenousDiscount(
  self,
) {
  @coupons_swaps.SwapIndex::exogenousDiscount(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixA with fn discountingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::discountingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixA with fn forwardingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::forwardingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixA with fn iborIndex(
  self,
) {
  @coupons_swaps.SwapIndex::iborIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixA with fn overnightIndex(
  self,
) {
  @coupons_swaps.SwapIndex::overnightIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixA with fn underlyingSwap(
  self,
  fixing,
) {
  @coupons_swaps.SwapIndex::underlyingSwap(self.base, fixing)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixA with fn clone(
  self,
  forwarding,
) {
  @coupons_swaps.SwapIndex::clone(self.base, forwarding)
}

///|
pub impl @indexes.InterestRateIndex for EuriborSwapIsdaFixA with fn publish_self(
  self,
) {
  @coupons_swaps.publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for EuriborSwapIsdaFixA with fn base(self) {
  @indexes.InterestRateIndex::base(self.base)
}

///|
pub impl @indexes.InterestRateIndex for EuriborSwapIsdaFixA with fn maturity_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::maturity_date(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for EuriborSwapIsdaFixA with fn forecast_fixing(
  self,
  date,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.base, date)
}

///|
pub impl @observe.Observable for EuriborSwapIsdaFixA with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @curvebase.Index for EuriborSwapIsdaFixA with fn name(self) {
  @curvebase.Index::name(self.base)
}

///|
pub impl @curvebase.Index for EuriborSwapIsdaFixA with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.base)
}

///|
pub impl @curvebase.Index for EuriborSwapIsdaFixA with fn is_valid_fixing_date(
  self,
  date,
) {
  @curvebase.Index::is_valid_fixing_date(self.base, date)
}

///|
pub impl @curvebase.Index for EuriborSwapIsdaFixA with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) {
  @curvebase.Index::fixing(self.base, date, forecast_todays_fixing~)
}

///|
/// Euribor ISDAFIX B swap-rate index.
pub struct EuriborSwapIsdaFixB {
  priv base : @coupons_swaps.SwapIndexBase
}

///|
/// Constructs the index with a forwarding curve and optional separate discounting.
pub fn EuriborSwapIsdaFixB::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  discounting? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  {
    base: new_euribor_swap(
      "EuriborSwapIsdaFixB", tenor, forwarding, discounting,
    ),
  }
}

///|
pub fn EuriborSwapIsdaFixB::underlying_vanilla_swap(
  self : Self,
  fixing : @time.Date,
) -> @coupons_swaps.VanillaSwap raise {
  self.base.underlying_vanilla_swap(fixing)
}

///|
pub fn EuriborSwapIsdaFixB::clone_with_curves(
  self : Self,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  discounting : @observe.Handle[&@yield.YieldTermStructure],
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_curves(forwarding, discounting)
}

///|
pub fn EuriborSwapIsdaFixB::clone_with_tenor(
  self : Self,
  tenor : @time.Period,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_tenor(tenor)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixB with fn fixedLegTenor(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegTenor(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixB with fn fixedLegConvention(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegConvention(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixB with fn exogenousDiscount(
  self,
) {
  @coupons_swaps.SwapIndex::exogenousDiscount(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixB with fn discountingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::discountingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixB with fn forwardingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::forwardingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixB with fn iborIndex(
  self,
) {
  @coupons_swaps.SwapIndex::iborIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixB with fn overnightIndex(
  self,
) {
  @coupons_swaps.SwapIndex::overnightIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixB with fn underlyingSwap(
  self,
  fixing,
) {
  @coupons_swaps.SwapIndex::underlyingSwap(self.base, fixing)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIsdaFixB with fn clone(
  self,
  forwarding,
) {
  @coupons_swaps.SwapIndex::clone(self.base, forwarding)
}

///|
pub impl @indexes.InterestRateIndex for EuriborSwapIsdaFixB with fn publish_self(
  self,
) {
  @coupons_swaps.publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for EuriborSwapIsdaFixB with fn base(self) {
  @indexes.InterestRateIndex::base(self.base)
}

///|
pub impl @indexes.InterestRateIndex for EuriborSwapIsdaFixB with fn maturity_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::maturity_date(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for EuriborSwapIsdaFixB with fn forecast_fixing(
  self,
  date,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.base, date)
}

///|
pub impl @observe.Observable for EuriborSwapIsdaFixB with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @curvebase.Index for EuriborSwapIsdaFixB with fn name(self) {
  @curvebase.Index::name(self.base)
}

///|
pub impl @curvebase.Index for EuriborSwapIsdaFixB with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.base)
}

///|
pub impl @curvebase.Index for EuriborSwapIsdaFixB with fn is_valid_fixing_date(
  self,
  date,
) {
  @curvebase.Index::is_valid_fixing_date(self.base, date)
}

///|
pub impl @curvebase.Index for EuriborSwapIsdaFixB with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) {
  @curvebase.Index::fixing(self.base, date, forecast_todays_fixing~)
}

///|
/// IFR Markets Euribor swap-rate index.
pub struct EuriborSwapIfrFix {
  priv base : @coupons_swaps.SwapIndexBase
}

///|
/// Constructs the index with a forwarding curve and optional separate discounting.
pub fn EuriborSwapIfrFix::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  discounting? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  {
    base: new_euribor_swap("EuriborSwapIfrFix", tenor, forwarding, discounting),
  }
}

///|
pub fn EuriborSwapIfrFix::underlying_vanilla_swap(
  self : Self,
  fixing : @time.Date,
) -> @coupons_swaps.VanillaSwap raise {
  self.base.underlying_vanilla_swap(fixing)
}

///|
pub fn EuriborSwapIfrFix::clone_with_curves(
  self : Self,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  discounting : @observe.Handle[&@yield.YieldTermStructure],
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_curves(forwarding, discounting)
}

///|
pub fn EuriborSwapIfrFix::clone_with_tenor(
  self : Self,
  tenor : @time.Period,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_tenor(tenor)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIfrFix with fn fixedLegTenor(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegTenor(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIfrFix with fn fixedLegConvention(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegConvention(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIfrFix with fn exogenousDiscount(
  self,
) {
  @coupons_swaps.SwapIndex::exogenousDiscount(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIfrFix with fn discountingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::discountingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIfrFix with fn forwardingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::forwardingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIfrFix with fn iborIndex(self) {
  @coupons_swaps.SwapIndex::iborIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIfrFix with fn overnightIndex(
  self,
) {
  @coupons_swaps.SwapIndex::overnightIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIfrFix with fn underlyingSwap(
  self,
  fixing,
) {
  @coupons_swaps.SwapIndex::underlyingSwap(self.base, fixing)
}

///|
pub impl @coupons_swaps.SwapIndex for EuriborSwapIfrFix with fn clone(
  self,
  forwarding,
) {
  @coupons_swaps.SwapIndex::clone(self.base, forwarding)
}

///|
pub impl @indexes.InterestRateIndex for EuriborSwapIfrFix with fn publish_self(
  self,
) {
  @coupons_swaps.publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for EuriborSwapIfrFix with fn base(self) {
  @indexes.InterestRateIndex::base(self.base)
}

///|
pub impl @indexes.InterestRateIndex for EuriborSwapIfrFix with fn maturity_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::maturity_date(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for EuriborSwapIfrFix with fn forecast_fixing(
  self,
  date,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.base, date)
}

///|
pub impl @observe.Observable for EuriborSwapIfrFix with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @curvebase.Index for EuriborSwapIfrFix with fn name(self) {
  @curvebase.Index::name(self.base)
}

///|
pub impl @curvebase.Index for EuriborSwapIfrFix with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.base)
}

///|
pub impl @curvebase.Index for EuriborSwapIfrFix with fn is_valid_fixing_date(
  self,
  date,
) {
  @curvebase.Index::is_valid_fixing_date(self.base, date)
}

///|
pub impl @curvebase.Index for EuriborSwapIfrFix with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) {
  @curvebase.Index::fixing(self.base, date, forecast_todays_fixing~)
}
