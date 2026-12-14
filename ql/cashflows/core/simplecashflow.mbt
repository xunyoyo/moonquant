// Ported from QuantLib v1.44 ql/cashflows/simplecashflow.hpp.
// Ported from QuantLib v1.44 ql/cashflows/simplecashflow.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2010 StatPro Italia srl

///|
/// A predetermined cash flow paid at a given date.
pub struct SimpleCashFlow {
  cashflow : CashFlowBase
  amount_ : Double
  date_ : @time.Date
}

///|
pub fn SimpleCashFlow::new(
  amount : Double,
  date : @time.Date,
) -> SimpleCashFlow raise @base.QlError {
  @base.ql_require(date != @base.null(), "null date SimpleCashFlow")
  @base.ql_require(amount != @base.null(), "null amount SimpleCashFlow")
  { cashflow: CashFlowBase::new(), amount_: amount, date_: date, }
}

///|
pub fn SimpleCashFlow::amount(self : SimpleCashFlow) -> Double {
  self.amount_
}

///|
pub fn SimpleCashFlow::date(self : SimpleCashFlow) -> @time.Date {
  self.date_
}

///|
/// K0001 uses a typed visitor. CashFlow::accept selects the base visitor.
pub fn SimpleCashFlow::accept(
  self : SimpleCashFlow,
  visitor : @observe.Visitor[SimpleCashFlow],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for SimpleCashFlow with fn node(self) {
  self.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for SimpleCashFlow with fn date(self) {
  self.date_
}

///|
pub impl @observe.LazyObjectBehavior for SimpleCashFlow with fn base(self) {
  self.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for SimpleCashFlow with fn perform_calculations(
  _self,
) raise {

}

///|
pub impl CashFlow for SimpleCashFlow with fn cashflow_base(self) {
  self.cashflow
}

///|
pub impl CashFlow for SimpleCashFlow with fn amount(self) {
  self.amount_
}

///|
let simple_cash_flow_slot : Ref[SimpleCashFlow?] = Ref(None)

///|
pub fn as_simple_cash_flow(cashflow : &CashFlow) -> SimpleCashFlow? {
  simple_cash_flow_slot.val = None
  CashFlow::publish_self(cashflow)
  let result = simple_cash_flow_slot.val
  simple_cash_flow_slot.val = None
  result
}

///|
pub impl CashFlow for SimpleCashFlow with fn publish_self(self) {
  simple_cash_flow_slot.val = Some(self)
}

///|
pub struct Redemption {
  cashflow : CashFlowBase
  amount_ : Double
  date_ : @time.Date
}

///|
pub fn Redemption::new(
  amount : Double,
  date : @time.Date,
) -> Redemption raise @base.QlError {
  @base.ql_require(date != @base.null(), "null date SimpleCashFlow")
  @base.ql_require(amount != @base.null(), "null amount SimpleCashFlow")
  { cashflow: CashFlowBase::new(), amount_: amount, date_: date, }
}

///|
pub impl @observe.Observable for Redemption with fn node(self) {
  self.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for Redemption with fn date(self) {
  self.date_
}

///|
pub fn Redemption::date(self : Redemption) -> @time.Date {
  self.date_
}

///|
pub fn Redemption::amount(self : Redemption) -> Double {
  self.amount_
}

///|
pub fn Redemption::accept(
  self : Redemption,
  visitor : @observe.Visitor[Redemption],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
/// Explicitly dispatches through the SimpleCashFlow visitor level.
pub fn Redemption::accept_simple_cash_flow(
  self : Redemption,
  visitor : @observe.Visitor[SimpleCashFlow],
) -> Unit raise {
  let simple = SimpleCashFlow::{
    cashflow: self.cashflow,
    amount_: self.amount_,
    date_: self.date_,
  }
  (visitor.visit)(simple)
}

///|
pub impl @observe.LazyObjectBehavior for Redemption with fn base(self) {
  self.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for Redemption with fn perform_calculations(
  _self,
) raise {

}

///|
pub impl CashFlow for Redemption with fn cashflow_base(self) {
  self.cashflow
}

///|
pub impl CashFlow for Redemption with fn amount(self) {
  self.amount_
}

///|
pub impl CashFlow for Redemption with fn publish_self(self) {
  simple_cash_flow_slot.val = Some({
    cashflow: self.cashflow,
    amount_: self.amount_,
    date_: self.date_,
  })
}

///|
pub struct AmortizingPayment {
  cashflow : CashFlowBase
  amount_ : Double
  date_ : @time.Date
}

///|
pub fn AmortizingPayment::new(
  amount : Double,
  date : @time.Date,
) -> AmortizingPayment raise @base.QlError {
  @base.ql_require(date != @base.null(), "null date SimpleCashFlow")
  @base.ql_require(amount != @base.null(), "null amount SimpleCashFlow")
  { cashflow: CashFlowBase::new(), amount_: amount, date_: date, }
}

///|
pub impl @observe.Observable for AmortizingPayment with fn node(self) {
  self.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for AmortizingPayment with fn date(self) {
  self.date_
}

///|
pub fn AmortizingPayment::date(self : AmortizingPayment) -> @time.Date {
  self.date_
}

///|
pub fn AmortizingPayment::amount(self : AmortizingPayment) -> Double {
  self.amount_
}

///|
pub fn AmortizingPayment::accept(
  self : AmortizingPayment,
  visitor : @observe.Visitor[AmortizingPayment],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
/// Explicitly dispatches through the SimpleCashFlow visitor level.
pub fn AmortizingPayment::accept_simple_cash_flow(
  self : AmortizingPayment,
  visitor : @observe.Visitor[SimpleCashFlow],
) -> Unit raise {
  let simple = SimpleCashFlow::{
    cashflow: self.cashflow,
    amount_: self.amount_,
    date_: self.date_,
  }
  (visitor.visit)(simple)
}

///|
pub impl @observe.LazyObjectBehavior for AmortizingPayment with fn base(self) {
  self.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for AmortizingPayment with fn perform_calculations(
  _self,
) raise {

}

///|
pub impl CashFlow for AmortizingPayment with fn cashflow_base(self) {
  self.cashflow
}

///|
pub impl CashFlow for AmortizingPayment with fn amount(self) {
  self.amount_
}

///|
pub impl CashFlow for AmortizingPayment with fn publish_self(self) {
  simple_cash_flow_slot.val = Some({
    cashflow: self.cashflow,
    amount_: self.amount_,
    date_: self.date_,
  })
}
