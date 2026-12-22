// Ported from QuantLib v1.44 ql/experimental/credit/riskyassetswapoption.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/riskyassetswapoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Roland Lichters

///|
/// Option on a risky asset swap.
pub struct RiskyAssetSwapOption {
  priv instrument : @valuation.InstrumentBase
  priv asw : RiskyAssetSwap
  priv expiry : @time.Date
  priv market_spread : Double
  priv spread_volatility : Double
}

///|
pub fn RiskyAssetSwapOption::new(
  asw : RiskyAssetSwap,
  expiry : @time.Date,
  market_spread : Double,
  spread_volatility : Double,
) -> Self raise @base.QlError {
  {
    instrument: @valuation.InstrumentBase::new(),
    asw,
    expiry,
    market_spread,
    spread_volatility,
  }
}

///|
pub impl @observe.Observable for RiskyAssetSwapOption with fn node(self) {
  self.instrument.node()
}

///|
pub impl @valuation.Instrument for RiskyAssetSwapOption with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for RiskyAssetSwapOption with fn is_expired(self) raise {
  @observe.Event::has_occurred(@observe.SimpleEvent::new(self.expiry))
}

///|
pub impl @valuation.Instrument for RiskyAssetSwapOption with fn perform_calculations(
  self,
) raise {
  let w = if self.asw.fixedPayer() { -1.0 } else { 1.0 }
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let expiry_time = expiry_time(today, self.expiry)
  let std_dev = self.spread_volatility * expiry_time.sqrt()
  let d = (self.asw.spread() - self.market_spread) / std_dev
  let a0 = self.asw.nominal() * self.asw.floatAnnuity()
  let cumulative = @distributions.CumulativeNormalDistribution::new()
  let normal = @distributions.NormalDistribution::new()
  let value = a0 *
    std_dev *
    (w * d * cumulative.evaluate(w * d) + normal.evaluate(d))
  self.instrument.set_npv(value)
}

///|
/// Actual/365 (Fixed) is the convention used by QuantLib v1.44 here.
fn expiry_time(today : @time.Date, expiry : @time.Date) -> Double {
  expiry.days_since(today).to_double() / 365.0
}
