// Ported from QuantLib v1.44 ql/termstructures/yield/ratehelpers.hpp.
// Ported from QuantLib v1.44 ql/termstructures/yield/ratehelpers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007, 2008 StatPro Italia srl
// Copyright (C) 2007, 2008, 2009, 2015 Ferdinando Ametrano
// Copyright (C) 2007, 2009 Roland Lichters
// Copyright (C) 2015 Maddalena Zanzi
// Copyright (C) 2015 Paolo Mazzocchi
// Copyright (C) 2018 Matthias Lungwitz

///|
/// C++ protected state, exposed for derived helpers in other packages (K0016).
pub(all) struct SwapRateHelperBase {
  helper_base : @termstructures.BootstrapHelperBase
  term_structure_handle : @observe.Handle[&@yield.YieldTermStructure]
  swap : Ref[@coupons_swaps.VanillaSwap?]
  mut ibor_index : @indexes.IborIndex
  mut tenor : @time.Period
  mut start_date : @time.Date
  mut end_date : @time.Date
  mut settlement_days : Int32
  mut calendar : @time.Calendar
  mut fixed_frequency : @time.Frequency
  mut fixed_convention : @time.BusinessDayConvention
  mut fixed_day_counter : @time.DayCounter
  mut spread_handle : @observe.Handle[&@quotes.Quote]
  mut forward_start : @time.Period
  mut discount_handle : @observe.Handle[&@yield.YieldTermStructure]
  discount_relinkable_handle : @observe.Handle[&@yield.YieldTermStructure]
  mut pillar : @termstructures.Choice
  mut custom_pillar_date : @time.Date
  mut end_of_month : Bool
  mut use_indexed_coupons : Bool?
  mut floating_convention : @time.BusinessDayConvention?
  mut coupon_pricer : &@coupons_swaps.FloatingRateCouponPricer?
}

///|
/// Concrete swap rate helper, with shared protected state for extension.
pub struct SwapRateHelper {
  priv base_ : @termstructures.BootstrapHelperBase
  priv relative_base_ : @termstructures.RelativeDateBootstrapHelperBase
  priv term_structure_handle_ : @observe.Handle[&@yield.YieldTermStructure]
  priv config_ : SwapRateHelperBase
  priv swap_ : Ref[@coupons_swaps.VanillaSwap?]
}

///|
/// Builds a helper from a swap index's conventions.
pub fn SwapRateHelper::with_swap_index(
  rate : @quotes.QuoteHandleInput,
  swap_index : &@coupons_swaps.SwapIndex,
  spread~ : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(
    @observe.Observable::node,
  ),
  forward_start~ : @time.Period = @time.Period::new(0, @time.Days),
  discounting_curve~ : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  ),
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
  end_of_month~ : Bool = false,
  use_indexed_coupons~ : Bool? = None,
  coupon_pricer~ : &@coupons_swaps.FloatingRateCouponPricer? = None,
) -> SwapRateHelper raise @base.QlError {
  let index = match @coupons_swaps.SwapIndex::iborIndex(swap_index) {
    Some(index) => index
    None => @base.ql_fail("swap index does not provide an Ibor index")
  }
  SwapRateHelper::create(
    rate,
    index,
    @indexes.InterestRateIndex::tenor(swap_index),
    @curvebase.Index::fixing_calendar(swap_index),
    @coupons_swaps.SwapIndex::fixedLegTenor(swap_index).frequency(),
    @coupons_swaps.SwapIndex::fixedLegConvention(swap_index),
    @indexes.InterestRateIndex::day_counter(swap_index),
    spread,
    forward_start,
    discounting_curve,
    @base.null(),
    @base.null(),
    @base.null(),
    pillar,
    custom_pillar_date,
    end_of_month,
    use_indexed_coupons,
    None,
    coupon_pricer,
    true,
  )
}

///|
/// Builds a helper from explicit fixed- and floating-leg conventions.
pub fn SwapRateHelper::with_index(
  rate : @quotes.QuoteHandleInput,
  tenor : @time.Period,
  calendar : @time.Calendar,
  fixed_frequency : @time.Frequency,
  fixed_convention : @time.BusinessDayConvention,
  fixed_day_counter : @time.DayCounter,
  ibor_index : @indexes.IborIndex,
  spread~ : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(
    @observe.Observable::node,
  ),
  forward_start~ : @time.Period = @time.Period::new(0, @time.Days),
  discounting_curve~ : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  ),
  settlement_days~ : Int32 = @base.null(),
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
  end_of_month~ : Bool = false,
  use_indexed_coupons~ : Bool? = None,
  floating_convention~ : @time.BusinessDayConvention? = None,
  coupon_pricer~ : &@coupons_swaps.FloatingRateCouponPricer? = None,
) -> SwapRateHelper raise @base.QlError {
  SwapRateHelper::create(
    rate,
    ibor_index,
    tenor,
    calendar,
    fixed_frequency,
    fixed_convention,
    fixed_day_counter,
    spread,
    forward_start,
    discounting_curve,
    settlement_days,
    @base.null(),
    @base.null(),
    pillar,
    custom_pillar_date,
    end_of_month,
    use_indexed_coupons,
    floating_convention,
    coupon_pricer,
    true,
  )
}

///|
/// Builds a helper with fixed explicit start and end dates.
pub fn SwapRateHelper::with_dates(
  rate : @quotes.QuoteHandleInput,
  start_date : @time.Date,
  end_date : @time.Date,
  calendar : @time.Calendar,
  fixed_frequency : @time.Frequency,
  fixed_convention : @time.BusinessDayConvention,
  fixed_day_counter : @time.DayCounter,
  ibor_index : @indexes.IborIndex,
  spread~ : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(
    @observe.Observable::node,
  ),
  discounting_curve~ : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  ),
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
  end_of_month~ : Bool = false,
  use_indexed_coupons~ : Bool? = None,
  floating_convention~ : @time.BusinessDayConvention? = None,
  coupon_pricer~ : &@coupons_swaps.FloatingRateCouponPricer? = None,
) -> SwapRateHelper raise @base.QlError {
  @base.ql_require(
    fixed_frequency != @time.Once,
    "fixedFrequency == Once is not supported with explicit start and end dates",
  )
  SwapRateHelper::create(
    rate,
    ibor_index,
    @time.Period::new(0, @time.Days),
    calendar,
    fixed_frequency,
    fixed_convention,
    fixed_day_counter,
    spread,
    @time.Period::new(0, @time.Days),
    discounting_curve,
    @base.null(),
    start_date,
    end_date,
    pillar,
    custom_pillar_date,
    end_of_month,
    use_indexed_coupons,
    floating_convention,
    coupon_pricer,
    false,
  )
}

///|
fn SwapRateHelper::create(
  rate : @quotes.QuoteHandleInput,
  ibor_index : @indexes.IborIndex,
  tenor : @time.Period,
  calendar : @time.Calendar,
  fixed_frequency : @time.Frequency,
  fixed_convention : @time.BusinessDayConvention,
  fixed_day_counter : @time.DayCounter,
  spread_handle : @observe.Handle[&@quotes.Quote],
  forward_start : @time.Period,
  discount_handle : @observe.Handle[&@yield.YieldTermStructure],
  settlement_days : Int32,
  start_date : @time.Date,
  end_date : @time.Date,
  pillar : @termstructures.Choice,
  custom_pillar_date : @time.Date,
  end_of_month : Bool,
  use_indexed_coupons : Bool?,
  floating_convention : @time.BusinessDayConvention?,
  coupon_pricer : &@coupons_swaps.FloatingRateCouponPricer?,
  update_dates : Bool,
) -> SwapRateHelper raise @base.QlError {
  let base = @termstructures.BootstrapHelperBase::new(rate)
  let term_structure_handle = new_yield_term_structure_handle()
  let discount_relinkable_handle = new_yield_term_structure_handle()
  let cloned_index = ibor_index.clone(term_structure_handle)
  let swap = Ref(None)
  let config : SwapRateHelperBase = {
    helper_base: base,
    term_structure_handle,
    swap,
    ibor_index: cloned_index,
    tenor: tenor.copy(),
    start_date,
    end_date,
    settlement_days,
    calendar,
    fixed_frequency,
    fixed_convention,
    fixed_day_counter,
    spread_handle,
    forward_start: forward_start.copy(),
    discount_handle,
    discount_relinkable_handle,
    pillar,
    custom_pillar_date,
    end_of_month,
    use_indexed_coupons,
    floating_convention,
    coupon_pricer,
  }
  let _ = @observe.Observable::node(cloned_index).unregister_with(
    @observe.Observable::node(term_structure_handle),
  )
  base.node.register_with(@observe.Observable::node(cloned_index))
  base.node.register_with(@observe.Observable::node(spread_handle))
  base.node.register_with(@observe.Observable::node(discount_handle))
  match coupon_pricer {
    Some(pricer) => base.node.register_with(@observe.Observable::node(pricer))
    None => ()
  }
  let initialize_dates = fn() raise @base.QlError { config.initialize_dates() }
  let relative_base = @termstructures.RelativeDateBootstrapHelperBase::new(
    base,
    initialize_dates,
    update_dates~,
  )
  initialize_dates()
  {
    base_: base,
    relative_base_: relative_base,
    term_structure_handle_: term_structure_handle,
    config_: config,
    swap_: swap,
  }
}

///|
fn initialize_swap_dates(
  base : @termstructures.BootstrapHelperBase,
  index : @indexes.IborIndex,
  config : SwapRateHelperBase,
  swap : Ref[@coupons_swaps.VanillaSwap?],
) -> Unit raise @base.QlError {
  let builder = @coupons_swaps.MakeVanillaSwap::new(
      config.tenor,
      index,
      fixed_rate=0.0,
      forward_start=config.forward_start,
    )
    .with_effective_date(config.start_date)
    .with_termination_date(config.end_date)
    .with_discounting_term_structure(config.discount_relinkable_handle)
    .with_fixed_leg_day_count(config.fixed_day_counter)
    .with_fixed_leg_tenor(
      if config.fixed_frequency == @time.Once {
        config.tenor
      } else {
        @time.Period::from_frequency(config.fixed_frequency)
      },
    )
    .with_fixed_leg_convention(config.fixed_convention)
    .with_fixed_leg_termination_date_convention(config.fixed_convention)
    .with_fixed_leg_calendar(config.calendar)
    .with_fixed_leg_end_of_month(value=config.end_of_month)
    .with_floating_leg_calendar(config.calendar)
    .with_floating_leg_end_of_month(value=config.end_of_month)
    .with_indexed_coupons(indexed=config.use_indexed_coupons)
  let builder = match config.floating_convention {
    Some(convention) =>
      builder
      .with_floating_leg_convention(convention)
      .with_floating_leg_termination_date_convention(convention)
    None => builder
  }
  let builder = if @base.is_null(config.start_date) &&
    !@base.is_null(config.settlement_days) {
    builder.with_settlement_days(config.settlement_days)
  } else {
    builder
  }
  let built_swap = @base.ql_wrap(() => builder.build())
  match config.coupon_pricer {
    Some(pricer) =>
      @coupons_swaps.setCouponPricer(
        @swapbase.FixedVsFloatingSwap::floating_leg(built_swap),
        pricer,
      )
    None => ()
  }
  @swaps.simplifyNotificationGraphForSwap(built_swap, unregister_coupons=true)
  let earliest_date = @base.ql_wrap(() => @swapbase.Swap::start_date(built_swap))
  let maturity_date = @base.ql_wrap(() => {
    @swapbase.Swap::maturity_date(built_swap)
  })
  let floating_leg = @swapbase.FixedVsFloatingSwap::floating_leg(built_swap)
  @base.ql_require(!floating_leg.is_empty(), "swap floating leg is empty")
  let last_cashflow = floating_leg[floating_leg.length() - 1]
  let latest_relevant_date = match
    @coupons_swaps.as_ibor_coupon(last_cashflow) {
    Some(coupon) => {
      let fixing_end_date = @coupons_swaps.IborCoupon::fixingEndDate(coupon)
      if fixing_end_date > maturity_date {
        fixing_end_date
      } else {
        maturity_date
      }
    }
    None => @base.ql_fail("swap floating leg does not contain an Ibor coupon")
  }
  let selected_pillar = match config.pillar {
    @termstructures.MaturityDate => maturity_date
    @termstructures.LastRelevantDate => latest_relevant_date
    @termstructures.CustomDate => {
      validate_custom_pillar_date(
        config.custom_pillar_date,
        earliest_date,
        latest_relevant_date,
      )
      config.custom_pillar_date
    }
  }
  base.set_earliest_date(earliest_date)
  base.set_maturity_date(maturity_date)
  base.set_latest_relevant_date(latest_relevant_date)
  base.set_pillar_date(selected_pillar)
  base.set_latest_date(selected_pillar)
  swap.val = Some(built_swap)
}

///|
fn SwapRateHelper::swap_value(
  self : SwapRateHelper,
) -> @coupons_swaps.VanillaSwap raise @base.QlError {
  let _ = @termstructures.BootstrapHelper::earliest_date(self)
  match self.swap_.val {
    Some(swap) => swap
    None => @base.ql_fail("swap not initialized")
  }
}

///|
pub fn SwapRateHelper::spread(
  self : SwapRateHelper,
) -> Double raise @base.QlError {
  if self.config_.spread_handle.empty() {
    0.0
  } else {
    @quotes.Quote::value(self.config_.spread_handle.get())
  }
}

///|
pub fn SwapRateHelper::swap(
  self : SwapRateHelper,
) -> @coupons_swaps.VanillaSwap raise @base.QlError {
  self.swap_value()
}

///|
pub fn SwapRateHelper::forwardStart(self : SwapRateHelper) -> @time.Period {
  self.config_.forward_start.copy()
}

///|
pub fn SwapRateHelper::impliedQuote(
  self : SwapRateHelper,
) -> Double raise @base.QlError {
  let _ = rate_helper_curve(self.term_structure_handle_)
  let swap = self.swap_value()
  @swapbase.Swap::deep_update_swap(swap)
  let floating_npv = @base.ql_wrap(() => {
    @swapbase.FixedVsFloatingSwap::floating_leg_npv(swap)
  })
  let floating_bps = @base.ql_wrap(() => {
    @swapbase.FixedVsFloatingSwap::floating_leg_bps(swap)
  })
  let spread_npv = floating_bps / 1.0e-4 * self.spread()
  let fixed_bps = @base.ql_wrap(() => {
    @swapbase.FixedVsFloatingSwap::fixed_leg_bps(swap)
  })
  -(floating_npv + spread_npv) / (fixed_bps / 1.0e-4)
}

///|
pub fn SwapRateHelper::setTermStructure(
  self : SwapRateHelper,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  guard term_structure is Some(curve) else {
    @base.ql_fail("null term structure given")
  }
  let discount = if self.config_.discount_handle.empty() {
    curve
  } else {
    self.config_.discount_handle.get()
  }
  self.config_.discount_relinkable_handle.link_to(
    Some(discount),
    register_as_observer=false,
  )
  link_rate_helper_curve(
    self.base_,
    self.term_structure_handle_,
    term_structure,
  )
}

///|
pub fn SwapRateHelper::accept(
  self : SwapRateHelper,
  visitor : @observe.Visitor[SwapRateHelper],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for SwapRateHelper with fn node(self) {
  self.base_.node
}

///|
pub impl @termstructures.BootstrapHelper for SwapRateHelper with fn base(self) {
  self.base_
}

///|
pub impl @termstructures.BootstrapHelper for SwapRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for SwapRateHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  let curve = yield_term_structure_from(term_structure)
  self.setTermStructure(Some(curve))
}

///|
pub impl @termstructures.BootstrapHelper for SwapRateHelper with fn accept(
  self,
  visitor,
) raise {
  (visitor.visit)(self)
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for SwapRateHelper with fn relative_date_base(
  self,
) {
  self.relative_base_
}

///|
/// Returns the state corresponding to the C++ protected members (K0016).
pub fn SwapRateHelper::swap_rate_helper_base(
  self : SwapRateHelper,
) -> SwapRateHelperBase {
  self.config_
}

///|
/// C++ protected initializeDates. Derived helpers can call this implementation.
pub fn SwapRateHelperBase::initialize_dates(
  self : SwapRateHelperBase,
) -> Unit raise @base.QlError {
  initialize_swap_dates(self.helper_base, self.ibor_index, self, self.swap)
}

///|
/// C++ protected initialize. Installs the cloned index and its notifications.
pub fn SwapRateHelperBase::initialize(
  self : SwapRateHelperBase,
  index : @indexes.IborIndex,
  custom_pillar_date : @time.Date,
) -> Unit raise @base.QlError {
  let cloned = index.clone(self.term_structure_handle)
  let _ = @observe.Observable::node(cloned).unregister_with(
    @observe.Observable::node(self.term_structure_handle),
  )
  let _ = self.helper_base.node.unregister_with(
    @observe.Observable::node(self.ibor_index),
  )
  self.ibor_index = cloned
  self.custom_pillar_date = custom_pillar_date
  self.helper_base.node.register_with(@observe.Observable::node(cloned))
  self.helper_base.node.register_with(
    @observe.Observable::node(self.spread_handle),
  )
  self.helper_base.node.register_with(
    @observe.Observable::node(self.discount_handle),
  )
  match self.coupon_pricer {
    Some(pricer) =>
      self.helper_base.node.register_with(@observe.Observable::node(pricer))
    None => ()
  }
  self.initialize_dates()
}

///|
/// Extension surface for C++ derived swap helpers. Implement the inherited
/// BootstrapHelper slots on the derived type, and bind its relative-date
/// callback to initialize_swap_dates so overrides participate in rebuilding.
pub(open) trait SwapRateHelperBehavior: @termstructures.RelativeDateBootstrapHelper {
  fn swap_rate_helper_base(Self) -> SwapRateHelperBase
  fn initialize_swap_dates(Self) -> Unit raise @base.QlError = _
}

///|
impl SwapRateHelperBehavior with fn initialize_swap_dates(self) raise {
  self.swap_rate_helper_base().initialize_dates()
}

///|
pub impl SwapRateHelperBehavior for SwapRateHelper with fn swap_rate_helper_base(
  self,
) {
  self.config_
}
