// Ported from QuantLib v1.44 ql/cashflows/indexedcashflow.hpp.
// Ported from QuantLib v1.44 ql/cashflows/indexedcashflow.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
/// Cash flow whose amount depends on an index ratio.
pub struct IndexedCashFlow {
  cashflow : CashFlowBase
  mut amount_ : Double
  notional_ : Double
  index_ : &@curvebase.Index
  base_date : @time.Date
  fixing_date_ : @time.Date
  payment_date : @time.Date
  growth_only : Bool
  overrides : &IndexedCashFlowOverrides?
}

///|
/// Optional overrides for IndexedCashFlow's C++ virtual inspectors. Supplying
/// this trait object preserves virtual dispatch when calculating an amount.
pub(open) trait IndexedCashFlowOverrides {
  fn notional(Self, IndexedCashFlow) -> Double = _
  fn base_date(Self, IndexedCashFlow) -> @time.Date = _
  fn base_fixing(Self, IndexedCashFlow) -> Double raise @base.QlError = _
  fn index_fixing(Self, IndexedCashFlow) -> Double raise @base.QlError = _
}

///|
impl IndexedCashFlowOverrides with fn notional(_self, flow) {
  flow.notional_
}

///|
impl IndexedCashFlowOverrides with fn base_date(_self, flow) {
  flow.base_date
}

///|
impl IndexedCashFlowOverrides with fn base_fixing(_self, flow) raise @base.QlError {
  flow.index_.fixing(flow.base_date())
}

///|
impl IndexedCashFlowOverrides with fn index_fixing(_self, flow) raise @base.QlError {
  flow.index_.fixing(flow.fixing_date_)
}

///|
pub fn IndexedCashFlow::new(
  notional : Double,
  index : &@curvebase.Index,
  base_date : @time.Date,
  fixing_date : @time.Date,
  payment_date : @time.Date,
  growth_only~ : Bool = false,
  overrides? : &IndexedCashFlowOverrides,
) -> IndexedCashFlow raise @base.QlError {
  let cashflow = CashFlowBase::new()
  cashflow.lazy_base.node().register_with(@observe.Observable::node(index))
  {
    cashflow,
    amount_: @base.null(),
    notional_: notional,
    index_: index,
    base_date,
    fixing_date_: fixing_date,
    payment_date,
    growth_only,
    overrides,
  }
}

///|
pub fn IndexedCashFlow::date(self : IndexedCashFlow) -> @time.Date {
  self.payment_date
}

///|
/// K0001 uses a typed visitor. CashFlow::accept selects the base visitor.
pub fn IndexedCashFlow::accept(
  self : IndexedCashFlow,
  visitor : @observe.Visitor[IndexedCashFlow],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub fn IndexedCashFlow::notional(self : IndexedCashFlow) -> Double {
  match self.overrides {
    Some(overrides) => overrides.notional(self)
    None => self.notional_
  }
}

///|
pub fn IndexedCashFlow::base_date(self : IndexedCashFlow) -> @time.Date {
  match self.overrides {
    Some(overrides) => overrides.base_date(self)
    None => self.base_date
  }
}

///|
pub fn IndexedCashFlow::fixing_date(self : IndexedCashFlow) -> @time.Date {
  self.fixing_date_
}

///|
pub fn IndexedCashFlow::index(self : IndexedCashFlow) -> &@curvebase.Index {
  self.index_
}

///|
pub fn IndexedCashFlow::growth_only(self : IndexedCashFlow) -> Bool {
  self.growth_only
}

///|
pub fn IndexedCashFlow::base_fixing(
  self : IndexedCashFlow,
) -> Double raise @base.QlError {
  match self.overrides {
    Some(overrides) => overrides.base_fixing(self)
    None => self.index_.fixing(self.base_date)
  }
}

///|
pub fn IndexedCashFlow::index_fixing(
  self : IndexedCashFlow,
) -> Double raise @base.QlError {
  match self.overrides {
    Some(overrides) => overrides.index_fixing(self)
    None => self.index_.fixing(self.fixing_date_)
  }
}

///|
pub fn IndexedCashFlow::amount(
  self : IndexedCashFlow,
) -> Double raise @base.QlError {
  self.cashflow.lazy_base.calculate(() => self.calculate_amount()) catch {
    @base.QlError::_ as ql_error => raise ql_error
    error => @base.ql_fail(error.to_string())
  }
  self.amount_
}

///|
pub impl @observe.Observable for IndexedCashFlow with fn node(self) {
  self.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for IndexedCashFlow with fn date(self) {
  self.payment_date
}

///|
pub impl @observe.LazyObjectBehavior for IndexedCashFlow with fn base(self) {
  self.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for IndexedCashFlow with fn perform_calculations(
  self,
) raise {
  self.calculate_amount()
}

///|
pub impl CashFlow for IndexedCashFlow with fn cashflow_base(self) {
  self.cashflow
}

///|
pub impl CashFlow for IndexedCashFlow with fn amount(self) raise @base.QlError {
  self.amount()
}

///|
pub impl CashFlow for IndexedCashFlow with fn perform_calculations(self) raise {
  self.calculate_amount()
}

///|
fn IndexedCashFlow::calculate_amount(
  self : IndexedCashFlow,
) -> Unit raise @base.QlError {
  let initial = self.base_fixing()
  let current = self.index_fixing()
  self.amount_ = if self.growth_only {
    self.notional() * (current / initial - 1.0)
  } else {
    self.notional() * (current / initial)
  }
}
