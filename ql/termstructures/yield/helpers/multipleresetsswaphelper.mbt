// Ported from QuantLib v1.44 ql/termstructures/yield/multipleresetsswaphelper.hpp.
// Ported from QuantLib v1.44 ql/termstructures/yield/multipleresetsswaphelper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Zain Mughal

///|
/// C++ protected state, exposed for derived helpers (K0016).
pub(all) struct MultipleResetsSwapRateHelperBase {
  helper_base : @termstructures.BootstrapHelperBase
  mut settlement_days : @base.Natural
  mut tenor : @time.Period
  mut ibor_index : @indexes.IborIndex
  mut resets_per_coupon : Int32
  mut averaging_method : @core.RateAveraging
  mut spread : Double
  mut fixed_frequency : @time.Frequency
  mut fixed_day_count : @time.DayCounter
  mut fixed_convention : @time.BusinessDayConvention
  mut discount_handle : @observe.Handle[&@yield.YieldTermStructure]
  term_structure_handle : @observe.Handle[&@yield.YieldTermStructure]
  discount_relinkable_handle : @observe.Handle[&@yield.YieldTermStructure]
  mut swap_ : @swaps.MultipleResetsSwap?
}

///|
/// Rate helper for bootstrapping from multiple-resets swap quotes.
pub struct MultipleResetsSwapRateHelper {
  priv state : MultipleResetsSwapRateHelperBase
  priv relative_base : @termstructures.RelativeDateBootstrapHelperBase
}

///|
pub fn MultipleResetsSwapRateHelper::new(
  settlement_days : @base.Natural,
  tenor : @time.Period,
  fixed_rate : @quotes.QuoteHandleInput,
  ibor_index : @indexes.IborIndex,
  resets_per_coupon : Int32,
  discounting_curve~ : @observe.Handle[&@yield.YieldTermStructure] = new_yield_term_structure_handle(),
  averaging_method~ : @core.RateAveraging = @core.Compound,
  spread~ : Double = 0.0,
  fixed_frequency~ : @time.Frequency = @time.NoFrequency,
  fixed_day_count~ : @time.DayCounter = @time.DayCounter::new(),
  fixed_convention~ : @time.BusinessDayConvention = @time.ModifiedFollowing,
) -> Self raise @base.QlError {
  let helper_base = @termstructures.BootstrapHelperBase::new(fixed_rate)
  let fixed_day_count = if fixed_day_count.empty() {
    @indexes.InterestRateIndex::day_counter(ibor_index)
  } else {
    fixed_day_count
  }
  let term_structure_handle = new_yield_term_structure_handle()
  let index = ibor_index.clone(term_structure_handle)
  let index_node = @observe.Observable::node(index)
  let _ = index_node.unregister_with(
    @observe.Observable::node(term_structure_handle),
  )
  helper_base.node.register_with(index_node)
  helper_base.node.register_with(@observe.Observable::node(discounting_curve))
  let state : MultipleResetsSwapRateHelperBase = {
    helper_base,
    settlement_days,
    tenor: tenor.copy(),
    ibor_index: index,
    resets_per_coupon,
    averaging_method,
    spread,
    fixed_frequency,
    fixed_day_count,
    fixed_convention,
    discount_handle: discounting_curve,
    term_structure_handle,
    discount_relinkable_handle: new_yield_term_structure_handle(),
    swap_: None,
  }
  let relative_base = @termstructures.RelativeDateBootstrapHelperBase::new(
    helper_base,
    () => state.initialize_dates(),
  )
  state.initialize_dates()
  { state, relative_base, }
}

///|
/// Rebuilds the swap and dates. This method is protected in C++.
pub fn MultipleResetsSwapRateHelperBase::initialize_dates(
  self : Self,
) -> Unit raise @base.QlError {
  let swap = @builders.MakeMultipleResetsSwap::new(
      self.tenor,
      self.ibor_index,
      self.resets_per_coupon,
    )
    .with_fixed_rate(0.0)
    .with_settlement_days(self.settlement_days)
    .with_fixed_leg_frequency(self.fixed_frequency)
    .with_fixed_leg_day_count(self.fixed_day_count)
    .with_fixed_leg_convention(self.fixed_convention)
    .with_floating_leg_spread(self.spread)
    .with_averaging_method(self.averaging_method)
    .with_discounting_term_structure(self.discount_relinkable_handle)
    .build()
  @swaps.simplifyNotificationGraphForSwap(swap, unregister_coupons=true)
  let earliest_date = @base.ql_wrap(() => @swapbase.Swap::start_date(swap))
  let maturity_date = @base.ql_wrap(() => @swapbase.Swap::maturity_date(swap))
  let fixed_leg = @swapbase.FixedVsFloatingSwap::fixed_leg(swap)
  let floating_leg = @swapbase.FixedVsFloatingSwap::floating_leg(swap)
  // Map an empty leg or reset schedule to QlError (D0317).
  guard fixed_leg is [.., last_fixed] && floating_leg is [.., last_floating] else {
    @base.ql_fail(
      "multiple-resets swap requires non-empty fixed and floating legs",
    )
  }
  guard @coupons_swaps.as_multiple_resets_coupon(last_floating)
    is Some(last_coupon) else {
    @base.ql_fail("multiple-resets coupon expected")
  }
  guard @coupons_swaps.MultipleResetsCoupon::fixingDates(last_coupon)
    is [.., last_fixing] else {
    @base.ql_fail("multiple-resets coupon requires a fixing date")
  }
  // The final index fixing can forecast past the swap's last payment.
  let last_value_date = @indexes.InterestRateIndex::value_date(
    self.ibor_index,
    last_fixing,
  )
  let last_fixing_end = @indexes.InterestRateIndex::maturity_date(
    self.ibor_index,
    last_value_date,
  )
  let fixed_payment = @observe.Event::date(last_fixed)
  let floating_payment = @observe.Event::date(last_floating)
  let last_payment = if fixed_payment > floating_payment {
    fixed_payment
  } else {
    floating_payment
  }
  let latest_date = if last_payment > last_fixing_end {
    last_payment
  } else {
    last_fixing_end
  }
  self.helper_base.set_earliest_date(earliest_date)
  self.helper_base.set_maturity_date(maturity_date)
  self.helper_base.set_latest_relevant_date(latest_date)
  self.helper_base.set_latest_date(latest_date)
  self.swap_ = Some(swap)
}

///|
pub fn MultipleResetsSwapRateHelper::swap(
  self : Self,
) -> @swaps.MultipleResetsSwap raise @base.QlError {
  let _ = @termstructures.BootstrapHelper::earliest_date(self)
  guard self.state.swap_ is Some(swap) else {
    @base.ql_fail("multiple-resets swap not initialized")
  }
  swap
}

///|
pub fn MultipleResetsSwapRateHelper::impliedQuote(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_require(
    self.state.helper_base.term_structure_ is Some(_),
    "term structure not set",
  )
  let swap = self.swap()
  @valuation.Instrument::deep_update(swap)
  @base.ql_wrap(() => @swapbase.FixedVsFloatingSwap::fair_rate(swap))
}

///|
pub fn MultipleResetsSwapRateHelper::setTermStructure(
  self : Self,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  guard term_structure is Some(curve) else {
    @base.ql_fail("null term structure given")
  }
  let state = self.state
  let discount = if state.discount_handle.empty() {
    curve
  } else {
    state.discount_handle.get()
  }
  state.term_structure_handle.link_to(Some(curve), register_as_observer=false)
  state.discount_relinkable_handle.link_to(
    Some(discount),
    register_as_observer=false,
  )
  @termstructures.BootstrapHelper::set_term_structure(
    BootstrapHelperState::{ state: state.helper_base, },
    Some(curve),
  )
}

///|
/// The typed visitor replaces the C++ acyclic visitor cross-cast (K0001).
pub fn MultipleResetsSwapRateHelper::accept(
  self : Self,
  visitor : @observe.Visitor[MultipleResetsSwapRateHelper],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for MultipleResetsSwapRateHelper with fn node(self) {
  self.state.helper_base.node
}

///|
pub impl @termstructures.BootstrapHelper for MultipleResetsSwapRateHelper with fn base(
  self,
) {
  self.state.helper_base
}

///|
pub impl @termstructures.BootstrapHelper for MultipleResetsSwapRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for MultipleResetsSwapRateHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  self.setTermStructure(Some(yield_term_structure_from(term_structure)))
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for MultipleResetsSwapRateHelper with fn relative_date_base(
  self,
) {
  self.relative_base
}

///|
/// Returns the state corresponding to the C++ protected members (K0016).
pub fn MultipleResetsSwapRateHelper::multiple_resets_swap_rate_helper_base(
  self : Self,
) -> MultipleResetsSwapRateHelperBase {
  self.state
}

///|
/// Derived helpers bind their relative-date callback to this method for
/// virtual date rebuilding.
pub(open) trait MultipleResetsSwapRateHelperBehavior: @termstructures.RelativeDateBootstrapHelper {
  fn multiple_resets_swap_rate_helper_base(Self) -> MultipleResetsSwapRateHelperBase
  fn initialize_multiple_resets_swap_dates(Self) -> Unit raise @base.QlError = _
}

///|
impl MultipleResetsSwapRateHelperBehavior with fn initialize_multiple_resets_swap_dates(
  self,
) raise {
  self.multiple_resets_swap_rate_helper_base().initialize_dates()
}

///|
pub impl MultipleResetsSwapRateHelperBehavior for MultipleResetsSwapRateHelper with fn multiple_resets_swap_rate_helper_base(
  self,
) {
  self.state
}
