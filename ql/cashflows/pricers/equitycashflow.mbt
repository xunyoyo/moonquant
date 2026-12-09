// Ported from QuantLib v1.44 ql/cashflows/equitycashflow.hpp.
// Ported from QuantLib v1.44 ql/cashflows/equitycashflow.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Marcin Rybacki

///|
let equity_cash_flow_slot : Ref[EquityCashFlow?] = Ref(None)

///|
/// Publishes an equity cash flow for cross-package CashFlow dispatch.
pub fn publish_equity_cash_flow(cash_flow : EquityCashFlow) -> Unit {
  equity_cash_flow_slot.val = Some(cash_flow)
}

///|
/// Corresponds to C++ dynamic_pointer_cast<EquityCashFlow> for a cash flow.
pub fn as_equity_cash_flow(cash_flow : &@core.CashFlow) -> EquityCashFlow? {
  equity_cash_flow_slot.val = None
  @core.CashFlow::publish_self(cash_flow)
  let result = equity_cash_flow_slot.val
  equity_cash_flow_slot.val = None
  result
}

///|
/// State shared by equity cash flow pricers. These fields correspond to
/// protected members in the C++ base class, exposed for downstream pricers.
pub struct EquityCashFlowPricerBase {
  node : @observe.Node
  mut index : @indexes.EquityIndex?
  mut base_date : @time.Date
  mut fixing_date : @time.Date
  mut growth_only_payoff : Bool
}

///|
pub fn EquityCashFlowPricerBase::new() -> EquityCashFlowPricerBase {
  {
    node: @observe.Node::new(),
    index: None,
    base_date: @base.null(),
    fixing_date: @base.null(),
    growth_only_payoff: false,
  }
}

///|
/// Sets the C++ protected EquityIndex member.
pub fn EquityCashFlowPricerBase::set_index(
  self : EquityCashFlowPricerBase,
  index : @indexes.EquityIndex?,
) -> Unit {
  self.index = index
}

///|
/// Sets the C++ protected baseDate_ member.
pub fn EquityCashFlowPricerBase::set_base_date(
  self : EquityCashFlowPricerBase,
  date : @time.Date,
) -> Unit {
  self.base_date = date
}

///|
/// Sets the C++ protected fixingDate_ member.
pub fn EquityCashFlowPricerBase::set_fixing_date(
  self : EquityCashFlowPricerBase,
  date : @time.Date,
) -> Unit {
  self.fixing_date = date
}

///|
/// Sets the C++ protected growthOnlyPayoff_ member.
pub fn EquityCashFlowPricerBase::set_growth_only_payoff(
  self : EquityCashFlowPricerBase,
  growth_only : Bool,
) -> Unit {
  self.growth_only_payoff = growth_only
}

///|
/// Sets the fields that are protected in the C++ pricer.
pub fn EquityCashFlowPricerBase::set_cash_flow(
  self : EquityCashFlowPricerBase,
  cash_flow : EquityCashFlow,
) -> Unit {
  self.index = Some(cash_flow.equity_index)
  self.base_date = cash_flow.base_date()
  self.fixing_date = cash_flow.fixing_date()
  self.growth_only_payoff = cash_flow.growth_only()
}

///|
/// Interface for equity cash flow pricers.
pub(open) trait EquityCashFlowPricer: @observe.Observable {
  fn pricer_base(Self) -> EquityCashFlowPricerBase
  fn price(Self) -> Double raise @base.QlError
  fn initialize(Self, EquityCashFlow) -> Unit raise @base.QlError
  fn update(Self) -> Unit = _
}

///|
impl EquityCashFlowPricer with fn update(self) {
  @observe.Observable::node(self).touch()
}

///|
/// Indexed equity cash flow with an optional quanto pricer.
pub struct EquityCashFlow {
  priv indexed_cash_flow : @core.IndexedCashFlow
  priv equity_index : @indexes.EquityIndex
  priv mut pricer : &EquityCashFlowPricer?
}

///|
pub fn EquityCashFlow::new(
  notional : Double,
  index : @indexes.EquityIndex,
  base_date : @time.Date,
  fixing_date : @time.Date,
  payment_date : @time.Date,
  growth_only~ : Bool = true,
) -> EquityCashFlow raise @base.QlError {
  {
    indexed_cash_flow: @core.IndexedCashFlow::new(
      notional,
      index,
      base_date,
      fixing_date,
      payment_date,
      growth_only~,
    ),
    equity_index: index,
    pricer: None,
  }
}

///|
pub fn EquityCashFlow::date(self : EquityCashFlow) -> @time.Date {
  self.indexed_cash_flow.date()
}

///|
pub fn EquityCashFlow::notional(self : EquityCashFlow) -> Double {
  self.indexed_cash_flow.notional()
}

///|
pub fn EquityCashFlow::index(self : EquityCashFlow) -> &@curvebase.Index {
  self.indexed_cash_flow.index()
}

///|
pub fn EquityCashFlow::base_fixing(
  self : EquityCashFlow,
) -> Double raise @base.QlError {
  self.indexed_cash_flow.base_fixing()
}

///|
pub fn EquityCashFlow::index_fixing(
  self : EquityCashFlow,
) -> Double raise @base.QlError {
  self.indexed_cash_flow.index_fixing()
}

///|
pub fn EquityCashFlow::base_date(self : EquityCashFlow) -> @time.Date {
  self.indexed_cash_flow.base_date()
}

///|
pub fn EquityCashFlow::fixing_date(self : EquityCashFlow) -> @time.Date {
  self.indexed_cash_flow.fixing_date()
}

///|
pub fn EquityCashFlow::growth_only(self : EquityCashFlow) -> Bool {
  self.indexed_cash_flow.growth_only()
}

///|
pub fn EquityCashFlow::pricer(self : EquityCashFlow) -> &EquityCashFlowPricer? {
  self.pricer
}

///|
pub fn EquityCashFlow::setPricer(
  self : EquityCashFlow,
  pricer : &EquityCashFlowPricer?,
) -> Unit raise @base.QlError {
  let node = @observe.Observable::node(self)
  let next_node = pricer.map(p => @observe.Observable::node(p))
  if next_node is Some(current) {
    node.register_with(current)
  }
  match self.pricer {
    Some(previous) => {
      let previous_node = @observe.Observable::node(previous)
      if !(next_node is Some(current) && physical_equal(current, previous_node)) {
        ignore(node.unregister_with(previous_node))
      }
    }
    None => ()
  }
  self.pricer = pricer
  @observe.LazyObjectBehavior::update(self)
}

///|
pub fn EquityCashFlow::amount(
  self : EquityCashFlow,
) -> Double raise @base.QlError {
  match self.pricer {
    None => self.indexed_cash_flow.amount()
    Some(pricer) => {
      pricer.initialize(self)
      self.notional() * pricer.price()
    }
  }
}

///|
/// K0001 maps the C++ acyclic visitor to a typed callback.
pub fn EquityCashFlow::accept(
  self : EquityCashFlow,
  visitor : @observe.Visitor[EquityCashFlow],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
/// Indexed cash flow interface for typed visitors. The CashFlow methods
/// dispatch on the original object, including a derived amount override.
pub(open) trait IndexedCashFlowView: @core.CashFlow {
  fn notional(Self) -> Double
  fn index(Self) -> &@curvebase.Index
  fn base_date(Self) -> @time.Date
  fn fixing_date(Self) -> @time.Date
  fn growth_only(Self) -> Bool
  fn base_fixing(Self) -> Double raise @base.QlError
  fn index_fixing(Self) -> Double raise @base.QlError
}

///|
pub impl IndexedCashFlowView for EquityCashFlow with fn notional(self) {
  self.notional()
}

///|
pub impl IndexedCashFlowView for EquityCashFlow with fn index(self) {
  self.index()
}

///|
pub impl IndexedCashFlowView for EquityCashFlow with fn base_date(self) {
  self.base_date()
}

///|
pub impl IndexedCashFlowView for EquityCashFlow with fn fixing_date(self) {
  self.fixing_date()
}

///|
pub impl IndexedCashFlowView for EquityCashFlow with fn growth_only(self) {
  self.growth_only()
}

///|
pub impl IndexedCashFlowView for EquityCashFlow with fn base_fixing(self) raise @base.QlError {
  self.base_fixing()
}

///|
pub impl IndexedCashFlowView for EquityCashFlow with fn index_fixing(self) raise @base.QlError {
  self.index_fixing()
}

///|
pub impl IndexedCashFlowView for @core.IndexedCashFlow with fn notional(self) {
  self.notional()
}

///|
pub impl IndexedCashFlowView for @core.IndexedCashFlow with fn index(self) {
  self.index()
}

///|
pub impl IndexedCashFlowView for @core.IndexedCashFlow with fn base_date(self) {
  self.base_date()
}

///|
pub impl IndexedCashFlowView for @core.IndexedCashFlow with fn fixing_date(self) {
  self.fixing_date()
}

///|
pub impl IndexedCashFlowView for @core.IndexedCashFlow with fn growth_only(self) {
  self.growth_only()
}

///|
pub impl IndexedCashFlowView for @core.IndexedCashFlow with fn base_fixing(self) raise @base.QlError {
  self.base_fixing()
}

///|
pub impl IndexedCashFlowView for @core.IndexedCashFlow with fn index_fixing(
  self,
) raise @base.QlError {
  self.index_fixing()
}

///|
/// Dispatches the IndexedCashFlow visitor fallback on the equity cash flow.
pub fn EquityCashFlow::accept_indexed_cash_flow(
  self : EquityCashFlow,
  visitor : @observe.Visitor[&IndexedCashFlowView],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for EquityCashFlow with fn node(self) {
  @observe.Observable::node(self.indexed_cash_flow)
}

///|
pub impl @observe.Event for EquityCashFlow with fn date(self) {
  self.date()
}

///|
pub impl @observe.Event for EquityCashFlow with fn has_occurred(
  self,
  ref_date~ : @time.Date = @base.null(),
  include_ref_date~ : Bool? = None,
) raise @base.QlError {
  @core.CashFlow::has_occurred(self, ref_date~, include_ref_date~)
}

///|
pub impl @observe.LazyObjectBehavior for EquityCashFlow with fn base(self) {
  @observe.LazyObjectBehavior::base(self.indexed_cash_flow)
}

///|
pub impl @observe.LazyObjectBehavior for EquityCashFlow with fn perform_calculations(
  self,
) raise {
  @observe.LazyObjectBehavior::perform_calculations(self.indexed_cash_flow)
}

///|
pub impl @core.CashFlow for EquityCashFlow with fn cashflow_base(self) {
  @core.CashFlow::cashflow_base(self.indexed_cash_flow)
}

///|
pub impl @core.CashFlow for EquityCashFlow with fn amount(self) raise @base.QlError {
  self.amount()
}

///|
pub impl @core.CashFlow for EquityCashFlow with fn perform_calculations(self) raise {
  @core.CashFlow::perform_calculations(self.indexed_cash_flow)
}

///|
pub impl @core.CashFlow for EquityCashFlow with fn publish_self(self) {
  publish_equity_cash_flow(self)
}

///|
pub fn setCouponPricer(
  leg : @core.Leg,
  pricer : &EquityCashFlowPricer?,
) -> Unit raise @base.QlError {
  for cash_flow in leg {
    match as_equity_cash_flow(cash_flow) {
      Some(equity_cash_flow) => equity_cash_flow.setPricer(pricer)
      None => ()
    }
  }
}

///|
pub struct EquityQuantoCashFlowPricer {
  base : EquityCashFlowPricerBase
  quanto_currency_term_structure : @observe.Handle[&@yield.YieldTermStructure]
  equity_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure]
  fx_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure]
  correlation : @observe.Handle[&@quotes.Quote]
}

///|
pub fn EquityQuantoCashFlowPricer::new(
  quanto_currency_term_structure : @observe.Handle[&@yield.YieldTermStructure],
  equity_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  fx_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  correlation : @observe.Handle[&@quotes.Quote],
) -> EquityQuantoCashFlowPricer raise @base.QlError {
  let base = EquityCashFlowPricerBase::new()
  base.node.register_with(
    @observe.Observable::node(quanto_currency_term_structure),
  )
  base.node.register_with(@observe.Observable::node(equity_volatility))
  base.node.register_with(@observe.Observable::node(fx_volatility))
  base.node.register_with(@observe.Observable::node(correlation))
  {
    base,
    quanto_currency_term_structure,
    equity_volatility,
    fx_volatility,
    correlation,
  }
}

///|
pub impl @observe.Observable for EquityQuantoCashFlowPricer with fn node(self) {
  self.base.node
}

///|
pub impl EquityCashFlowPricer for EquityQuantoCashFlowPricer with fn pricer_base(
  self,
) {
  self.base
}

///|
pub impl EquityCashFlowPricer for EquityQuantoCashFlowPricer with fn initialize(
  self,
  cash_flow,
) raise @base.QlError {
  self.base.set_cash_flow(cash_flow)
  @base.ql_require(
    self.base.fixing_date >= self.base.base_date,
    "Fixing date cannot fall before base date.",
  )
  @base.ql_require(
    !self.quanto_currency_term_structure.empty(),
    "Quanto currency term structure handle cannot be empty.",
  )
  @base.ql_require(
    !self.equity_volatility.empty(),
    "Equity volatility term structure handle cannot be empty.",
  )
  @base.ql_require(
    !self.fx_volatility.empty(),
    "FX volatility term structure handle cannot be empty.",
  )
  @base.ql_require(
    !self.correlation.empty(),
    "Correlation handle cannot be empty.",
  )
  let quanto_reference = @curvebase.TermStructure::reference_date(
    self.quanto_currency_term_structure.get(),
  )
  let equity_vol_reference = @curvebase.TermStructure::reference_date(
    self.equity_volatility.get(),
  )
  @base.ql_require(
    quanto_reference == equity_vol_reference &&
    equity_vol_reference ==
    @curvebase.TermStructure::reference_date(self.fx_volatility.get()),
    "Quanto currency term structure, equity and FX volatility need to have the same reference date.",
  )
}

///|
pub impl EquityCashFlowPricer for EquityQuantoCashFlowPricer with fn price(self) raise @base.QlError {
  let index = match self.base.index {
    Some(value) => value
    None => @base.ql_fail("Equity index required.")
  }
  let strike = index.fixing(self.base.fixing_date)
  let dividend_handle = configure_dividend_handle(index.equity_dividend_curve())
  let quanto_term_structure : &@yield.YieldTermStructure = @quanto.QuantoTermStructure::new(
    dividend_handle,
    self.quanto_currency_term_structure,
    forwarding_curve_handle(index.equity_interest_rate_curve()),
    self.equity_volatility,
    strike,
    self.fx_volatility,
    1.0,
    self.correlation.get().value(),
  )
  let quanto_term_structure_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  quanto_term_structure_handle.link_to(Some(quanto_term_structure))
  let quanto_index = index.clone(
    self.quanto_currency_term_structure,
    quanto_term_structure_handle,
    index.spot(),
  )
  let initial = quanto_index.fixing(self.base.base_date)
  let current = quanto_index.fixing(self.base.fixing_date)
  if self.base.growth_only_payoff {
    current / initial - 1.0
  } else {
    current / initial
  }
}

///|
fn configure_dividend_handle(
  dividend_handle : @indexes.ForwardingTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  if dividend_handle.empty() {
    let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
    let zero_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days_rate(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      0.0,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    handle.link_to(Some(zero_curve))
    handle
  } else {
    forwarding_curve_handle(dividend_handle)
  }
}

///|
fn forwarding_curve_handle(
  curve_link : @indexes.ForwardingTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  if !curve_link.empty() {
    handle.link_to(Some(curve_link.get()))
  }
  handle
}
