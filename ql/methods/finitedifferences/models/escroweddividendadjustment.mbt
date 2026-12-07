// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/escroweddividendadjustment.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/escroweddividendadjustment.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Klaus Spanderen

///|
/// Computes the escrowed value of the dividends remaining through maturity.
pub struct EscrowedDividendAdjustment {
  priv schedule : Array[&@core.Dividend]
  priv risk_free_rate : @observe.Handle[&@yield.YieldTermStructure]
  priv dividend_yield : @observe.Handle[&@yield.YieldTermStructure]
  priv to_time : (@time.Date) -> Double raise
  priv maturity : Double
}

///|
pub fn EscrowedDividendAdjustment::new(
  schedule : ArrayView[&@core.Dividend],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  to_time : (@time.Date) -> Double raise,
  maturity : Double,
) -> EscrowedDividendAdjustment {
  {
    schedule: schedule.to_owned(),
    risk_free_rate,
    dividend_yield,
    to_time,
    maturity,
  }
}

///|
pub fn EscrowedDividendAdjustment::dividend_adjustment(
  self : EscrowedDividendAdjustment,
  time : Double,
) -> Double raise {
  let mut adjustment = 0.0
  for dividend in self.schedule {
    let dividend_time = (self.to_time)(dividend.date())
    if dividend_time >= time && dividend_time <= self.maturity {
      let amount = @core.CashFlow::amount(dividend)
      let risk_free = self.risk_free_rate.get()
      let discounted = amount *
        risk_free.discount_time(dividend_time) /
        risk_free.discount_time(time)
      let dividend_yield = self.dividend_yield.get()
      adjustment -= discounted *
        dividend_yield.discount_time(time) /
        dividend_yield.discount_time(dividend_time)
    }
  }
  adjustment
}

///|
pub fn EscrowedDividendAdjustment::risk_free_rate(
  self : EscrowedDividendAdjustment,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.risk_free_rate
}

///|
pub fn EscrowedDividendAdjustment::dividend_yield(
  self : EscrowedDividendAdjustment,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.dividend_yield
}
