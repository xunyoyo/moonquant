// Ported from QuantLib v1.44 ql/cashflows/zeroinflationcashflow.hpp.
// Ported from QuantLib v1.44 ql/cashflows/zeroinflationcashflow.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Ralf Konrad Eckel

///|
let zero_inflation_cash_flow_slot : Ref[ZeroInflationCashFlow?] = Ref(None)

///|
fn publish_zero_inflation_cash_flow(cashflow : ZeroInflationCashFlow) -> Unit {
  zero_inflation_cash_flow_slot.val = Some(cashflow)
}

///|
/// Recovers a zero inflation cash flow from a cash-flow trait object.
pub fn as_zero_inflation_cash_flow(
  cashflow : &@core.CashFlow,
) -> ZeroInflationCashFlow? {
  zero_inflation_cash_flow_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let result = zero_inflation_cash_flow_slot.val
  zero_inflation_cash_flow_slot.val = None
  result
}

///|
/// Cash flow whose amount depends on a zero inflation index ratio.
pub struct ZeroInflationCashFlow {
  priv indexed_cash_flow : @core.IndexedCashFlow
  priv zero_inflation_index_ : @inflation_index.ZeroInflationIndex
  priv interpolation_ : @inflation_index.InterpolationType
}

///|
priv struct ZeroInflationCashFlowOverrides {
  zero_inflation_index : @inflation_index.ZeroInflationIndex
  interpolation : @inflation_index.InterpolationType
  start_date : @time.Date
  end_date : @time.Date
  observation_lag : @time.Period
}

///|
impl @core.IndexedCashFlowOverrides for ZeroInflationCashFlowOverrides with fn base_fixing(
  self,
  _flow,
) raise @base.QlError {
  @inflation_index.CPI::lagged_fixing(
    self.zero_inflation_index,
    self.start_date,
    self.observation_lag,
    self.interpolation,
  )
}

///|
impl @core.IndexedCashFlowOverrides for ZeroInflationCashFlowOverrides with fn index_fixing(
  self,
  _flow,
) raise @base.QlError {
  @inflation_index.CPI::lagged_fixing(
    self.zero_inflation_index,
    self.end_date,
    self.observation_lag,
    self.interpolation,
  )
}

///|
pub fn ZeroInflationCashFlow::new(
  notional : Double,
  index : @inflation_index.ZeroInflationIndex,
  observation_interpolation : @inflation_index.InterpolationType,
  start_date : @time.Date,
  end_date : @time.Date,
  observation_lag : @time.Period,
  payment_date : @time.Date,
  growth_only~ : Bool = false,
) -> ZeroInflationCashFlow raise @base.QlError {
  let overrides = ZeroInflationCashFlowOverrides::{
    zero_inflation_index: index,
    interpolation: observation_interpolation,
    start_date,
    end_date,
    observation_lag: observation_lag.copy(),
  }
  let indexed_cash_flow = @core.IndexedCashFlow::new(
    notional,
    index,
    start_date.sub_period(observation_lag),
    end_date.sub_period(observation_lag),
    payment_date,
    growth_only~,
    overrides~,
  )
  {
    indexed_cash_flow,
    zero_inflation_index_: index,
    interpolation_: observation_interpolation,
  }
}

///|
pub fn ZeroInflationCashFlow::zero_inflation_index(
  self : ZeroInflationCashFlow,
) -> @inflation_index.ZeroInflationIndex {
  self.zero_inflation_index_
}

///|
pub fn ZeroInflationCashFlow::observation_interpolation(
  self : ZeroInflationCashFlow,
) -> @inflation_index.InterpolationType {
  self.interpolation_
}

///|
/// Returns the C++ IndexedCashFlow base view. Its fixing callbacks preserve
/// this zero-inflation flow's lag and interpolation behavior.
pub fn ZeroInflationCashFlow::indexed_cash_flow(
  self : ZeroInflationCashFlow,
) -> @core.IndexedCashFlow {
  self.indexed_cash_flow
}

///|
pub fn ZeroInflationCashFlow::date(self : ZeroInflationCashFlow) -> @time.Date {
  self.indexed_cash_flow.date()
}

///|
pub fn ZeroInflationCashFlow::notional(self : ZeroInflationCashFlow) -> Double {
  self.indexed_cash_flow.notional()
}

///|
pub fn ZeroInflationCashFlow::base_date(
  self : ZeroInflationCashFlow,
) -> @time.Date {
  self.indexed_cash_flow.base_date()
}

///|
pub fn ZeroInflationCashFlow::fixing_date(
  self : ZeroInflationCashFlow,
) -> @time.Date {
  self.indexed_cash_flow.fixing_date()
}

///|
pub fn ZeroInflationCashFlow::index(
  self : ZeroInflationCashFlow,
) -> &@curvebase.Index {
  self.indexed_cash_flow.index()
}

///|
pub fn ZeroInflationCashFlow::growth_only(self : ZeroInflationCashFlow) -> Bool {
  self.indexed_cash_flow.growth_only()
}

///|
pub fn ZeroInflationCashFlow::accept(
  self : ZeroInflationCashFlow,
  visitor : @observe.Visitor[ZeroInflationCashFlow],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
/// Dispatches the IndexedCashFlow visitor fallback from the C++ accept method.
pub fn ZeroInflationCashFlow::accept_indexed_cash_flow(
  self : ZeroInflationCashFlow,
  visitor : @observe.Visitor[@core.IndexedCashFlow],
) -> Unit raise {
  self.indexed_cash_flow.accept(visitor)
}

///|
pub fn ZeroInflationCashFlow::base_fixing(
  self : ZeroInflationCashFlow,
) -> Double raise @base.QlError {
  self.indexed_cash_flow.base_fixing()
}

///|
pub fn ZeroInflationCashFlow::index_fixing(
  self : ZeroInflationCashFlow,
) -> Double raise @base.QlError {
  self.indexed_cash_flow.index_fixing()
}

///|
pub impl @observe.Observable for ZeroInflationCashFlow with fn node(self) {
  @observe.Observable::node(self.indexed_cash_flow)
}

///|
pub impl @observe.Event for ZeroInflationCashFlow with fn date(self) {
  @observe.Event::date(self.indexed_cash_flow)
}

///|
pub impl @observe.Event for ZeroInflationCashFlow with fn has_occurred(
  self,
  ref_date~ : @time.Date = @base.null(),
  include_ref_date~ : Bool? = None,
) raise @base.QlError {
  @core.CashFlow::has_occurred(self, ref_date~, include_ref_date~)
}

///|
pub impl @observe.LazyObjectBehavior for ZeroInflationCashFlow with fn base(
  self,
) {
  @observe.LazyObjectBehavior::base(self.indexed_cash_flow)
}

///|
pub impl @observe.LazyObjectBehavior for ZeroInflationCashFlow with fn perform_calculations(
  self,
) raise {
  @core.CashFlow::perform_calculations(self.indexed_cash_flow)
}

///|
pub impl @core.CashFlow for ZeroInflationCashFlow with fn cashflow_base(self) {
  @core.CashFlow::cashflow_base(self.indexed_cash_flow)
}

///|
pub impl @core.CashFlow for ZeroInflationCashFlow with fn publish_self(self) {
  publish_zero_inflation_cash_flow(self)
}

///|
pub impl @core.CashFlow for ZeroInflationCashFlow with fn amount(self) raise @base.QlError {
  @core.CashFlow::amount(self.indexed_cash_flow)
}

///|
pub impl @core.CashFlow for ZeroInflationCashFlow with fn perform_calculations(
  self,
) raise {
  @core.CashFlow::perform_calculations(self.indexed_cash_flow)
}
