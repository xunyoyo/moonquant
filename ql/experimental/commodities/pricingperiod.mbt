// Ported from QuantLib v1.44 ql/experimental/commodities/pricingperiod.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
pub struct PricingPeriod {
  date_interval : DateInterval
  payment_date : @time.Date
  quantity_ : Quantity
}

///|
pub fn PricingPeriod::new(
  start_date : @time.Date,
  end_date : @time.Date,
  payment_date : @time.Date,
  quantity : Quantity,
) -> PricingPeriod raise @base.QlError {
  {
    date_interval: DateInterval::new(start_date~, end_date~),
    payment_date,
    quantity_: quantity,
  }
}

///|
pub fn PricingPeriod::start_date(self : PricingPeriod) -> @time.Date {
  self.date_interval.start_date()
}

///|
pub fn PricingPeriod::end_date(self : PricingPeriod) -> @time.Date {
  self.date_interval.end_date()
}

///|
pub fn PricingPeriod::paymentDate(self : PricingPeriod) -> @time.Date {
  self.payment_date
}

///|
/// Returns the stored quantity value. Quantity is a value type in MoonBit.
pub fn PricingPeriod::quantity(self : PricingPeriod) -> Quantity {
  self.quantity_
}

///|
pub type PricingPeriods = Array[PricingPeriod]
