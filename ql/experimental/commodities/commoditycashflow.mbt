// Ported from QuantLib v1.44 ql/experimental/commodities/commoditycashflow.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/commoditycashflow.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
pub struct CommodityCashFlow {
  cashflow : @core.CashFlowBase
  date_ : @time.Date
  priv discounted_amount : @money.Money
  priv undiscounted_amount : @money.Money
  priv discounted_payment_amount : @money.Money
  priv undiscounted_payment_amount : @money.Money
  discount_factor : Double
  payment_discount_factor : Double
  finalized_ : Bool
}

///|
pub type CommodityCashFlows = @sorted_map.SortedMap[
  @time.Date,
  CommodityCashFlow,
]

///|
pub fn format_commodity_cash_flows(cash_flows : CommodityCashFlows) -> String {
  if cash_flows.is_empty() {
    return "no cashflows\n"
  }
  let out = StringBuilder::StringBuilder()
  out.write_string("cashflows\n")
  let mut total_discounted = 0.0
  let mut total_undiscounted = 0.0
  // QuantLib leaves the currency code empty in this report.
  for date, cash_flow in cash_flows.iter2() {
    let discounted = cash_flow.discounted_amount.value()
    let undiscounted = cash_flow.undiscounted_amount.value()
    total_discounted += discounted
    total_undiscounted += undiscounted
    out.write_string("\{@time.iso_date(date)} ")
    out.write_string(format_commodity_amount(discounted, 16))
    out.write_char(' ')
    out.write_string(format_commodity_amount(undiscounted, 16))
    out.write_string(" \n")
  }
  out.write_string("total      ")
  out.write_string(format_commodity_amount(total_discounted, 16))
  out.write_char(' ')
  out.write_string(format_commodity_amount(total_undiscounted, 16))
  out.write_string(" \n")
  out.to_string()
}

///|
pub fn CommodityCashFlow::new(
  date : @time.Date,
  discounted_amount : @money.Money,
  undiscounted_amount : @money.Money,
  discounted_payment_amount : @money.Money,
  undiscounted_payment_amount : @money.Money,
  discount_factor : Double,
  payment_discount_factor : Double,
  finalized : Bool,
) -> CommodityCashFlow {
  {
    cashflow: @core.CashFlowBase::new(),
    date_: date,
    discounted_amount: copy_commodity_money(discounted_amount),
    undiscounted_amount: copy_commodity_money(undiscounted_amount),
    discounted_payment_amount: copy_commodity_money(discounted_payment_amount),
    undiscounted_payment_amount: copy_commodity_money(
      undiscounted_payment_amount,
    ),
    discount_factor,
    payment_discount_factor,
    finalized_: finalized,
  }
}

///|
pub fn CommodityCashFlow::date(self : CommodityCashFlow) -> @time.Date {
  self.date_
}

///|
pub fn CommodityCashFlow::amount(self : CommodityCashFlow) -> Double {
  self.discounted_amount.value()
}

///|
pub fn CommodityCashFlow::currency(
  self : CommodityCashFlow,
) -> @currency.Currency {
  self.discounted_amount.currency()
}

///|
pub fn CommodityCashFlow::discounted_amount(
  self : CommodityCashFlow,
) -> @money.Money {
  copy_commodity_money(self.discounted_amount)
}

///|
pub fn CommodityCashFlow::undiscounted_amount(
  self : CommodityCashFlow,
) -> @money.Money {
  copy_commodity_money(self.undiscounted_amount)
}

///|
pub fn CommodityCashFlow::discounted_payment_amount(
  self : CommodityCashFlow,
) -> @money.Money {
  copy_commodity_money(self.discounted_payment_amount)
}

///|
pub fn CommodityCashFlow::undiscounted_payment_amount(
  self : CommodityCashFlow,
) -> @money.Money {
  copy_commodity_money(self.undiscounted_payment_amount)
}

///|
pub fn CommodityCashFlow::discount_factor(self : CommodityCashFlow) -> Double {
  self.discount_factor
}

///|
pub fn CommodityCashFlow::payment_discount_factor(
  self : CommodityCashFlow,
) -> Double {
  self.payment_discount_factor
}

///|
pub fn CommodityCashFlow::finalized(self : CommodityCashFlow) -> Bool {
  self.finalized_
}

///|
/// Typed visitors implement QuantLib's `Visitor<CommodityCashFlow>` dispatch.
pub fn CommodityCashFlow::accept(
  self : CommodityCashFlow,
  visitor : @observe.Visitor[CommodityCashFlow],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for CommodityCashFlow with fn node(self) {
  self.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for CommodityCashFlow with fn date(self) {
  self.date_
}

///|
pub impl @observe.LazyObjectBehavior for CommodityCashFlow with fn base(self) {
  self.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for CommodityCashFlow with fn perform_calculations(
  _self,
) raise {

}

///|
pub impl @core.CashFlow for CommodityCashFlow with fn cashflow_base(self) {
  self.cashflow
}

///|
pub impl @core.CashFlow for CommodityCashFlow with fn amount(self) {
  self.discounted_amount.value()
}
