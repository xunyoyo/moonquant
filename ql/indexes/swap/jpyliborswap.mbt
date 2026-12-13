// Ported from QuantLib v1.44 ql/indexes/swap/jpyliborswap.hpp.
// Ported from QuantLib v1.44 ql/indexes/swap/jpyliborswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2011 Ferdinando Ametrano

///|
fn new_jpyliborswap(
  family_name : String,
  tenor : @time.Period,
  forwarding : @observe.Handle[&@yield.YieldTermStructure]?,
  discounting : @observe.Handle[&@yield.YieldTermStructure]?,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  let six_months = @time.Period::new(6, @time.Months)
  @coupons_swaps.SwapIndexBase::new(
    family_name,
    tenor,
    2,
    @currencies.jpy_currency(),
    @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
    six_months,
    @time.ModifiedFollowing,
    @daycounters.ActualActual::new(ISDA).to_day_counter(),
    @ibor.JPYLibor::new(six_months, forwarding?).as_ibor_index(),
    discounting?,
  )
}

///|
/// Morning JPY LIBOR ISDAFIX swap-rate index.
pub struct JpyLiborSwapIsdaFixAm {
  priv base : @coupons_swaps.SwapIndexBase
}

///|
/// Constructs this swap index with forwarding and optional discounting curves.
pub fn JpyLiborSwapIsdaFixAm::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  discounting? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  {
    base: new_jpyliborswap(
      "JpyLiborSwapIsdaFixAm", tenor, forwarding, discounting,
    ),
  }
}

///|
pub fn JpyLiborSwapIsdaFixAm::underlying_vanilla_swap(
  self : Self,
  fixing : @time.Date,
) -> @coupons_swaps.VanillaSwap raise {
  self.base.underlying_vanilla_swap(fixing)
}

///|
pub fn JpyLiborSwapIsdaFixAm::clone_with_curves(
  self : Self,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  discounting : @observe.Handle[&@yield.YieldTermStructure],
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_curves(forwarding, discounting)
}

///|
pub fn JpyLiborSwapIsdaFixAm::clone_with_tenor(
  self : Self,
  tenor : @time.Period,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_tenor(tenor)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixAm with fn fixedLegTenor(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegTenor(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixAm with fn fixedLegConvention(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegConvention(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixAm with fn exogenousDiscount(
  self,
) {
  @coupons_swaps.SwapIndex::exogenousDiscount(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixAm with fn discountingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::discountingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixAm with fn forwardingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::forwardingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixAm with fn iborIndex(
  self,
) {
  @coupons_swaps.SwapIndex::iborIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixAm with fn overnightIndex(
  self,
) {
  @coupons_swaps.SwapIndex::overnightIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixAm with fn underlyingSwap(
  self,
  fixing,
) {
  @coupons_swaps.SwapIndex::underlyingSwap(self.base, fixing)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixAm with fn clone(
  self,
  forwarding,
) {
  @coupons_swaps.SwapIndex::clone(self.base, forwarding)
}

///|
pub impl @indexes.InterestRateIndex for JpyLiborSwapIsdaFixAm with fn publish_self(
  self,
) {
  @coupons_swaps.publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for JpyLiborSwapIsdaFixAm with fn base(self) {
  @indexes.InterestRateIndex::base(self.base)
}

///|
pub impl @indexes.InterestRateIndex for JpyLiborSwapIsdaFixAm with fn maturity_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::maturity_date(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for JpyLiborSwapIsdaFixAm with fn forecast_fixing(
  self,
  date,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for JpyLiborSwapIsdaFixAm with fn value_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::value_date(self.base, date)
}

///|
pub impl @observe.Observable for JpyLiborSwapIsdaFixAm with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @curvebase.Index for JpyLiborSwapIsdaFixAm with fn name(self) {
  @curvebase.Index::name(self.base)
}

///|
pub impl @curvebase.Index for JpyLiborSwapIsdaFixAm with fn fixing_calendar(
  self,
) {
  @curvebase.Index::fixing_calendar(self.base)
}

///|
pub impl @curvebase.Index for JpyLiborSwapIsdaFixAm with fn is_valid_fixing_date(
  self,
  date,
) {
  @curvebase.Index::is_valid_fixing_date(self.base, date)
}

///|
pub impl @curvebase.Index for JpyLiborSwapIsdaFixAm with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) {
  @curvebase.Index::fixing(self.base, date, forecast_todays_fixing~)
}

///|
/// Afternoon JPY LIBOR ISDAFIX swap-rate index.
pub struct JpyLiborSwapIsdaFixPm {
  priv base : @coupons_swaps.SwapIndexBase
}

///|
/// Constructs this swap index with forwarding and optional discounting curves.
pub fn JpyLiborSwapIsdaFixPm::new(
  tenor : @time.Period,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  discounting? : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  {
    base: new_jpyliborswap(
      "JpyLiborSwapIsdaFixPm", tenor, forwarding, discounting,
    ),
  }
}

///|
pub fn JpyLiborSwapIsdaFixPm::underlying_vanilla_swap(
  self : Self,
  fixing : @time.Date,
) -> @coupons_swaps.VanillaSwap raise {
  self.base.underlying_vanilla_swap(fixing)
}

///|
pub fn JpyLiborSwapIsdaFixPm::clone_with_curves(
  self : Self,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  discounting : @observe.Handle[&@yield.YieldTermStructure],
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_curves(forwarding, discounting)
}

///|
pub fn JpyLiborSwapIsdaFixPm::clone_with_tenor(
  self : Self,
  tenor : @time.Period,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  self.base.clone_with_tenor(tenor)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixPm with fn fixedLegTenor(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegTenor(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixPm with fn fixedLegConvention(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegConvention(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixPm with fn exogenousDiscount(
  self,
) {
  @coupons_swaps.SwapIndex::exogenousDiscount(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixPm with fn discountingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::discountingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixPm with fn forwardingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::forwardingTermStructure(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixPm with fn iborIndex(
  self,
) {
  @coupons_swaps.SwapIndex::iborIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixPm with fn overnightIndex(
  self,
) {
  @coupons_swaps.SwapIndex::overnightIndex(self.base)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixPm with fn underlyingSwap(
  self,
  fixing,
) {
  @coupons_swaps.SwapIndex::underlyingSwap(self.base, fixing)
}

///|
pub impl @coupons_swaps.SwapIndex for JpyLiborSwapIsdaFixPm with fn clone(
  self,
  forwarding,
) {
  @coupons_swaps.SwapIndex::clone(self.base, forwarding)
}

///|
pub impl @indexes.InterestRateIndex for JpyLiborSwapIsdaFixPm with fn publish_self(
  self,
) {
  @coupons_swaps.publish_swap_index(self)
}

///|
pub impl @indexes.InterestRateIndex for JpyLiborSwapIsdaFixPm with fn base(self) {
  @indexes.InterestRateIndex::base(self.base)
}

///|
pub impl @indexes.InterestRateIndex for JpyLiborSwapIsdaFixPm with fn maturity_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::maturity_date(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for JpyLiborSwapIsdaFixPm with fn forecast_fixing(
  self,
  date,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.base, date)
}

///|
pub impl @indexes.InterestRateIndex for JpyLiborSwapIsdaFixPm with fn value_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::value_date(self.base, date)
}

///|
pub impl @observe.Observable for JpyLiborSwapIsdaFixPm with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @curvebase.Index for JpyLiborSwapIsdaFixPm with fn name(self) {
  @curvebase.Index::name(self.base)
}

///|
pub impl @curvebase.Index for JpyLiborSwapIsdaFixPm with fn fixing_calendar(
  self,
) {
  @curvebase.Index::fixing_calendar(self.base)
}

///|
pub impl @curvebase.Index for JpyLiborSwapIsdaFixPm with fn is_valid_fixing_date(
  self,
  date,
) {
  @curvebase.Index::is_valid_fixing_date(self.base, date)
}

///|
pub impl @curvebase.Index for JpyLiborSwapIsdaFixPm with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) {
  @curvebase.Index::fixing(self.base, date, forecast_todays_fixing~)
}
