// Ported from QuantLib v1.44 ql/experimental/catbonds/riskynotional.hpp.
// Ported from QuantLib v1.44 ql/experimental/catbonds/riskynotional.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012, 2013 Grzegorz Andruszkiewicz

///|
pub(open) trait EventPaymentOffset {
  fn paymentDate(Self, @time.Date) -> @time.Date raise @base.QlError
}

///|
pub struct NoOffset {}

///|
pub impl EventPaymentOffset for NoOffset with fn paymentDate(_, eventDate) {
  eventDate
}

///|
/// Notional outstanding over time. The ordered observations are protected in C++.
pub struct NotionalPath {
  mut notional_rate : Array[(@time.Date, Double)]
}

///|
pub fn NotionalPath::new() -> NotionalPath {
  let zero_date : @time.Date = Default::default()
  { notional_rate: [(zero_date, 1.0)], }
}

///|
pub fn NotionalPath::notionalRate(
  self : NotionalPath,
  date : @time.Date,
) -> Double {
  let mut result = self.notional_rate[0].1
  for observation in self.notional_rate {
    if observation.0 <= date {
      result = observation.1
    } else {
      break
    }
  }
  result
}

///|
pub fn NotionalPath::reset(self : NotionalPath) -> Unit {
  let zero_date : @time.Date = Default::default()
  self.notional_rate.resize(1, (zero_date, 1.0))
}

///|
pub fn NotionalPath::addReduction(
  self : NotionalPath,
  date : @time.Date,
  newRate : Double,
) -> Unit {
  self.notional_rate.push((date, newRate))
}

///|
pub fn NotionalPath::loss(self : NotionalPath) -> Double {
  1.0 - self.notional_rate[self.notional_rate.length() - 1].1
}

///|
/// Shared base state for catastrophe notional risk. `paymentOffset_` is protected in C++.
pub struct NotionalRiskBase {
  payment_offset : &EventPaymentOffset
}

///|
pub fn NotionalRiskBase::new(
  paymentOffset : &EventPaymentOffset,
) -> NotionalRiskBase {
  { payment_offset: paymentOffset, }
}

///|
pub fn NotionalRiskBase::paymentOffset(
  self : NotionalRiskBase,
) -> &EventPaymentOffset {
  self.payment_offset
}

///|
pub(open) trait NotionalRisk {
  fn base(Self) -> NotionalRiskBase
  fn updatePath(Self, Array[(@time.Date, Double)], NotionalPath) -> Unit raise @base.QlError
}

///|
pub struct DigitalNotionalRisk {
  risk : NotionalRiskBase
  threshold : Double
}

///|
pub fn DigitalNotionalRisk::new(
  paymentOffset : &EventPaymentOffset,
  threshold : Double,
) -> DigitalNotionalRisk {
  { risk: NotionalRiskBase::new(paymentOffset), threshold, }
}

///|
pub impl NotionalRisk for DigitalNotionalRisk with fn base(self) {
  self.risk
}

///|
pub impl NotionalRisk for DigitalNotionalRisk with fn updatePath(
  self,
  events,
  path,
) raise @base.QlError {
  path.reset()
  for event in events {
    if event.1 >= self.threshold {
      path.addReduction(self.risk.paymentOffset().paymentDate(event.0), 0.0)
    }
  }
}

///|
pub struct ProportionalNotionalRisk {
  risk : NotionalRiskBase
  attachement : Double
  exhaustion : Double
}

///|
pub fn ProportionalNotionalRisk::new(
  paymentOffset : &EventPaymentOffset,
  attachement : Double,
  exhaustion : Double,
) -> ProportionalNotionalRisk raise @base.QlError {
  @base.ql_require(
    attachement < exhaustion,
    "exhaustion level needs to be greater than attachement",
  )
  { risk: NotionalRiskBase::new(paymentOffset), attachement, exhaustion, }
}

///|
pub impl NotionalRisk for ProportionalNotionalRisk with fn base(self) {
  self.risk
}

///|
pub impl NotionalRisk for ProportionalNotionalRisk with fn updatePath(
  self,
  events,
  path,
) raise @base.QlError {
  path.reset()
  let mut losses = 0.0
  let mut previous_notional = 1.0
  for event in events {
    losses += event.1
    if losses > self.attachement && previous_notional > 0.0 {
      previous_notional = ((self.exhaustion - losses) /
      (self.exhaustion - self.attachement)).max(0.0)
      path.addReduction(
        self.risk.paymentOffset().paymentDate(event.0),
        previous_notional,
      )
    }
  }
}
