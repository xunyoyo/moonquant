// Ported from QuantLib v1.44 ql/termstructures/yield/oisratehelper.hpp.
// Ported from QuantLib v1.44 ql/termstructures/yield/oisratehelper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009, 2012 Roland Lichters
// Copyright (C) 2009, 2012 Ferdinando Ametrano

///|
/// C++ protected state, exposed for derived helpers in other packages (K0016).
pub(all) struct OISRateHelperBase {
  helper_base : @termstructures.BootstrapHelperBase
  term_structure_handle : @observe.Handle[&@yield.YieldTermStructure]
  mut settlement_days : Int32
  mut tenor : @time.Period
  mut start_date : @time.Date
  mut end_date : @time.Date
  mut overnight_index : @indexes.OvernightIndex
  swap : Ref[@coupons_swaps.OvernightIndexedSwap?]
  discount_handle : @observe.Handle[&@yield.YieldTermStructure]
  telescopic_value_dates : Bool
  discount_relinkable_handle : @observe.Handle[&@yield.YieldTermStructure]
  payment_lag : Int32
  payment_convention : @time.BusinessDayConvention
  payment_frequency : @time.Frequency
  payment_calendar : @time.Calendar
  forward_start : @time.Period
  overnight_spread : @observe.Handle[&@quotes.Quote]
  pillar_choice : @termstructures.Choice
  averaging_method : @core.RateAveraging
  end_of_month : Bool?
  fixed_payment_frequency : @time.Frequency?
  fixed_calendar : @time.Calendar
  overnight_calendar : @time.Calendar
  convention : @time.BusinessDayConvention
  fixed_day_count : @time.DayCounter
  lookback_days : Int32
  lockout_days : Int32
  apply_observation_shift : Bool
  pricer : &@coupons_swaps.FloatingRateCouponPricer?
  rule : @time.DateGeneration
}

///|
/// Rate helper for bootstrapping over Overnight Indexed Swap rates.
pub struct OISRateHelper {
  priv state_ : OISRateHelperBase
  priv relative_base_ : @termstructures.RelativeDateBootstrapHelperBase
}

///|
/// Builds an OIS helper whose start date follows the evaluation date.
pub fn OISRateHelper::new(
  fixed_rate : @quotes.QuoteHandleInput,
  settlement_days : Int32,
  tenor : @time.Period,
  overnight_index : @indexes.OvernightIndex,
  discounting_curve~ : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  ),
  telescopic_value_dates~ : Bool = false,
  payment_lag~ : Int32 = 0,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  payment_frequency~ : @time.Frequency = @time.Annual,
  payment_calendar~ : @time.Calendar = @time.Calendar::new(),
  forward_start~ : @time.Period = @time.Period::new(0, @time.Days),
  overnight_spread~ : @quotes.QuoteHandleInput = @quotes.Value(0.0),
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
  averaging_method~ : @core.RateAveraging = @core.Compound,
  end_of_month~ : Bool? = None,
  fixed_payment_frequency~ : @time.Frequency? = None,
  fixed_calendar~ : @time.Calendar = @time.Calendar::new(),
  lookback_days~ : Int32 = @base.null(),
  lockout_days~ : Int32 = 0,
  apply_observation_shift~ : Bool = false,
  pricer~ : &@coupons_swaps.FloatingRateCouponPricer? = None,
  rule~ : @time.DateGeneration = @time.Backward,
  overnight_calendar~ : @time.Calendar = @time.Calendar::new(),
  convention~ : @time.BusinessDayConvention = @time.ModifiedFollowing,
  fixed_day_count~ : @time.DayCounter = @time.DayCounter::new(),
) -> Self raise @base.QlError {
  OISRateHelper::build(
    fixed_rate,
    settlement_days,
    tenor,
    @base.null(),
    @base.null(),
    overnight_index,
    discounting_curve,
    telescopic_value_dates,
    payment_lag,
    payment_convention,
    payment_frequency,
    payment_calendar,
    forward_start,
    overnight_spread,
    pillar,
    custom_pillar_date,
    averaging_method,
    end_of_month,
    fixed_payment_frequency,
    fixed_calendar,
    lookback_days,
    lockout_days,
    apply_observation_shift,
    pricer,
    rule,
    overnight_calendar,
    convention,
    fixed_day_count,
    true,
  )
}

///|
/// Builds an OIS helper with explicit start and end dates.
pub fn OISRateHelper::with_dates(
  fixed_rate : @quotes.QuoteHandleInput,
  start_date : @time.Date,
  end_date : @time.Date,
  overnight_index : @indexes.OvernightIndex,
  discounting_curve~ : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  ),
  telescopic_value_dates~ : Bool = false,
  payment_lag~ : Int32 = 0,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  payment_frequency~ : @time.Frequency = @time.Annual,
  payment_calendar~ : @time.Calendar = @time.Calendar::new(),
  overnight_spread~ : @quotes.QuoteHandleInput = @quotes.Value(0.0),
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
  averaging_method~ : @core.RateAveraging = @core.Compound,
  end_of_month~ : Bool? = None,
  fixed_payment_frequency~ : @time.Frequency? = None,
  fixed_calendar~ : @time.Calendar = @time.Calendar::new(),
  lookback_days~ : Int32 = @base.null(),
  lockout_days~ : Int32 = 0,
  apply_observation_shift~ : Bool = false,
  pricer~ : &@coupons_swaps.FloatingRateCouponPricer? = None,
  rule~ : @time.DateGeneration = @time.Backward,
  overnight_calendar~ : @time.Calendar = @time.Calendar::new(),
  convention~ : @time.BusinessDayConvention = @time.ModifiedFollowing,
  fixed_day_count~ : @time.DayCounter = @time.DayCounter::new(),
) -> Self raise @base.QlError {
  OISRateHelper::build(
    fixed_rate,
    @base.null(),
    @time.Period::new(0, @time.Days),
    start_date,
    end_date,
    overnight_index,
    discounting_curve,
    telescopic_value_dates,
    payment_lag,
    payment_convention,
    payment_frequency,
    payment_calendar,
    @time.Period::new(0, @time.Days),
    overnight_spread,
    pillar,
    custom_pillar_date,
    averaging_method,
    end_of_month,
    fixed_payment_frequency,
    fixed_calendar,
    lookback_days,
    lockout_days,
    apply_observation_shift,
    pricer,
    rule,
    overnight_calendar,
    convention,
    fixed_day_count,
    false,
  )
}

///|
fn OISRateHelper::build(
  fixed_rate : @quotes.QuoteHandleInput,
  settlement_days : Int32,
  tenor : @time.Period,
  start_date : @time.Date,
  end_date : @time.Date,
  overnight_index : @indexes.OvernightIndex,
  discount_handle : @observe.Handle[&@yield.YieldTermStructure],
  telescopic_value_dates : Bool,
  payment_lag : Int32,
  payment_convention : @time.BusinessDayConvention,
  payment_frequency : @time.Frequency,
  payment_calendar : @time.Calendar,
  forward_start : @time.Period,
  overnight_spread : @quotes.QuoteHandleInput,
  pillar_choice : @termstructures.Choice,
  custom_pillar_date : @time.Date,
  averaging_method : @core.RateAveraging,
  end_of_month : Bool?,
  fixed_payment_frequency : @time.Frequency?,
  fixed_calendar : @time.Calendar,
  lookback_days : Int32,
  lockout_days : Int32,
  apply_observation_shift : Bool,
  pricer : &@coupons_swaps.FloatingRateCouponPricer?,
  rule : @time.DateGeneration,
  overnight_calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  fixed_day_count : @time.DayCounter,
  update_dates : Bool,
) -> Self raise @base.QlError {
  let base = @termstructures.BootstrapHelperBase::new(fixed_rate)
  let term_structure_handle = new_yield_term_structure_handle()
  let swap = Ref(None)
  let state : OISRateHelperBase = {
    helper_base: base,
    term_structure_handle,
    settlement_days,
    tenor: tenor.copy(),
    start_date,
    end_date,
    overnight_index,
    swap,
    discount_handle,
    telescopic_value_dates,
    discount_relinkable_handle: new_yield_term_structure_handle(),
    payment_lag,
    payment_convention,
    payment_frequency,
    payment_calendar,
    forward_start: forward_start.copy(),
    overnight_spread: @quotes.handle_from_variant(overnight_spread),
    pillar_choice,
    averaging_method,
    end_of_month,
    fixed_payment_frequency,
    fixed_calendar,
    overnight_calendar,
    convention,
    fixed_day_count,
    lookback_days,
    lockout_days,
    apply_observation_shift,
    pricer,
    rule,
  }
  base.set_pillar_date(custom_pillar_date)
  state.initialize(overnight_index, custom_pillar_date)
  let initialize_dates = fn() raise @base.QlError { state.initialize_dates() }
  let relative_base = @termstructures.RelativeDateBootstrapHelperBase::new(
    base,
    initialize_dates,
    update_dates~,
  )
  { state_: state, relative_base_: relative_base, }
}

///|
/// C++ protected initialize. Clones the overnight index and installs the
/// observers needed for fixing, discount-curve, and spread updates.
pub fn OISRateHelperBase::initialize(
  self : Self,
  index : @indexes.OvernightIndex,
  custom_pillar_date : @time.Date,
) -> Unit raise @base.QlError {
  let cloned_index = index.clone(self.term_structure_handle)
  let _ = @observe.Observable::node(cloned_index).unregister_with(
    @observe.Observable::node(self.term_structure_handle),
  )
  let _ = self.helper_base.node.unregister_with(
    @observe.Observable::node(self.overnight_index),
  )
  self.overnight_index = cloned_index
  self.helper_base.node.register_with(@observe.Observable::node(cloned_index))
  self.helper_base.node.register_with(
    @observe.Observable::node(self.discount_handle),
  )
  self.helper_base.node.register_with(
    @observe.Observable::node(self.overnight_spread),
  )
  self.helper_base.set_pillar_date(custom_pillar_date)
  self.initialize_dates()
}

///|
/// Rebuilds the OIS and bootstrap dates after relative-date inputs change.
pub fn OISRateHelperBase::initialize_dates(
  self : Self,
) -> Unit raise @base.QlError {
  let builder = @coupons_swaps.MakeOIS::new(self.tenor, self.overnight_index)
    .with_fixed_rate(0.0)
    .with_forward_start(self.forward_start)
    .with_discounting_term_structure(self.discount_relinkable_handle)
    .with_effective_date(self.start_date)
    .with_termination_date(self.end_date)
    .with_telescopic_value_dates(self.telescopic_value_dates)
    .with_payment_lag(self.payment_lag)
    .with_payment_adjustment(self.payment_convention)
    .with_payment_frequency(self.payment_frequency)
    .with_payment_calendar(self.payment_calendar)
    .with_averaging_method(self.averaging_method)
    .with_lookback_days(self.lookback_days)
    .with_lockout_days(self.lockout_days)
    .with_rule(self.rule)
    .with_convention(self.convention)
    .with_termination_date_convention(self.convention)
    .with_observation_shift(value=self.apply_observation_shift)
  let builder = match self.end_of_month {
    Some(value) => builder.with_end_of_month(value~)
    None => builder
  }
  let builder = match self.fixed_payment_frequency {
    Some(value) => builder.with_fixed_leg_payment_frequency(value)
    None => builder
  }
  let builder = if self.fixed_calendar.empty() {
    builder
  } else {
    builder.with_fixed_leg_calendar(self.fixed_calendar)
  }
  let builder = if self.fixed_day_count.empty() {
    builder
  } else {
    builder.with_fixed_leg_day_count(self.fixed_day_count)
  }
  let builder = if self.overnight_calendar.empty() {
    builder
  } else {
    builder.with_overnight_leg_calendar(self.overnight_calendar)
  }
  let builder = if @base.is_null(self.start_date) &&
    !@base.is_null(self.settlement_days) {
    builder.with_settlement_days(self.settlement_days)
  } else {
    builder
  }
  let built_swap = @base.ql_wrap(() => builder.build())
  match self.pricer {
    Some(pricer) =>
      @coupons_swaps.setCouponPricer(
        @coupons_swaps.OvernightIndexedSwap::overnight_leg(built_swap),
        pricer,
      )
    None => ()
  }
  @swaps.simplifyNotificationGraphForSwap(built_swap, unregister_coupons=true)
  let earliest_date = @base.ql_wrap(() => @swapbase.Swap::start_date(built_swap))
  let maturity_date = @base.ql_wrap(() => {
    @swapbase.Swap::maturity_date(built_swap)
  })
  let overnight_leg = @coupons_swaps.OvernightIndexedSwap::overnight_leg(
    built_swap,
  )
  let fixed_leg = @swapbase.FixedVsFloatingSwap::fixed_leg(built_swap)
  @base.ql_require(!overnight_leg.is_empty(), "overnight leg is empty")
  @base.ql_require(!fixed_leg.is_empty(), "fixed leg is empty")
  let last_overnight = overnight_leg[overnight_leg.length() - 1]
  let overnight_payment_date = @observe.Event::date(last_overnight)
  let fixed_payment_date = @observe.Event::date(
    fixed_leg[fixed_leg.length() - 1],
  )
  let last_payment_date = if overnight_payment_date > fixed_payment_date {
    overnight_payment_date
  } else {
    fixed_payment_date
  }
  let overnight_coupon = match
    @coupons_swaps.as_overnight_indexed_coupon(last_overnight) {
    Some(coupon) => coupon
    None =>
      @base.ql_fail("last overnight cashflow is not an OvernightIndexedCoupon")
  }
  let fixing_end_date = @indexes.InterestRateIndex::maturity_date(
    self.overnight_index,
    @indexes.InterestRateIndex::value_date(
      self.overnight_index,
      @coupons_swaps.FloatingRateCoupon::fixingDate(overnight_coupon),
    ),
  )
  let latest_relevant_date = if maturity_date > last_payment_date {
    if maturity_date > fixing_end_date {
      maturity_date
    } else {
      fixing_end_date
    }
  } else if last_payment_date > fixing_end_date {
    last_payment_date
  } else {
    fixing_end_date
  }
  let selected_pillar = pillar_date(
    self.pillar_choice,
    self.helper_base.pillar_date_,
    maturity_date,
    latest_relevant_date,
    earliest_date,
  )
  self.helper_base.set_earliest_date(earliest_date)
  self.helper_base.set_maturity_date(maturity_date)
  self.helper_base.set_latest_relevant_date(latest_relevant_date)
  self.helper_base.set_pillar_date(selected_pillar)
  self.helper_base.set_latest_date(latest_relevant_date)
  self.swap.val = Some(built_swap)
}

///|
fn OISRateHelper::swap_value(
  self : Self,
) -> @coupons_swaps.OvernightIndexedSwap raise @base.QlError {
  let _ = @termstructures.BootstrapHelper::earliest_date(self)
  match self.state_.swap.val {
    Some(swap) => swap
    None => @base.ql_fail("OIS not initialized")
  }
}

///|
pub fn OISRateHelper::swap(
  self : Self,
) -> @coupons_swaps.OvernightIndexedSwap raise @base.QlError {
  self.swap_value()
}

///|
pub fn OISRateHelper::impliedQuote(self : Self) -> Double raise @base.QlError {
  let _ = rate_helper_curve(self.state_.term_structure_handle)
  let swap = self.swap_value()
  @valuation.Instrument::deep_update(swap)
  let floating_npv = @base.ql_wrap(() => {
    @coupons_swaps.OvernightIndexedSwap::overnight_leg_npv(swap)
  })
  let floating_bps = @base.ql_wrap(() => {
    @coupons_swaps.OvernightIndexedSwap::overnight_leg_bps(swap)
  })
  let spread = if self.state_.overnight_spread.empty() {
    0.0
  } else {
    @quotes.Quote::value(self.state_.overnight_spread.get())
  }
  let spread_npv = floating_bps / 1.0e-4 * spread
  let fixed_bps = @base.ql_wrap(() => {
    @swapbase.FixedVsFloatingSwap::fixed_leg_bps(swap)
  })
  -(floating_npv + spread_npv) / (fixed_bps / 1.0e-4)
}

///|
pub fn OISRateHelper::setTermStructure(
  self : Self,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  @base.ql_require(term_structure is Some(_), "null term structure given")
  let curve = match term_structure {
    Some(curve) => curve
    None => @base.ql_fail("null term structure given")
  }
  self.state_.term_structure_handle.link_to(
    Some(curve),
    register_as_observer=false,
  )
  if self.state_.discount_handle.empty() {
    self.state_.discount_relinkable_handle.link_to(
      Some(curve),
      register_as_observer=false,
    )
  } else {
    self.state_.discount_relinkable_handle.link_to(
      Some(self.state_.discount_handle.get()),
      register_as_observer=false,
    )
  }
  @termstructures.BootstrapHelper::set_term_structure(
    BootstrapHelperState::{ state: self.state_.helper_base, },
    Some(curve),
  )
}

///|
pub fn OISRateHelper::accept(
  self : Self,
  visitor : @observe.Visitor[OISRateHelper],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for OISRateHelper with fn node(self) {
  self.state_.helper_base.node
}

///|
pub impl @termstructures.BootstrapHelper for OISRateHelper with fn base(self) {
  self.state_.helper_base
}

///|
pub impl @termstructures.BootstrapHelper for OISRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for OISRateHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  let curve = yield_term_structure_from(term_structure)
  self.setTermStructure(Some(curve))
}

///|
pub impl @termstructures.BootstrapHelper for OISRateHelper with fn accept(
  self,
  visitor,
) raise {
  (visitor.visit)(self)
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for OISRateHelper with fn relative_date_base(
  self,
) {
  self.relative_base_
}

///|
/// Returns the state corresponding to the C++ protected members (K0016).
pub fn OISRateHelper::ois_rate_helper_base(self : Self) -> OISRateHelperBase {
  self.state_
}

///|
/// Extension surface for derived OIS helpers and their date initialization.
pub(open) trait OISRateHelperBehavior: @termstructures.RelativeDateBootstrapHelper {
  fn ois_rate_helper_base(Self) -> OISRateHelperBase
  fn initialize_ois_dates(Self) -> Unit raise @base.QlError = _
}

///|
impl OISRateHelperBehavior with fn initialize_ois_dates(self) raise {
  self.ois_rate_helper_base().initialize_dates()
}

///|
pub impl OISRateHelperBehavior for OISRateHelper with fn ois_rate_helper_base(
  self,
) {
  self.state_
}
