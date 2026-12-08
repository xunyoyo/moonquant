// Ported from QuantLib v1.44 ql/cashflow.hpp.
// Ported from QuantLib v1.44 ql/cashflow.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007, 2009 StatPro Italia srl
// Copyright (C) 2009 Ferdinando Ametrano

///|
/// Shared state for the C++ abstract CashFlow base class.
pub struct CashFlowBase {
  lazy_base : @observe.LazyObjectBase
  ex_coupon_date : @time.Date
}

///|
pub fn CashFlowBase::new() -> CashFlowBase {
  { lazy_base: @observe.LazyObjectBase::new(), ex_coupon_date: @base.null(), }
}

///|
pub(open) trait CashFlow: @observe.Event + @observe.LazyObjectBehavior {
  fn cashflow_base(Self) -> CashFlowBase
  fn amount(Self) -> Double raise @base.QlError
  fn ex_coupon_date(Self) -> @time.Date = _
  fn as_coupon(Self) -> &Coupon? = _
  fn has_occurred(Self, ref_date? : @time.Date, include_ref_date? : Bool?) -> Bool raise @base.QlError = _
  fn perform_calculations(Self) -> Unit raise = _
  fn trading_ex_coupon(Self, ref_date? : @time.Date) -> Bool raise @base.QlError = _
  fn accept(Self, @observe.Visitor[&CashFlow]) -> Unit raise = _
  fn publish_self(Self) -> Unit = _
}

///|
/// The default runtime downcast returns no coupon. Since MoonBit keeps the
/// Event and CashFlow method tables separately, concrete types implementing
/// both traits must forward Event::has_occurred to CashFlow::has_occurred.
impl CashFlow with fn as_coupon(_self) {
  None
}

///|
/// Default cross-package runtime dispatch hook for cash-flow subtypes (D0244, K0056).
impl CashFlow with fn publish_self(_self) {
  ()
}

///|
/// Reads the shared date so Coupon instances inherit their stored ex-coupon date.
impl CashFlow with fn ex_coupon_date(self) {
  self.cashflow_base().ex_coupon_date
}

///|
impl CashFlow with fn accept(self, visitor) raise {
  (visitor.visit)(self)
}

///|
impl CashFlow with fn has_occurred(
  self,
  ref_date~ : @time.Date = @base.null(),
  include_ref_date~ : Bool? = None,
) raise @base.QlError {
  let event_date = @observe.Event::date(self)
  if !@base.is_null(ref_date) {
    if ref_date < event_date {
      return false
    }
    if event_date < ref_date {
      return true
    }
  }
  let settings = @observe.Settings::current()
  let evaluation_date = match settings.evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let include_reference = if @base.is_null(ref_date) ||
    ref_date == evaluation_date {
    match settings.include_todays_cash_flows() {
      Some(value) => Some(value)
      None => include_ref_date
    }
  } else {
    include_ref_date
  }
  let reference_date = if @base.is_null(ref_date) {
    evaluation_date
  } else {
    ref_date
  }
  let include_reference_date_event = match include_reference {
    Some(value) => value
    None => settings.include_reference_date_events()
  }
  if include_reference_date_event {
    event_date < reference_date
  } else {
    event_date <= reference_date
  }
}

///|
impl CashFlow with fn perform_calculations(_self) raise {

}

///|
impl CashFlow with fn trading_ex_coupon(
  self,
  ref_date~ : @time.Date = @base.null(),
) raise @base.QlError {
  let ex_date = self.ex_coupon_date()
  if @base.is_null(ex_date) {
    return false
  }
  let reference = if @base.is_null(ref_date) {
    @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  } else {
    ref_date
  }
  ex_date <= reference
}

///|
/// A QuantLib Leg is an ordered sequence of cash-flow views.
pub type Leg = Array[&CashFlow]

///|

///|
/// Compares cash flows by payment date, matching earlier_than<CashFlow>.
pub fn earlier_than_cash_flow(left : &CashFlow, right : &CashFlow) -> Bool {
  @observe.Event::date(left) < @observe.Event::date(right)
}
