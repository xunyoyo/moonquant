// Ported from QuantLib v1.44 ql/indexes/swap/usdliborswap.hpp.
// Ported from QuantLib v1.44 ql/indexes/swap/usdliborswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2011 Ferdinando Ametrano

///|
fn new_usdliborswap(
  family_name : String,
  tenor : @time.Period,
  forwarding : @observe.Handle[&@yield.YieldTermStructure]?,
  discounting : @observe.Handle[&@yield.YieldTermStructure]?,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  let six_months = @time.Period::new(6, @time.Months)
  let three_months = @time.Period::new(3, @time.Months)
  @coupons_swaps.SwapIndexBase::new(
    family_name,
    tenor,
    2,
    @currencies.usd_currency(),
    @time.Calendar::new(
      implementation=Some(@calendars.UnitedStates::new(market=GovernmentBond)),
    ),
    six_months,
    @time.ModifiedFollowing,
    @daycounters.Thirty360::new(BondBasis).to_day_counter(),
    @ibor.USDLibor::new(three_months, forwarding?).as_ibor_index(),
    discounting?,
  )
}

///|
/// Morning USD LIBOR ISDAFIX swap-rate index.
pub struct UsdLiborSwapIsdaFixAm {
  priv base : @coupons_swaps.SwapIndexBase
}

///|
/// Constructs this swap index with forwarding and optional discounting curves.
pub fn UsdLiborSwapIsdaFixAm::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  discounting? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  {
    base: new_usdliborswap(
      "UsdLiborSwapIsdaFixAm", tenor, forwarding, discounting,
    ),
  }
}

///|
pub fn UsdLiborSwapIsdaFixAm::underlying_vanilla_swap(
  self : Self,
  fixing : @time.Date,
) -> @coupons_swaps.VanillaSwap raise {
  self.base.underlying_vanilla_swap(fixing)
}

///|
pub fn UsdLiborSwapIsdaFixAm::clone_with_curves(
  self : Self,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  discounting : @observe.Handle[&@yield.YieldTermStructure],
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_curves(forwarding, discounting)
}

///|
pub fn UsdLiborSwapIsdaFixAm::clone_with_tenor(
  self : Self,
  tenor : @time.Period,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_tenor(tenor)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixAm with fn fixedLegTenor(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegTenor(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixAm with fn fixedLegConvention(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegConvention(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixAm with fn exogenousDiscount(
  self,
) {
  @coupons_swaps.SwapIndex::exogenousDiscount(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixAm with fn discountingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::discountingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixAm with fn forwardingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::forwardingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixAm with fn iborIndex(
  self,
) {
  @coupons_swaps.SwapIndex::iborIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixAm with fn overnightIndex(
  self,
) {
  @coupons_swaps.SwapIndex::overnightIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixAm with fn underlyingSwap(
  self,
  fixing,
) {
  @coupons_swaps.SwapIndex::underlyingSwap(self.base, fixing)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixAm with fn clone(
  self,
  forwarding,
) {
  @coupons_swaps.SwapIndex::clone(self.base, forwarding)
}

///|
pub impl @indexes.InterestRateIndex for UsdLiborSwapIsdaFixAm with fn publish_self(
  self,
) {
  @coupons_swaps.publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for UsdLiborSwapIsdaFixAm with fn base(self) {
  @indexes.InterestRateIndex::base(self.base)
}

///|
pub impl @indexes.InterestRateIndex for UsdLiborSwapIsdaFixAm with fn maturity_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::maturity_date(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for UsdLiborSwapIsdaFixAm with fn forecast_fixing(
  self,
  date,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for UsdLiborSwapIsdaFixAm with fn value_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::value_date(self.base, date)
}

///|
pub impl @observe.Observable for UsdLiborSwapIsdaFixAm with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @curvebase.Index for UsdLiborSwapIsdaFixAm with fn name(self) {
  @curvebase.Index::name(self.base)
}

///|
pub impl @curvebase.Index for UsdLiborSwapIsdaFixAm with fn fixing_calendar(
  self,
) {
  @curvebase.Index::fixing_calendar(self.base)
}

///|
pub impl @curvebase.Index for UsdLiborSwapIsdaFixAm with fn is_valid_fixing_date(
  self,
  date,
) {
  @curvebase.Index::is_valid_fixing_date(self.base, date)
}

///|
pub impl @curvebase.Index for UsdLiborSwapIsdaFixAm with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) {
  @curvebase.Index::fixing(self.base, date, forecast_todays_fixing~)
}

///|
/// Afternoon USD LIBOR ISDAFIX swap-rate index.
pub struct UsdLiborSwapIsdaFixPm {
  priv base : @coupons_swaps.SwapIndexBase
}

///|
/// Constructs this swap index with forwarding and optional discounting curves.
pub fn UsdLiborSwapIsdaFixPm::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  discounting? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  {
    base: new_usdliborswap(
      "UsdLiborSwapIsdaFixPm", tenor, forwarding, discounting,
    ),
  }
}

///|
pub fn UsdLiborSwapIsdaFixPm::underlying_vanilla_swap(
  self : Self,
  fixing : @time.Date,
) -> @coupons_swaps.VanillaSwap raise {
  self.base.underlying_vanilla_swap(fixing)
}

///|
pub fn UsdLiborSwapIsdaFixPm::clone_with_curves(
  self : Self,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  discounting : @observe.Handle[&@yield.YieldTermStructure],
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_curves(forwarding, discounting)
}

///|
pub fn UsdLiborSwapIsdaFixPm::clone_with_tenor(
  self : Self,
  tenor : @time.Period,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_tenor(tenor)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixPm with fn fixedLegTenor(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegTenor(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixPm with fn fixedLegConvention(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegConvention(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixPm with fn exogenousDiscount(
  self,
) {
  @coupons_swaps.SwapIndex::exogenousDiscount(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixPm with fn discountingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::discountingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixPm with fn forwardingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::forwardingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixPm with fn iborIndex(
  self,
) {
  @coupons_swaps.SwapIndex::iborIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixPm with fn overnightIndex(
  self,
) {
  @coupons_swaps.SwapIndex::overnightIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixPm with fn underlyingSwap(
  self,
  fixing,
) {
  @coupons_swaps.SwapIndex::underlyingSwap(self.base, fixing)
}

///|
pub impl @coupons_swaps.SwapIndex for UsdLiborSwapIsdaFixPm with fn clone(
  self,
  forwarding,
) {
  @coupons_swaps.SwapIndex::clone(self.base, forwarding)
}

///|
pub impl @indexes.InterestRateIndex for UsdLiborSwapIsdaFixPm with fn publish_self(
  self,
) {
  @coupons_swaps.publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for UsdLiborSwapIsdaFixPm with fn base(self) {
  @indexes.InterestRateIndex::base(self.base)
}

///|
pub impl @indexes.InterestRateIndex for UsdLiborSwapIsdaFixPm with fn maturity_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::maturity_date(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for UsdLiborSwapIsdaFixPm with fn forecast_fixing(
  self,
  date,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for UsdLiborSwapIsdaFixPm with fn value_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::value_date(self.base, date)
}

///|
pub impl @observe.Observable for UsdLiborSwapIsdaFixPm with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @curvebase.Index for UsdLiborSwapIsdaFixPm with fn name(self) {
  @curvebase.Index::name(self.base)
}

///|
pub impl @curvebase.Index for UsdLiborSwapIsdaFixPm with fn fixing_calendar(
  self,
) {
  @curvebase.Index::fixing_calendar(self.base)
}

///|
pub impl @curvebase.Index for UsdLiborSwapIsdaFixPm with fn is_valid_fixing_date(
  self,
  date,
) {
  @curvebase.Index::is_valid_fixing_date(self.base, date)
}

///|
pub impl @curvebase.Index for UsdLiborSwapIsdaFixPm with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) {
  @curvebase.Index::fixing(self.base, date, forecast_todays_fixing~)
}
