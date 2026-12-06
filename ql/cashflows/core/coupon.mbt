// Ported from QuantLib v1.44 ql/cashflows/coupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/coupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2007 StatPro Italia srl
// Copyright (C) 2005, 2006 StatPro Italia srl

///|
/// Shared state corresponding to Coupon's protected C++ data members.
pub struct CouponBase {
  cashflow : CashFlowBase
  payment_date : @time.Date
  nominal : Double
  accrual_start_date : @time.Date
  accrual_end_date : @time.Date
  reference_period_start : @time.Date
  reference_period_end : @time.Date
  mut accrual_period : Double?
}

///|
pub fn CouponBase::new(
  payment_date : @time.Date,
  nominal : Double,
  accrual_start_date : @time.Date,
  accrual_end_date : @time.Date,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  ex_coupon_date~ : @time.Date = @base.null(),
) -> CouponBase {
  {
    cashflow: { ..CashFlowBase::new(), ex_coupon_date, },
    payment_date,
    nominal,
    accrual_start_date,
    accrual_end_date,
    reference_period_start: if @base.is_null(reference_period_start) {
      accrual_start_date
    } else {
      reference_period_start
    },
    reference_period_end: if @base.is_null(reference_period_end) {
      accrual_end_date
    } else {
      reference_period_end
    },
    accrual_period: None,
  }
}

///|
pub(open) trait Coupon: CashFlow {
  fn coupon_base(Self) -> CouponBase
  fn cashflow_base(Self) -> CashFlowBase = _
  fn date(Self) -> @time.Date = _
  fn ex_coupon_date(Self) -> @time.Date = _
  fn as_coupon(Self) -> &Coupon? = _
  fn accept_coupon(Self, @observe.Visitor[&Coupon]) -> Unit raise = _
  fn nominal(Self) -> Double = _
  fn accrual_start_date(Self) -> @time.Date = _
  fn accrual_end_date(Self) -> @time.Date = _
  fn reference_period_start(Self) -> @time.Date = _
  fn reference_period_end(Self) -> @time.Date = _
  fn accrual_period(Self) -> Double raise @base.QlError = _
  fn accrual_days(Self) -> Int32 raise @base.QlError = _
  fn accrued_period(Self, @time.Date) -> Double raise @base.QlError = _
  fn accrued_days(Self, @time.Date) -> Int32 raise @base.QlError = _
  fn rate(Self) -> Double raise @base.QlError
  fn day_counter(Self) -> @time.DayCounter
  fn accrued_amount(Self, @time.Date) -> Double raise @base.QlError
}

///|
impl Coupon with fn cashflow_base(self) {
  self.coupon_base().cashflow
}

///|
impl Coupon with fn date(self) {
  self.coupon_base().payment_date
}

///|
impl Coupon with fn ex_coupon_date(self) {
  CashFlow::ex_coupon_date(self)
}

///|
/// This Coupon implementation exposes the view through a Coupon reference.
/// A concrete CashFlow implementation must also forward its own as_coupon
/// method to Some(self) so that the conversion survives a CashFlow upcast.
impl Coupon with fn as_coupon(self) {
  Some(self)
}

///|
/// Visits the coupon view directly. The concrete type's CashFlow conformance
/// should forward as_coupon as well when callers hold it through CashFlow.
impl Coupon with fn accept_coupon(self, visitor) raise {
  (visitor.visit)(self)
}

///|
impl Coupon with fn nominal(self) {
  self.coupon_base().nominal
}

///|
impl Coupon with fn accrual_start_date(self) {
  self.coupon_base().accrual_start_date
}

///|
impl Coupon with fn accrual_end_date(self) {
  self.coupon_base().accrual_end_date
}

///|
impl Coupon with fn reference_period_start(self) {
  self.coupon_base().reference_period_start
}

///|
impl Coupon with fn reference_period_end(self) {
  self.coupon_base().reference_period_end
}

///|
impl Coupon with fn accrual_period(self) raise @base.QlError {
  let base = self.coupon_base()
  match base.accrual_period {
    Some(value) => value
    None => {
      let value = self
        .day_counter()
        .year_fraction(
          base.accrual_start_date,
          base.accrual_end_date,
          reference_period_start=base.reference_period_start,
          reference_period_end=base.reference_period_end,
        )
      base.accrual_period = Some(value)
      value
    }
  }
}

///|
impl Coupon with fn accrual_days(self) raise @base.QlError {
  let base = self.coupon_base()
  self.day_counter().day_count(base.accrual_start_date, base.accrual_end_date)
}

///|
impl Coupon with fn accrued_period(self, date : @time.Date) raise @base.QlError {
  let base = self.coupon_base()
  if date <= base.accrual_start_date || date > base.payment_date {
    return 0.0
  }
  if CashFlow::trading_ex_coupon(self, ref_date=date) {
    -self
    .day_counter()
    .year_fraction(
      date,
      if date > base.accrual_end_date {
        date
      } else {
        base.accrual_end_date
      },
      reference_period_start=base.reference_period_start,
      reference_period_end=base.reference_period_end,
    )
  } else {
    let end = if date < base.accrual_end_date {
      date
    } else {
      base.accrual_end_date
    }
    self
    .day_counter()
    .year_fraction(
      base.accrual_start_date,
      end,
      reference_period_start=base.reference_period_start,
      reference_period_end=base.reference_period_end,
    )
  }
}

///|
impl Coupon with fn accrued_days(self, date : @time.Date) raise @base.QlError {
  let base = self.coupon_base()
  if date <= base.accrual_start_date || date > base.payment_date {
    return 0
  }
  self
  .day_counter()
  .day_count(
    base.accrual_start_date,
    if date < base.accrual_end_date {
      date
    } else {
      base.accrual_end_date
    },
  )
}

///|

///|
/// C++ implements `coupon_cast` with `dynamic_cast` and template
/// specialization. This is the corresponding C++ upcast, represented by an
/// identity operation under MoonBit's `Coupon` constraint. The value
/// parameter is used to create the returned borrow, so callers must keep the
/// value alive for as long as the returned view is used.
pub fn[T : Coupon] coupon_cast(value : T) -> &Coupon {
  value
}
