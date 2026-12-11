// Ported from QuantLib v1.44 ql/experimental/termstructures/basisswapratehelpers.hpp.
// Ported from QuantLib v1.44 ql/experimental/termstructures/basisswapratehelpers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 StatPro Italia srl
// Copyright (C) 2026 Kyrylo Protsenko

///|
priv struct BasisSwapSchedule {
  tenor : @time.Period
  settlement_days : Int32
  calendar : @time.Calendar
  convention : @time.BusinessDayConvention
  end_of_month : Bool
  rule : @time.DateGeneration
}

///|
fn BasisSwapSchedule::build(
  self : BasisSwapSchedule,
  start : @time.Date,
  end : @time.Date,
  leg_tenor : @time.Period,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.MakeSchedule::new()
  .from(start)
  .to(end)
  .with_tenor(leg_tenor)
  .with_calendar(self.calendar)
  .with_convention(self.convention)
  .end_of_month(flag=self.end_of_month)
  .with_rule(self.rule)
  .build()
}

///|
priv struct BasisSwapLeg {
  flows : @core.Leg
  maturity : @time.Date
  last_payment : @time.Date
  fixing_end : @time.Date
}

///|
fn basis_swap_ibor_leg(
  schedule : @schedules.Schedule,
  index : @indexes.IborIndex,
  payment_lag : Int32,
  use_indexed_coupons : Bool?,
  stub_selection : @coupons_swaps.StubIndexSelection,
) -> BasisSwapLeg raise @base.QlError {
  let builder = @coupons_swaps.IborLeg::new(schedule, index)
    .with_notional(100.0)
    .with_payment_lag(payment_lag)
    .with_stub_index_selection(stub_selection)
  if use_indexed_coupons is Some(indexed) {
    let _ = builder.with_indexed_coupons(indexed~)
  }
  let flows = builder.build()
  guard flows is [.., last] &&
    @coupons_swaps.as_ibor_coupon(last) is Some(coupon) else {
    @base.ql_fail("expected a final ibor coupon")
  }
  {
    flows,
    maturity: schedule.end_date(),
    last_payment: @observe.Event::date(last),
    fixing_end: @coupons_swaps.IborCoupon::fixingEndDate(coupon),
  }
}

///|
fn basis_swap_overnight_leg(
  schedule : @schedules.Schedule,
  index : @indexes.OvernightIndex,
  payment_lag : Int32,
  averaging : @core.RateAveraging,
  telescopic : Bool,
) -> BasisSwapLeg raise @base.QlError {
  let flows = @coupons_swaps.OvernightLeg::new(schedule, index)
    .withNotional(100.0)
    .withPaymentLag(payment_lag)
    .withTelescopicValueDates(value=telescopic && averaging == @core.Compound)
    .withAveragingMethod(averaging)
    .build()
  guard flows is [.., last] &&
    @coupons_swaps.as_overnight_indexed_coupon(last) is Some(coupon) else {
    @base.ql_fail("expected a final overnight coupon")
  }
  let fixing = @coupons_swaps.FloatingRateCoupon::fixingDate(coupon)
  let ibor_index = index.as_ibor_index()
  {
    flows,
    maturity: schedule.end_date(),
    last_payment: @observe.Event::date(last),
    fixing_end: ibor_index.maturity_date(ibor_index.value_date(fixing)),
  }
}

///|
priv struct BasisSwapHelperState {
  base : @bootstrap.BootstrapHelperBase
  relative : @bootstrap.RelativeDateBootstrapHelperBase
  forwarding : @observe.Handle[&@yield.YieldTermStructure]
  external_discount : @observe.Handle[&@yield.YieldTermStructure]
  bootstrap_discount : @observe.Handle[&@yield.YieldTermStructure]?
  margin_leg : Int32
  swap : Ref[@swapbase.SwapBase?]
}

///|
fn BasisSwapHelperState::new(
  basis : @quotes.QuoteHandleInput,
  schedule : BasisSwapSchedule,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
  external_discount : @observe.Handle[&@yield.YieldTermStructure],
  use_bootstrap_discount : Bool,
  margin_leg : Int32,
  index_nodes : Array[@observe.Node],
  build_legs : (@time.Date, @time.Date) -> (BasisSwapLeg, BasisSwapLeg) raise @base.QlError,
) -> BasisSwapHelperState raise @base.QlError {
  let base = @bootstrap.BootstrapHelperBase::new(basis)
  for node in index_nodes {
    base.node.register_with(node)
  }
  base.node.register_with(@observe.Observable::node(external_discount))
  let bootstrap_discount = if use_bootstrap_discount {
    Some(new_yield_term_structure_handle())
  } else {
    None
  }
  let discount = bootstrap_discount.unwrap_or(external_discount)
  let swap = Ref(None)
  let initialize_dates = fn() raise @base.QlError {
    let today = match @observe.Settings::current().evaluation_date() {
      Some(date) => date
      None => @time.Date::todays_date()
    }
    let earliest = schedule.calendar.advance(
      today,
      schedule.settlement_days,
      @time.Days,
      convention=@time.Following,
    )
    // Keep the termination date unadjusted until schedule generation.
    let termination = earliest.add_period(schedule.tenor)
    let (base_leg, other_leg) = build_legs(earliest, termination)
    let instrument = @swapbase.SwapBase::new(base_leg.flows, other_leg.flows)
    let engine = @swapbase.DiscountingSwapEngine::new(discount_curve=discount)
    @swapbase.set_swap_pricing_engine(instrument, engine)
    let maturity = @cmp.maximum(base_leg.maturity, other_leg.maturity)
    let last_payment = @cmp.maximum(
      base_leg.last_payment,
      other_leg.last_payment,
    )
    let latest = @cmp.maximum(
      @cmp.maximum(maturity, last_payment),
      @cmp.maximum(base_leg.fixing_end, other_leg.fixing_end),
    )
    base.set_earliest_date(earliest)
    base.set_maturity_date(maturity)
    base.set_latest_relevant_date(latest)
    base.set_pillar_date(latest)
    swap.val = Some(instrument)
  }
  let relative = @bootstrap.RelativeDateBootstrapHelperBase::new(
    base, initialize_dates,
  )
  initialize_dates()
  {
    base,
    relative,
    forwarding,
    external_discount,
    bootstrap_discount,
    margin_leg,
    swap,
  }
}

///|
fn BasisSwapHelperState::underlying_swap(
  self : BasisSwapHelperState,
) -> &@swapbase.Swap raise @base.QlError {
  let _ = @bootstrap.BootstrapHelper::earliest_date(self)
  guard self.swap.val is Some(swap) else {
    @base.ql_fail("swap not initialized")
  }
  swap
}

///|
fn BasisSwapHelperState::link_curve(
  self : BasisSwapHelperState,
  structure : &@curvebase.TermStructure?,
) -> Unit raise @base.QlError {
  guard structure is Some(term_structure) else {
    @base.ql_fail("null term structure given")
  }
  guard @yield.as_yield_term_structure(term_structure) is Some(curve) else {
    @base.ql_fail("term structure is not a yield term structure")
  }
  self.forwarding.link_to(Some(curve), register_as_observer=false)
  if self.bootstrap_discount is Some(discount) {
    let discount_curve = if self.external_discount.empty() {
      curve
    } else {
      self.external_discount.get()
    }
    discount.link_to(Some(discount_curve), register_as_observer=false)
  }
  @bootstrap.BootstrapHelper::set_term_structure(self, structure)
}

///|
impl @observe.Observable for BasisSwapHelperState with fn node(self) {
  self.base.node
}

///|
impl @bootstrap.BootstrapHelper for BasisSwapHelperState with fn base(self) {
  self.base
}

///|
impl @bootstrap.BootstrapHelper for BasisSwapHelperState with fn implied_quote(
  self,
) raise {
  let swap = self.underlying_swap()
  @swapbase.Swap::deep_update_swap(swap)
  let npv = @base.ql_wrap(() => @valuation.Instrument::npv(swap))
  let bps = @base.ql_wrap(() => @swapbase.Swap::leg_bps(swap, self.margin_leg))
  -(npv / bps) * 1.0e-4
}

///|
fn[A : @observe.Observable, B : @observe.Observable] basis_swap_index_nodes(
  base_index : A,
  other_index : B,
  bootstrap_base_curve : Bool,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> Array[@observe.Node] {
  let base_node = @observe.Observable::node(base_index)
  let other_node = @observe.Observable::node(other_index)
  let cloned = if bootstrap_base_curve { base_node } else { other_node }
  let _ = cloned.unregister_with(@observe.Observable::node(forwarding))
  [base_node, other_node]
}

///|
/// Bootstraps either IBOR projection curve using an external discount curve.
/// The basis is quoted on the base leg.
pub struct IborIborBasisSwapRateHelper {
  priv state : BasisSwapHelperState
}

///|
pub fn IborIborBasisSwapRateHelper::new(
  basis : @quotes.QuoteHandleInput,
  tenor : @time.Period,
  settlement_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  base_index : @indexes.IborIndex?,
  other_index : @indexes.IborIndex?,
  discount_handle : @observe.Handle[&@yield.YieldTermStructure],
  bootstrap_base_curve : Bool,
  use_indexed_coupons? : Bool,
  rule~ : @time.DateGeneration = @time.Backward,
  payment_lag~ : Int32 = 0,
  base_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
  other_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
) -> IborIborBasisSwapRateHelper raise @base.QlError {
  @base.ql_require(base_index is Some(_), "null base ibor index")
  let base_index = base_index.unwrap()
  @base.ql_require(other_index is Some(_), "null other ibor index")
  let other_index = other_index.unwrap()
  let bootstrap_stub = if bootstrap_base_curve {
    base_stub_index_selection
  } else {
    other_stub_index_selection
  }
  @base.ql_require(
    bootstrap_stub.empty(),
    "stub index conventions are not supported on the leg whose forecast curve is being bootstrapped",
  )
  let forwarding = new_yield_term_structure_handle()
  let (base_index, other_index) = if bootstrap_base_curve {
    (base_index.clone(forwarding), other_index)
  } else {
    (base_index, other_index.clone(forwarding))
  }
  let nodes = basis_swap_index_nodes(
    base_index, other_index, bootstrap_base_curve, forwarding,
  )
  for selection in [base_stub_index_selection, other_stub_index_selection] {
    for index in selection.indices() {
      nodes.push(@observe.Observable::node(index))
    }
  }
  let schedule = {
    tenor: tenor.copy(),
    settlement_days,
    calendar,
    convention,
    end_of_month,
    rule,
  }
  let state = BasisSwapHelperState::new(
    basis,
    schedule,
    forwarding,
    discount_handle,
    false,
    0,
    nodes,
    fn(start, end) raise @base.QlError {
      let base_schedule = schedule.build(
        start,
        end,
        @indexes.InterestRateIndex::tenor(base_index),
      )
      let other_schedule = schedule.build(
        start,
        end,
        @indexes.InterestRateIndex::tenor(other_index),
      )
      (
        basis_swap_ibor_leg(
          base_schedule, base_index, payment_lag, use_indexed_coupons, base_stub_index_selection,
        ),
        basis_swap_ibor_leg(
          other_schedule, other_index, payment_lag, use_indexed_coupons, other_stub_index_selection,
        ),
      )
    },
  )
  { state, }
}

///|
/// Bootstraps the overnight or IBOR projection curve. Discounting defaults to
/// the curve under construction and the basis defaults to the overnight leg.
pub struct OvernightIborBasisSwapRateHelper {
  priv state : BasisSwapHelperState
}

///|
pub fn OvernightIborBasisSwapRateHelper::new(
  basis : @quotes.QuoteHandleInput,
  tenor : @time.Period,
  settlement_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  base_index : @indexes.OvernightIndex?,
  other_index : @indexes.IborIndex?,
  discount_handle~ : @observe.Handle[&@yield.YieldTermStructure] = new_yield_term_structure_handle(),
  bootstrap_base_curve~ : Bool = false,
  payment_lag~ : Int32 = 0,
  overnight_payment_frequency? : @time.Frequency,
  use_indexed_coupons? : Bool,
  rule~ : @time.DateGeneration = @time.Backward,
  averaging_method~ : @core.RateAveraging = @core.Compound,
  telescopic_value_dates~ : Bool = false,
  basis_on_ibor_leg~ : Bool = false,
  ibor_stub_index_selection~ : @coupons_swaps.StubIndexSelection = @coupons_swaps.StubIndexSelection::default_selection(),
) -> OvernightIborBasisSwapRateHelper raise @base.QlError {
  @base.ql_require(base_index is Some(_), "null base overnight index")
  let base_index = base_index.unwrap()
  @base.ql_require(other_index is Some(_), "null other ibor index")
  let other_index = other_index.unwrap()
  @base.ql_require(
    bootstrap_base_curve || ibor_stub_index_selection.empty(),
    "stub index conventions are not supported on the leg whose forecast curve is being bootstrapped",
  )
  let forwarding = new_yield_term_structure_handle()
  let (base_index, other_index) = if bootstrap_base_curve {
    (base_index.clone(forwarding), other_index)
  } else {
    (base_index, other_index.clone(forwarding))
  }
  let nodes = basis_swap_index_nodes(
    base_index, other_index, bootstrap_base_curve, forwarding,
  )
  for index in ibor_stub_index_selection.indices() {
    nodes.push(@observe.Observable::node(index))
  }
  let schedule = {
    tenor: tenor.copy(),
    settlement_days,
    calendar,
    convention,
    end_of_month,
    rule,
  }
  let margin_leg = if basis_on_ibor_leg { 1 } else { 0 }
  let state = BasisSwapHelperState::new(
    basis,
    schedule,
    forwarding,
    discount_handle,
    true,
    margin_leg,
    nodes,
    fn(start, end) raise @base.QlError {
      let ibor_tenor = @indexes.InterestRateIndex::tenor(other_index)
      let overnight_tenor = match overnight_payment_frequency {
        Some(frequency) => @time.Period::from_frequency(frequency)
        None => ibor_tenor
      }
      let overnight_schedule = schedule.build(start, end, overnight_tenor)
      let ibor_schedule = schedule.build(start, end, ibor_tenor)
      (
        basis_swap_overnight_leg(
          overnight_schedule, base_index, payment_lag, averaging_method, telescopic_value_dates,
        ),
        basis_swap_ibor_leg(
          ibor_schedule, other_index, payment_lag, use_indexed_coupons, ibor_stub_index_selection,
        ),
      )
    },
  )
  { state, }
}

///|
/// Bootstraps either overnight projection curve. Both legs share a schedule,
/// with independent averaging conventions. The basis is quoted on the base leg.
pub struct OvernightOvernightBasisSwapRateHelper {
  priv state : BasisSwapHelperState
}

///|
pub fn OvernightOvernightBasisSwapRateHelper::new(
  basis : @quotes.QuoteHandleInput,
  tenor : @time.Period,
  settlement_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  base_index : @indexes.OvernightIndex?,
  other_index : @indexes.OvernightIndex?,
  discount_handle~ : @observe.Handle[&@yield.YieldTermStructure] = new_yield_term_structure_handle(),
  bootstrap_base_curve~ : Bool = false,
  payment_lag~ : Int32 = 0,
  payment_frequency~ : @time.Frequency = @time.Annual,
  base_averaging_method~ : @core.RateAveraging = @core.Compound,
  other_averaging_method~ : @core.RateAveraging = @core.Compound,
  telescopic_value_dates~ : Bool = false,
  rule~ : @time.DateGeneration = @time.Backward,
) -> OvernightOvernightBasisSwapRateHelper raise @base.QlError {
  @base.ql_require(base_index is Some(_), "null base overnight index")
  let base_index = base_index.unwrap()
  @base.ql_require(other_index is Some(_), "null other overnight index")
  let other_index = other_index.unwrap()
  let forwarding = new_yield_term_structure_handle()
  let (base_index, other_index) = if bootstrap_base_curve {
    (base_index.clone(forwarding), other_index)
  } else {
    (base_index, other_index.clone(forwarding))
  }
  let nodes = basis_swap_index_nodes(
    base_index, other_index, bootstrap_base_curve, forwarding,
  )
  let schedule = {
    tenor: tenor.copy(),
    settlement_days,
    calendar,
    convention,
    end_of_month,
    rule,
  }
  let state = BasisSwapHelperState::new(
    basis,
    schedule,
    forwarding,
    discount_handle,
    true,
    0,
    nodes,
    fn(start, end) raise @base.QlError {
      let shared_schedule = schedule.build(
        start,
        end,
        @time.Period::from_frequency(payment_frequency),
      )
      (
        basis_swap_overnight_leg(
          shared_schedule, base_index, payment_lag, base_averaging_method, telescopic_value_dates,
        ),
        basis_swap_overnight_leg(
          shared_schedule, other_index, payment_lag, other_averaging_method, telescopic_value_dates,
        ),
      )
    },
  )
  { state, }
}

///|
pub fn IborIborBasisSwapRateHelper::swap(
  self : IborIborBasisSwapRateHelper,
) -> &@swapbase.Swap raise @base.QlError {
  self.state.underlying_swap()
}

///|
pub fn IborIborBasisSwapRateHelper::impliedQuote(
  self : IborIborBasisSwapRateHelper,
) -> Double raise @base.QlError {
  @bootstrap.BootstrapHelper::implied_quote(self.state)
}

///|
/// Uses a typed visitor as specified by K0001.
pub fn IborIborBasisSwapRateHelper::accept(
  self : IborIborBasisSwapRateHelper,
  visitor : @observe.Visitor[IborIborBasisSwapRateHelper],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for IborIborBasisSwapRateHelper with fn node(self) {
  self.state.base.node
}

///|
pub impl @bootstrap.BootstrapHelper for IborIborBasisSwapRateHelper with fn base(
  self,
) {
  self.state.base
}

///|
pub impl @bootstrap.BootstrapHelper for IborIborBasisSwapRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
// This override is private in C++. The bootstrap trait provides the dispatch.
pub impl @bootstrap.BootstrapHelper for IborIborBasisSwapRateHelper with fn set_term_structure(
  self,
  structure,
) raise {
  self.state.link_curve(structure)
}

///|
pub impl @bootstrap.RelativeDateBootstrapHelper for IborIborBasisSwapRateHelper with fn relative_date_base(
  self,
) {
  self.state.relative
}

///|
pub fn OvernightIborBasisSwapRateHelper::swap(
  self : OvernightIborBasisSwapRateHelper,
) -> &@swapbase.Swap raise @base.QlError {
  self.state.underlying_swap()
}

///|
pub fn OvernightIborBasisSwapRateHelper::impliedQuote(
  self : OvernightIborBasisSwapRateHelper,
) -> Double raise @base.QlError {
  @bootstrap.BootstrapHelper::implied_quote(self.state)
}

///|
/// Uses a typed visitor as specified by K0001.
pub fn OvernightIborBasisSwapRateHelper::accept(
  self : OvernightIborBasisSwapRateHelper,
  visitor : @observe.Visitor[OvernightIborBasisSwapRateHelper],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for OvernightIborBasisSwapRateHelper with fn node(
  self,
) {
  self.state.base.node
}

///|
pub impl @bootstrap.BootstrapHelper for OvernightIborBasisSwapRateHelper with fn base(
  self,
) {
  self.state.base
}

///|
pub impl @bootstrap.BootstrapHelper for OvernightIborBasisSwapRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
// This override is private in C++. The bootstrap trait provides the dispatch.
pub impl @bootstrap.BootstrapHelper for OvernightIborBasisSwapRateHelper with fn set_term_structure(
  self,
  structure,
) raise {
  self.state.link_curve(structure)
}

///|
pub impl @bootstrap.RelativeDateBootstrapHelper for OvernightIborBasisSwapRateHelper with fn relative_date_base(
  self,
) {
  self.state.relative
}

///|
pub fn OvernightOvernightBasisSwapRateHelper::swap(
  self : OvernightOvernightBasisSwapRateHelper,
) -> &@swapbase.Swap raise @base.QlError {
  self.state.underlying_swap()
}

///|
pub fn OvernightOvernightBasisSwapRateHelper::impliedQuote(
  self : OvernightOvernightBasisSwapRateHelper,
) -> Double raise @base.QlError {
  @bootstrap.BootstrapHelper::implied_quote(self.state)
}

///|
/// Uses a typed visitor as specified by K0001.
pub fn OvernightOvernightBasisSwapRateHelper::accept(
  self : OvernightOvernightBasisSwapRateHelper,
  visitor : @observe.Visitor[OvernightOvernightBasisSwapRateHelper],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for OvernightOvernightBasisSwapRateHelper with fn node(
  self,
) {
  self.state.base.node
}

///|
pub impl @bootstrap.BootstrapHelper for OvernightOvernightBasisSwapRateHelper with fn base(
  self,
) {
  self.state.base
}

///|
pub impl @bootstrap.BootstrapHelper for OvernightOvernightBasisSwapRateHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
// This override is private in C++. The bootstrap trait provides the dispatch.
pub impl @bootstrap.BootstrapHelper for OvernightOvernightBasisSwapRateHelper with fn set_term_structure(
  self,
  structure,
) raise {
  self.state.link_curve(structure)
}

///|
pub impl @bootstrap.RelativeDateBootstrapHelper for OvernightOvernightBasisSwapRateHelper with fn relative_date_base(
  self,
) {
  self.state.relative
}
