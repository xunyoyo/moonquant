// Ported from QuantLib v1.44 ql/cashflows/dividend.hpp.
// Ported from QuantLib v1.44 ql/cashflows/dividend.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Joseph Wang
// Copyright (C) 2006 StatPro Italia srl

///|
/// Cash flow paid on a dividend date.
pub(open) trait Dividend: CashFlow {
  fn date(Self) -> @time.Date
  fn amount_for(Self, Double) -> Double
  fn accept_dividend(Self, @observe.Visitor[&Dividend]) -> Unit raise = _
}

///|
/// K0001 uses a typed visitor. CashFlow::accept selects the base visitor.
impl Dividend with fn accept_dividend(self, visitor) raise {
  (visitor.visit)(self)
}

///|
pub struct FixedDividend {
  cashflow : CashFlowBase
  amount_ : Double
  date_ : @time.Date
}

///|
pub fn FixedDividend::new(amount : Double, date : @time.Date) -> FixedDividend {
  { cashflow: CashFlowBase::new(), amount_: amount, date_: date, }
}

///|
pub fn FixedDividend::amount(self : FixedDividend) -> Double {
  self.amount_
}

///|
pub fn FixedDividend::date(self : FixedDividend) -> @time.Date {
  self.date_
}

///|
pub fn FixedDividend::accept(
  self : FixedDividend,
  visitor : @observe.Visitor[&Dividend],
) -> Unit raise {
  Dividend::accept_dividend(self, visitor)
}

///|
pub fn FixedDividend::amount_for(
  self : FixedDividend,
  _underlying : Double,
) -> Double {
  self.amount_
}

///|
pub impl @observe.Observable for FixedDividend with fn node(self) {
  self.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for FixedDividend with fn date(self) {
  self.date_
}

///|
pub impl @observe.LazyObjectBehavior for FixedDividend with fn base(self) {
  self.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for FixedDividend with fn perform_calculations(
  _self,
) raise {

}

///|
pub impl CashFlow for FixedDividend with fn cashflow_base(self) {
  self.cashflow
}

///|
pub impl CashFlow for FixedDividend with fn amount(self) {
  self.amount_
}

///|
pub impl Dividend for FixedDividend with fn date(self) {
  self.date_
}

///|
pub impl Dividend for FixedDividend with fn amount_for(self, underlying) {
  self.amount_for(underlying)
}

///|
pub struct FractionalDividend {
  cashflow : CashFlowBase
  rate_ : Double
  nominal_ : Double
  date_ : @time.Date
}

///|
pub fn FractionalDividend::new(
  rate : Double,
  date : @time.Date,
) -> FractionalDividend {
  {
    cashflow: CashFlowBase::new(),
    rate_: rate,
    nominal_: @base.null(),
    date_: date,
  }
}

///|
pub fn FractionalDividend::with_nominal(
  rate : Double,
  nominal : Double,
  date : @time.Date,
) -> FractionalDividend {
  {
    cashflow: CashFlowBase::new(),
    rate_: rate,
    nominal_: nominal,
    date_: date,
  }
}

///|
pub fn FractionalDividend::amount(
  self : FractionalDividend,
) -> Double raise @base.QlError {
  @base.ql_require(self.nominal_ != @base.null(), "no nominal given")
  self.rate_ * self.nominal_
}

///|
pub fn FractionalDividend::date(self : FractionalDividend) -> @time.Date {
  self.date_
}

///|
pub fn FractionalDividend::accept(
  self : FractionalDividend,
  visitor : @observe.Visitor[&Dividend],
) -> Unit raise {
  Dividend::accept_dividend(self, visitor)
}

///|
pub fn FractionalDividend::amount_for(
  self : FractionalDividend,
  underlying : Double,
) -> Double {
  self.rate_ * underlying
}

///|
pub fn FractionalDividend::rate(self : FractionalDividend) -> Double {
  self.rate_
}

///|
pub fn FractionalDividend::nominal(self : FractionalDividend) -> Double {
  self.nominal_
}

///|
pub impl @observe.Observable for FractionalDividend with fn node(self) {
  self.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for FractionalDividend with fn date(self) {
  self.date_
}

///|
pub impl @observe.LazyObjectBehavior for FractionalDividend with fn base(self) {
  self.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for FractionalDividend with fn perform_calculations(
  _self,
) raise {

}

///|
pub impl CashFlow for FractionalDividend with fn cashflow_base(self) {
  self.cashflow
}

///|
pub impl CashFlow for FractionalDividend with fn amount(self) raise @base.QlError {
  self.amount()
}

///|
pub impl Dividend for FractionalDividend with fn date(self) {
  self.date_
}

///|
pub impl Dividend for FractionalDividend with fn amount_for(self, underlying) {
  self.amount_for(underlying)
}

///|
/// Builds fixed-dividend cash flows in input order.
pub fn dividend_vector(
  dividend_dates : ArrayView[@time.Date],
  dividends : ArrayView[Double],
) -> Array[&Dividend] raise @base.QlError {
  @base.ql_require(
    dividend_dates.length() == dividends.length(),
    "size mismatch between dividend dates and amounts",
  )
  let items : Array[&Dividend] = []
  for i in 0..<dividend_dates.length() {
    let dividend = FixedDividend::new(dividends[i], dividend_dates[i])
    items.push(dividend)
  }
  items
}
