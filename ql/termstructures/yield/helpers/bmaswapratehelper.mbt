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
pub(all) struct BMASwapRateHelperBase {
  base_ : @termstructures.BootstrapHelperBase
  term_structure_handle_ : @observe.Handle[&@yield.YieldTermStructure]
  mut tenor_ : @time.Period
  mut settlement_days_ : Int32
  mut calendar_ : @time.Calendar
  mut bma_period_ : @time.Period
  mut bma_convention_ : @time.BusinessDayConvention
  mut bma_day_counter_ : @time.DayCounter
  mut bma_index_ : @indexes.BMAIndex
  mut ibor_index_ : @indexes.IborIndex
  swap_ : Ref[@swaps.BMASwap?]
}

///|
/// Rate helper for bootstrapping over BMA swap rates.
pub struct BMASwapRateHelper {
  priv state_ : BMASwapRateHelperBase
  priv relative_base_ : @termstructures.RelativeDateBootstrapHelperBase
}

///|
pub fn BMASwapRateHelper::new(
  libor_fraction : @observe.Handle[&@quotes.Quote],
  tenor : @time.Period,
  settlement_days : Int32,
  calendar : @time.Calendar,
  bma_period : @time.Period,
  bma_convention : @time.BusinessDayConvention,
  bma_day_counter : @time.DayCounter,
  bma_index : @indexes.BMAIndex,
  ibor_index : @indexes.IborIndex,
) -> BMASwapRateHelper raise @base.QlError {
  let base = @termstructures.BootstrapHelperBase::new(
    @quotes.ExistingHandle(libor_fraction),
  )
  let term_structure_handle = new_yield_term_structure_handle()
  let swap = Ref(None)
  let state : BMASwapRateHelperBase = {
    base_: base,
    term_structure_handle_: term_structure_handle,
    tenor_: tenor.copy(),
    settlement_days_: settlement_days,
    calendar_: calendar,
    bma_period_: bma_period.copy(),
    bma_convention_: bma_convention,
    bma_day_counter_: bma_day_counter,
    bma_index_: bma_index,
    ibor_index_: ibor_index,
    swap_: swap,
  }
  let initialize_dates = fn() raise @base.QlError { state.initialize_dates() }
  base.node.register_with(@observe.Observable::node(ibor_index))
  base.node.register_with(@observe.Observable::node(bma_index))
  let relative_base = @termstructures.RelativeDateBootstrapHelperBase::new(
    base, initialize_dates,
  )
  initialize_dates()
  { state_: state, relative_base_: relative_base, }
}

///|
fn initialize_bma_swap_dates(
  base : @termstructures.BootstrapHelperBase,
  term_structure_handle : @observe.Handle[&@yield.YieldTermStructure],
  tenor : @time.Period,
  settlement_days : Int32,
  calendar : @time.Calendar,
  bma_period : @time.Period,
  bma_convention : @time.BusinessDayConvention,
  bma_day_counter : @time.DayCounter,
  bma_index : @indexes.BMAIndex,
  ibor_index : @indexes.IborIndex,
  swap : Ref[@swaps.BMASwap?],
) -> Unit raise @base.QlError {
  let earliest_date = calendar.advance(
    rate_helper_evaluation_date(),
    settlement_days,
    @time.Days,
    convention=@time.Following,
  )
  let maturity_date = earliest_date.add_period(tenor)
  let cloned_bma_index = @indexes.BMAIndex::new(
    forwarding=term_structure_handle,
  )
  let bma_schedule = @schedules.MakeSchedule::new()
    .from(earliest_date)
    .to(maturity_date)
    .with_tenor(bma_period)
    .with_calendar(@indexes.InterestRateIndex::fixing_calendar(bma_index))
    .with_convention(bma_convention)
    .backwards()
    .build()
  let libor_schedule = @schedules.MakeSchedule::new()
    .from(earliest_date)
    .to(maturity_date)
    .with_tenor(@indexes.InterestRateIndex::tenor(ibor_index))
    .with_calendar(@indexes.InterestRateIndex::fixing_calendar(ibor_index))
    .with_convention(ibor_index.business_day_convention())
    .end_of_month(flag=ibor_index.end_of_month())
    .backwards()
    .build()
  let swap_value = @swaps.BMASwap::new(
    @swapbase.Payer,
    100.0,
    libor_schedule,
    0.75,
    0.0,
    ibor_index,
    @indexes.InterestRateIndex::day_counter(ibor_index),
    bma_schedule,
    cloned_bma_index,
    bma_day_counter,
  )
  let discount_handle = ibor_index.ibor_base().term_structure_
  let engine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=discount_handle,
  )
  @swapbase.set_swap_pricing_engine(swap_value, engine)
  swap.val = Some(swap_value)
  let adjusted_maturity = calendar.adjust(
    @base.ql_wrap(() => @swapbase.Swap::maturity_date(swap_value)),
    convention=@time.Following,
  )
  let weekday = @time.Weekday::to_int(adjusted_maturity.weekday())
  let days_to_wednesday = if weekday >= 4 { 11 - weekday } else { 4 - weekday }
  let next_wednesday = adjusted_maturity.add_days(days_to_wednesday)
  let latest_date = @indexes.InterestRateIndex::value_date(
    cloned_bma_index,
    @indexes.InterestRateIndex::fixing_calendar(cloned_bma_index).adjust(
      next_wednesday,
    ),
  )
  base.set_earliest_date(earliest_date)
  base.set_latest_date(latest_date)
}

///|
fn BMASwapRateHelper::swap_value(
  self : BMASwapRateHelper,
) -> @swaps.BMASwap raise @base.QlError {
  let _ = @termstructures.BootstrapHelper::earliest_date(self)
  match self.state_.swap_.val {
    Some(swap) => swap
    None => @base.ql_fail("BMA swap not initialized")
  }
}

///|
pub fn BMASwapRateHelper::swap(
  self : BMASwapRateHelper,
) -> @swaps.BMASwap raise @base.QlError {
  self.swap_value()
}

///|
pub fn BMASwapRateHelper::impliedQuote(
  self : BMASwapRateHelper,
) -> Double raise @base.QlError {
  let _ = rate_helper_curve(self.state_.term_structure_handle_)
  let swap = self.swap_value()
  @swapbase.Swap::deep_update_swap(swap)
  @swaps.BMASwap::fairLiborFraction(swap)
}

///|
pub fn BMASwapRateHelper::setTermStructure(
  self : BMASwapRateHelper,
  term_structure : &@yield.YieldTermStructure?,
) -> Unit raise @base.QlError {
  link_rate_helper_curve(
    self.state_.base_,
    self.state_.term_structure_handle_,
    term_structure,
  )
}

///|
pub fn BMASwapRateHelper::accept(
  self : BMASwapRateHelper,
  visitor : @observe.Visitor[BMASwapRateHelper],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for BMASwapRateHelper with fn node(self) {
  self.state_.base_.node
}

///|
pub impl @termstructures.BootstrapHelper for BMASwapRateHelper with fn base(
  self,
) {
  self.state_.base_
}

///|
pub impl @termstructures.BootstrapHelper for BMASwapRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for BMASwapRateHelper with fn set_term_structure(
  self,
  term_structure,
) raise {
  let curve = yield_term_structure_from(term_structure)
  self.setTermStructure(Some(curve))
}

///|
pub impl @termstructures.BootstrapHelper for BMASwapRateHelper with fn accept(
  self,
  visitor,
) raise {
  (visitor.visit)(self)
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for BMASwapRateHelper with fn relative_date_base(
  self,
) {
  self.relative_base_
}

///|
/// Returns the state corresponding to the C++ protected members (K0016).
pub fn BMASwapRateHelper::bma_swap_rate_helper_base(
  self : BMASwapRateHelper,
) -> BMASwapRateHelperBase {
  self.state_
}

///|
/// C++ protected initializeDates. Derived helpers can call this implementation.
pub fn BMASwapRateHelperBase::initialize_dates(
  self : BMASwapRateHelperBase,
) -> Unit raise @base.QlError {
  initialize_bma_swap_dates(
    self.base_,
    self.term_structure_handle_,
    self.tenor_,
    self.settlement_days_,
    self.calendar_,
    self.bma_period_,
    self.bma_convention_,
    self.bma_day_counter_,
    self.bma_index_,
    self.ibor_index_,
    self.swap_,
  )
}

///|
/// Derived types implement the inherited BootstrapHelper slots and bind their
/// relative-date callback to initialize_bma_swap_dates for virtual rebuilding.
pub(open) trait BMASwapRateHelperBehavior: @termstructures.RelativeDateBootstrapHelper {
  fn bma_swap_rate_helper_base(Self) -> BMASwapRateHelperBase
  fn initialize_bma_swap_dates(Self) -> Unit raise @base.QlError = _
}

///|
impl BMASwapRateHelperBehavior with fn initialize_bma_swap_dates(self) raise {
  self.bma_swap_rate_helper_base().initialize_dates()
}

///|
pub impl BMASwapRateHelperBehavior for BMASwapRateHelper with fn bma_swap_rate_helper_base(
  self,
) {
  self.state_
}
