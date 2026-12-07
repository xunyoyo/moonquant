// Ported from QuantLib v1.44 ql/pricingengines/greeks.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/greeks.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 StatPro Italia srl

///|
/// Default theta calculation for Black-Scholes options.
pub fn black_scholes_theta(
  process : @equity.GeneralizedBlackScholesProcess,
  value : Double,
  delta : Double,
  gamma : Double,
) -> Double raise @base.QlError {
  let underlying = @quotes.Quote::value(process.state_variable().get())
  let risk_free_rate = @curvebase.InterestRate::rate(
    @yield.YieldTermStructure::zero_rate(
      process.risk_free_rate().get(),
      0.0,
      @curvebase.Continuous,
    ),
  )
  let dividend_rate = @curvebase.InterestRate::rate(
    @yield.YieldTermStructure::zero_rate(
      process.dividend_yield().get(),
      0.0,
      @curvebase.Continuous,
    ),
  )
  let local_volatility = @equityfx.LocalVolTermStructure::local_vol_time(
    process.local_volatility().get(),
    0.0,
    underlying,
  )

  risk_free_rate * value -
  (risk_free_rate - dividend_rate) * underlying * delta -
  0.5 * local_volatility * local_volatility * underlying * underlying * gamma
}

///|
/// Converts annual theta to a per-day value using QuantLib's 365-day basis.
pub fn default_theta_per_day(theta : Double) -> Double {
  theta / 365.0
}
