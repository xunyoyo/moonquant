// Ported from QuantLib v1.44 ql/experimental/barrieroption/vannavolgainterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Yue Tian

///|
/// Number of volatility quotes required by Vanna–Volga interpolation.
pub const VANNA_VOLGA_REQUIRED_POINTS : Int32 = 3

///|
/// Vanna–Volga interpolation factory and market inputs.
pub struct VannaVolga {
  priv spot : Double
  priv domestic_discount : Double
  priv foreign_discount : Double
  priv maturity : Double
}

///|
pub fn VannaVolga::new(
  spot : Double,
  domestic_discount : Double,
  foreign_discount : Double,
  maturity : Double,
) -> Self {
  { spot, domestic_discount, foreign_discount, maturity, }
}

///|
pub fn VannaVolga::interpolate(
  self : Self,
  strikes : Array[Double],
  volatilities : Array[Double],
) -> @interpolations.Interpolation raise @base.QlError {
  VannaVolgaInterpolation::new(
    strikes,
    volatilities,
    self.spot,
    self.domestic_discount,
    self.foreign_discount,
    self.maturity,
  ).as_interpolation()
}

///|
/// Vanna–Volga interpolation over exactly three strike/volatility quotes.
pub struct VannaVolgaInterpolation {
  priv interpolation : @interpolations.Interpolation
}

///|
pub fn VannaVolgaInterpolation::new(
  strikes : Array[Double],
  volatilities : Array[Double],
  spot : Double,
  domestic_discount : Double,
  foreign_discount : Double,
  maturity : Double,
) -> Self raise @base.QlError {
  let implementation = VannaVolgaInterpolationImpl::new(
    strikes, volatilities, spot, domestic_discount, foreign_discount, maturity,
  )
  let implementation_ref : &@interpolations.InterpolationImpl = implementation
  {
    interpolation: @interpolations.Interpolation::new(
      implementation=Some(implementation_ref),
    ),
  }
}

///|
pub fn VannaVolgaInterpolation::update(self : Self) -> Unit raise @base.QlError {
  self.interpolation.update()
}

///|
pub fn VannaVolgaInterpolation::value(
  self : Self,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.call(strike, allow_extrapolation~)
}

///|
pub fn VannaVolgaInterpolation::as_interpolation(
  self : Self,
) -> @interpolations.Interpolation {
  self.interpolation
}

///|
pub fn VannaVolgaInterpolation::primitive(
  self : Self,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.primitive(strike, allow_extrapolation~)
}

///|
pub fn VannaVolgaInterpolation::derivative(
  self : Self,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.derivative(strike, allow_extrapolation~)
}

///|
pub fn VannaVolgaInterpolation::second_derivative(
  self : Self,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.second_derivative(strike, allow_extrapolation~)
}

///|
priv struct VannaVolgaInterpolationImpl {
  template : @interpolations.TemplateImpl
  spot : Double
  domestic_discount : Double
  foreign_discount : Double
  maturity : Double
  mut atm_volatility : Double
  mut forward : Double
  market_premia : Array[Double]
  black_premia : Array[Double]
  vegas : Array[Double]
}

///|
fn VannaVolgaInterpolationImpl::new(
  strikes : Array[Double],
  volatilities : Array[Double],
  spot : Double,
  domestic_discount : Double,
  foreign_discount : Double,
  maturity : Double,
) -> Self raise @base.QlError {
  let template = @interpolations.TemplateImpl::new(
    strikes,
    volatilities,
    required_points=VANNA_VOLGA_REQUIRED_POINTS,
  )
  @base.ql_require(
    strikes.length() == VANNA_VOLGA_REQUIRED_POINTS,
    "Vanna Volga Interpolator only interpolates 3 volatilities in strike space",
  )
  let implementation = {
    template,
    spot,
    domestic_discount,
    foreign_discount,
    maturity,
    atm_volatility: volatilities[1],
    forward: 0.0,
    market_premia: [],
    black_premia: [],
    vegas: [],
  }
  @interpolations.InterpolationImpl::update(implementation)
  implementation
}

///|
fn VannaVolgaInterpolationImpl::vega(
  self : VannaVolgaInterpolationImpl,
  strike : Double,
) -> Double raise @base.QlError {
  let root_maturity = self.maturity.sqrt()
  let d1 = (
      @math.ln(self.forward / strike) +
      0.5 * (self.atm_volatility * self.atm_volatility) * self.maturity
    ) /
    (self.atm_volatility * root_maturity)
  let normal = @distributions.NormalDistribution::new()
  self.spot * self.domestic_discount * root_maturity * normal.evaluate(d1)
}

///|
impl @interpolations.InterpolationImpl for VannaVolgaInterpolationImpl with fn update(
  self,
) raise {
  let strikes = self.template.x_values()
  let volatilities = self.template.y_values()
  self.atm_volatility = volatilities[1]
  self.forward = self.spot * self.foreign_discount / self.domestic_discount
  let root_maturity = self.maturity.sqrt()
  // QuantLib appends on update and reads the first three entries in value().
  for i in 0..<VANNA_VOLGA_REQUIRED_POINTS {
    self.black_premia.push(
      @formulas.black_formula(
        @valuation.Call,
        strikes[i],
        self.forward,
        self.atm_volatility * root_maturity,
        discount=self.domestic_discount,
      ),
    )
    self.market_premia.push(
      @formulas.black_formula(
        @valuation.Call,
        strikes[i],
        self.forward,
        volatilities[i] * root_maturity,
        discount=self.domestic_discount,
      ),
    )
    self.vegas.push(self.vega(strikes[i]))
  }
}

///|
impl @interpolations.InterpolationImpl for VannaVolgaInterpolationImpl with fn x_min(
  self,
) {
  self.template.x_min()
}

///|
impl @interpolations.InterpolationImpl for VannaVolgaInterpolationImpl with fn x_max(
  self,
) {
  self.template.x_max()
}

///|
impl @interpolations.InterpolationImpl for VannaVolgaInterpolationImpl with fn x_values(
  self,
) {
  self.template.x_values()
}

///|
impl @interpolations.InterpolationImpl for VannaVolgaInterpolationImpl with fn y_values(
  self,
) {
  self.template.y_values()
}

///|
impl @interpolations.InterpolationImpl for VannaVolgaInterpolationImpl with fn is_in_range(
  self,
  strike,
) {
  self.template.is_in_range(strike)
}

///|
impl @interpolations.InterpolationImpl for VannaVolgaInterpolationImpl with fn value(
  self,
  strike,
) raise {
  let strikes = self.template.x_values()
  let log_ratio_01 = @math.ln(strikes[1] / strikes[0])
  let log_ratio_02 = @math.ln(strikes[2] / strikes[0])
  let log_ratio_12 = @math.ln(strikes[2] / strikes[1])
  let vega = self.vega(strike)
  let weight0 = vega /
    self.vegas[0] *
    (@math.ln(strikes[1] / strike) * @math.ln(strikes[2] / strike)) /
    (log_ratio_01 * log_ratio_02)
  let weight1 = vega /
    self.vegas[1] *
    (@math.ln(strike / strikes[0]) * @math.ln(strikes[2] / strike)) /
    (log_ratio_01 * log_ratio_12)
  let weight2 = vega /
    self.vegas[2] *
    (@math.ln(strike / strikes[0]) * @math.ln(strike / strikes[1])) /
    (log_ratio_02 * log_ratio_12)
  let black_price = @formulas.black_formula(
    @valuation.Call,
    strike,
    self.forward,
    self.atm_volatility * self.maturity.sqrt(),
    discount=self.domestic_discount,
  )
  let price = black_price +
    weight0 * (self.market_premia[0] - self.black_premia[0]) +
    weight1 * (self.market_premia[1] - self.black_premia[1]) +
    weight2 * (self.market_premia[2] - self.black_premia[2])
  @base.ql_wrap(() => {
    @formulas.black_formula_implied_std_dev(
      @valuation.Call,
      strike,
      self.forward,
      price,
      discount=self.domestic_discount,
    )
  }) /
  self.maturity.sqrt()
}

///|
impl @interpolations.InterpolationImpl for VannaVolgaInterpolationImpl with fn primitive(
  _self,
  _strike,
) raise {
  @base.ql_fail("Vanna Volga primitive not implemented")
}

///|
impl @interpolations.InterpolationImpl for VannaVolgaInterpolationImpl with fn derivative(
  _self,
  _strike,
) raise {
  @base.ql_fail("Vanna Volga derivative not implemented")
}

///|
impl @interpolations.InterpolationImpl for VannaVolgaInterpolationImpl with fn second_derivative(
  _self,
  _strike,
) raise {
  @base.ql_fail("Vanna Volga secondDerivative not implemented")
}
