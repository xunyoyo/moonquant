// Ported from QuantLib v1.44 ql/instruments/bondforward.hpp.
// Ported from QuantLib v1.44 ql/instruments/bondforward.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Allen Kuo
// Copyright (C) 2022 Marcin Rybacki

///|
/// Forward contract on a bond.
pub struct BondForward {
  priv forward : ForwardBase
  priv bond : &@bonds.Bond
}

///|
/// Constructs a bond forward for delivery of the underlying bond.
pub fn BondForward::new(
  value_date : @time.Date,
  maturity_date : @time.Date,
  forward_type : @valuation.Position,
  strike : Double,
  settlement_days : Int32,
  day_counter : @time.DayCounter,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  bond : &@bonds.Bond,
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
  income_discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
) -> BondForward raise @base.QlError {
  let payoff : &@valuation.Payoff = ForwardTypePayoff::new(forward_type, strike)
  let forward = ForwardBase::new(
    day_counter,
    calendar,
    business_day_convention,
    settlement_days,
    payoff,
    value_date,
    maturity_date,
    discount_curve=discount_curve.unwrap_or(empty_bond_forward_yield_handle()),
  )
  let income_curve = income_discount_curve.unwrap_or(
    empty_bond_forward_yield_handle(),
  )
  forward.set_income_discount_curve(income_curve)
  @observe.Node::register_with(
    @valuation.InstrumentBase::node(forward.instrument()),
    @observe.Observable::node(bond),
  )
  { forward, bond, }
}

///|
/// Dirty forward bond price.
pub fn BondForward::forward_price(self : BondForward) -> Double raise {
  Forward::forward_value(self)
}

///|
/// Dirty forward bond price less accrued interest at delivery.
pub fn BondForward::clean_forward_price(self : BondForward) -> Double raise {
  self.forward_price() -
  @bonds.Bond::accrued_amount(
    self.bond,
    date=ForwardBase::maturity_date(self.forward),
  )
}

///|
/// Present value of bond cash flows paid after settlement and before delivery.
pub fn BondForward::spot_income(
  self : BondForward,
  income_discount_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Double raise {
  let settlement = Forward::settlement_date(self)
  let maturity_date = ForwardBase::maturity_date(self.forward)
  let cashflows = self.bond.cashflows()
  let mut income = 0.0
  for cashflow in cashflows {
    if !cashflow.has_occurred(ref_date=settlement, include_ref_date=Some(false)) {
      if cashflow.has_occurred(
          ref_date=maturity_date,
          include_ref_date=Some(false),
        ) {
        let curve = income_discount_curve.get()
        let payment_date = @observe.Event::date(cashflow)
        income += cashflow.amount() *
          @yield.YieldTermStructure::discount(curve, payment_date)
      } else {
        break
      }
    }
  }
  income
}

///|
/// Dirty value of the underlying bond at its settlement date.
pub fn BondForward::spot_value(self : BondForward) -> Double raise {
  self.bond.dirty_price()
}

///|
pub impl Forward for BondForward with fn forward_base(self) {
  self.forward
}

///|
pub impl Forward for BondForward with fn spot_value(self) raise {
  self.spot_value()
}

///|
pub impl Forward for BondForward with fn spot_income(
  self,
  income_discount_curve,
) raise {
  self.spot_income(income_discount_curve)
}

///|
pub impl @observe.Observable for BondForward with fn node(self) {
  @valuation.InstrumentBase::node(self.forward.instrument())
}

///|
pub impl @valuation.Instrument for BondForward with fn base(self) {
  self.forward.instrument()
}

///|
pub impl @valuation.Instrument for BondForward with fn is_expired(self) raise {
  Forward::forward_is_expired(self)
}

///|
pub impl @valuation.Instrument for BondForward with fn perform_calculations(
  self,
) raise {
  let spot_value = self.spot_value()
  let income = self.spot_income(Forward::income_discount_curve(self))
  ForwardBase::calculate(self.forward, spot_value, income)
}

///|
fn empty_bond_forward_yield_handle() -> @observe.Handle[
  &@yield.YieldTermStructure,
] {
  @observe.Handle::new(fn(curve) { @observe.Observable::node(curve) })
}
