// Ported from QuantLib v1.44 ql/pricingengines/blackscholescalculator.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/blackscholescalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano

///|
/// Black-Scholes calculator state, including the protected C++ members.
pub struct BlackScholesCalculatorBase {
  black_calculator : BlackCalculator
  spot : Double
  growth : Double
}

///|
/// Black-Scholes 1973 option calculator.
pub struct BlackScholesCalculator {
  base : BlackScholesCalculatorBase
}

///|
/// Construct from an option type and strike.
pub fn BlackScholesCalculator::new(
  option_type : @valuation.OptionType,
  strike : Double,
  spot : Double,
  growth : Double,
  std_dev : Double,
  discount : Double,
) -> BlackScholesCalculator raise {
  let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
  BlackScholesCalculator::from_payoff(payoff, spot, growth, std_dev, discount)
}

///|
/// Construct from a striked payoff.
pub fn BlackScholesCalculator::from_payoff(
  payoff : &@instruments.StrikedTypePayoff,
  spot : Double,
  growth : Double,
  std_dev : Double,
  discount : Double,
) -> BlackScholesCalculator raise {
  let forward = spot * growth / discount
  let black_calculator = BlackCalculator::from_payoff(
    payoff,
    forward,
    std_dev,
    discount~,
  )
  @base.ql_require(
    spot > 0.0,
    "spot (" + spot.to_string() + ") must be positive",
  )
  @base.ql_require(
    growth > 0.0,
    "growth (" + growth.to_string() + ") must be positive",
  )
  { base: { black_calculator, spot, growth, }, }
}

///|
pub fn BlackScholesCalculator::base(
  self : BlackScholesCalculator,
) -> BlackScholesCalculatorBase {
  self.base
}

///|
/// Return the underlying Black calculator.
pub fn BlackScholesCalculator::black_calculator(
  self : BlackScholesCalculator,
) -> BlackCalculator {
  self.base.black_calculator
}

///|
/// 重载映射见 D0178。该方法对应使用构造时 spot 的 C++ 无参重载。
pub fn BlackScholesCalculator::delta(
  self : BlackScholesCalculator,
) -> Double raise @base.QlError {
  self.base.black_calculator.delta(self.base.spot)
}

///|
/// 重载映射见 D0178。该方法对应显式 spot 的 C++ 重载。
pub fn BlackScholesCalculator::delta_at_spot(
  self : BlackScholesCalculator,
  spot : Double,
) -> Double raise @base.QlError {
  self.base.black_calculator.delta(spot)
}

///|
/// 重载映射见 D0178。该方法对应使用构造时 spot 的 C++ 无参重载。
pub fn BlackScholesCalculator::elasticity(
  self : BlackScholesCalculator,
) -> Double raise @base.QlError {
  self.base.black_calculator.elasticity(self.base.spot)
}

///|
/// 重载映射见 D0178。该方法对应显式 spot 的 C++ 重载。
pub fn BlackScholesCalculator::elasticity_at_spot(
  self : BlackScholesCalculator,
  spot : Double,
) -> Double raise @base.QlError {
  self.base.black_calculator.elasticity(spot)
}

///|
/// 重载映射见 D0178。该方法对应使用构造时 spot 的 C++ 无参重载。
pub fn BlackScholesCalculator::gamma(
  self : BlackScholesCalculator,
) -> Double raise @base.QlError {
  self.base.black_calculator.gamma(self.base.spot)
}

///|
/// 重载映射见 D0178。该方法对应显式 spot 的 C++ 重载。
pub fn BlackScholesCalculator::gamma_at_spot(
  self : BlackScholesCalculator,
  spot : Double,
) -> Double raise @base.QlError {
  self.base.black_calculator.gamma(spot)
}

///|
/// 重载映射见 D0178。该方法对应 maturity 参数的 C++ 重载。
pub fn BlackScholesCalculator::theta(
  self : BlackScholesCalculator,
  maturity : Double,
) -> Double raise @base.QlError {
  self.base.black_calculator.theta(self.base.spot, maturity)
}

///|
/// 重载映射见 D0178。该方法对应显式 spot 的 C++ 重载。
pub fn BlackScholesCalculator::theta_at_spot(
  self : BlackScholesCalculator,
  spot : Double,
  maturity : Double,
) -> Double raise @base.QlError {
  self.base.black_calculator.theta(spot, maturity)
}

///|
/// 重载映射见 D0178。该方法对应 maturity 参数的 C++ 重载。
pub fn BlackScholesCalculator::theta_per_day(
  self : BlackScholesCalculator,
  maturity : Double,
) -> Double raise @base.QlError {
  self.base.black_calculator.theta_per_day(self.base.spot, maturity)
}

///|
/// 重载映射见 D0178。该方法对应显式 spot 的 C++ 重载。
pub fn BlackScholesCalculator::theta_per_day_at_spot(
  self : BlackScholesCalculator,
  spot : Double,
  maturity : Double,
) -> Double raise @base.QlError {
  self.base.black_calculator.theta_per_day(spot, maturity)
}

///|
pub fn BlackScholesCalculator::alpha(self : BlackScholesCalculator) -> Double {
  self.base.black_calculator.alpha()
}

///|
pub fn BlackScholesCalculator::beta(self : BlackScholesCalculator) -> Double {
  self.base.black_calculator.beta()
}

///|
pub fn BlackScholesCalculator::value(self : BlackScholesCalculator) -> Double {
  self.base.black_calculator.value()
}

///|
pub fn BlackScholesCalculator::delta_forward(
  self : BlackScholesCalculator,
) -> Double {
  self.base.black_calculator.delta_forward()
}

///|
pub fn BlackScholesCalculator::elasticity_forward(
  self : BlackScholesCalculator,
) -> Double {
  self.base.black_calculator.elasticity_forward()
}

///|
pub fn BlackScholesCalculator::gamma_forward(
  self : BlackScholesCalculator,
) -> Double {
  self.base.black_calculator.gamma_forward()
}

///|
pub fn BlackScholesCalculator::rho(
  self : BlackScholesCalculator,
  maturity : Double,
) -> Double raise @base.QlError {
  self.base.black_calculator.rho(maturity)
}

///|
pub fn BlackScholesCalculator::dividend_rho(
  self : BlackScholesCalculator,
  maturity : Double,
) -> Double raise @base.QlError {
  self.base.black_calculator.dividend_rho(maturity)
}

///|
pub fn BlackScholesCalculator::vega(
  self : BlackScholesCalculator,
  maturity : Double,
) -> Double raise @base.QlError {
  self.base.black_calculator.vega(maturity)
}

///|
pub fn BlackScholesCalculator::itm_cash_probability(
  self : BlackScholesCalculator,
) -> Double {
  self.base.black_calculator.itm_cash_probability()
}

///|
pub fn BlackScholesCalculator::itm_asset_probability(
  self : BlackScholesCalculator,
) -> Double {
  self.base.black_calculator.itm_asset_probability()
}

///|
pub fn BlackScholesCalculator::strike_sensitivity(
  self : BlackScholesCalculator,
) -> Double {
  self.base.black_calculator.strike_sensitivity()
}

///|
pub fn BlackScholesCalculator::strike_gamma(
  self : BlackScholesCalculator,
) -> Double {
  self.base.black_calculator.strike_gamma()
}

///|
pub fn BlackScholesCalculator::vanna(
  self : BlackScholesCalculator,
  spot : Double,
  maturity : Double,
) -> Double raise @base.QlError {
  self.base.black_calculator.vanna(spot, maturity)
}

///|
pub fn BlackScholesCalculator::volga(
  self : BlackScholesCalculator,
  maturity : Double,
) -> Double raise @base.QlError {
  self.base.black_calculator.volga(maturity)
}
