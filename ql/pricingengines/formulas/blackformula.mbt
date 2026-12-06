// Ported from QuantLib v1.44 ql/pricingengines/blackformula.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/blackformula.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2003, 2004, 2005, 2006, 2008 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2005, 2006, 2007, 2008, 2012 Ferdinando Ametrano
// Copyright (C) 2006 Mark Joshi
// Copyright (C) 2006 StatPro Italia srl
// Copyright (C) 2007 Cristina Duminuco
// Copyright (C) 2007 Chiara Fornarola
// Copyright (C) 2013 Gary Kennedy
// Copyright (C) 2015, 2024 Peter Caspers
// Copyright (C) 2017 Klaus Spanderen
// Copyright (C) 2019 Wojciech Ślusarski
// Copyright (C) 2020 Marcin Rybacki

///|
fn option_sign(option_type : @valuation.OptionType) -> Double {
  match option_type {
    Call => 1.0
    Put => -1.0
  }
}

///|
fn check_black_parameters(
  strike : Double,
  forward : Double,
  displacement : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(displacement >= 0.0, "displacement must be non-negative")
  @base.ql_require(
    strike + displacement >= 0.0,
    "strike + displacement must be non-negative",
  )
  @base.ql_require(
    forward + displacement > 0.0,
    "forward + displacement must be positive",
  )
}

///|
fn check_std_dev(std_dev : Double) -> Unit raise @base.QlError {
  @base.ql_require(std_dev >= 0.0, "stdDev must be non-negative")
}

///|
fn check_discount(discount : Double) -> Unit raise @base.QlError {
  @base.ql_require(discount > 0.0, "discount must be positive")
}

///|
fn check_black_price(price : Double) -> Unit raise @base.QlError {
  @base.ql_require(price >= 0.0, "blackPrice must be non-negative")
}

///|
fn check_implied_std_dev(std_dev : Double) -> Unit raise @base.QlError {
  @base.ql_ensure(std_dev >= 0.0, "stdDev must be non-negative")
}

///|
fn deterministic_forward_derivative(
  moneyness : Double,
  sign : Double,
  discount : Double,
) -> Double {
  sign * (if moneyness > 0.0 { 1.0 } else { 0.0 }) * discount
}

///|
/// Discounted Black (1976) price using volatility times the square root of expiry.
pub fn black_formula(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  check_black_parameters(strike, forward, displacement)
  check_std_dev(std_dev)
  check_discount(discount)
  let sign = option_sign(option_type)
  if std_dev == 0.0 {
    return ((forward - strike) * sign).max(0.0) * discount
  }
  let forward = forward + displacement
  let strike = strike + displacement
  if strike == 0.0 {
    return if option_type is Call { forward * discount } else { 0.0 }
  }
  let d1 = @math.ln(forward / strike) / std_dev + 0.5 * std_dev
  let d2 = d1 - std_dev
  let phi = @distributions.CumulativeNormalDistribution::new()
  let result = discount *
    sign *
    (forward * phi.evaluate(sign * d1) - strike * phi.evaluate(sign * d2))
  @base.ql_ensure(result >= 0.0, "negative Black option value")
  result
}

///|
pub fn black_formula_forward_derivative(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  check_black_parameters(strike, forward, displacement)
  check_std_dev(std_dev)
  check_discount(discount)
  let sign = option_sign(option_type)
  if std_dev == 0.0 {
    return deterministic_forward_derivative(
      (forward - strike) * sign,
      sign,
      discount,
    )
  }
  let forward = forward + displacement
  let strike = strike + displacement
  if strike == 0.0 {
    return if option_type is Call { discount } else { 0.0 }
  }
  let d1 = @math.ln(forward / strike) / std_dev + 0.5 * std_dev
  sign *
  @distributions.CumulativeNormalDistribution::new().evaluate(sign * d1) *
  discount
}

///|
/// Brenner-Subrahmanyan and Feinstein ATM approximation, extended by Corrado and Miller.
pub fn black_formula_implied_std_dev_approximation(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  black_price : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  check_black_parameters(strike, forward, displacement)
  check_black_price(black_price)
  check_discount(discount)
  let forward = forward + displacement
  let strike = strike + displacement
  let sqrt_two_pi = (2.0 * @base.M_PI).sqrt()
  let std_dev = if strike == forward {
    black_price / discount * sqrt_two_pi / forward
  } else {
    let delta = option_sign(option_type) * (forward - strike)
    let temp = black_price / discount - delta / 2.0
    let discriminant = temp * temp - delta * delta / @base.M_PI
    let discriminant = if discriminant < 0.0 { 0.0 } else { discriminant }
    (temp + discriminant.sqrt()) * sqrt_two_pi / (forward + strike)
  }
  check_implied_std_dev(std_dev)
  std_dev
}

///|
fn rs_af(x : Double) -> Double {
  let sign : Double = if x > 0.0 { 1.0 } else if x < 0.0 { -1.0 } else { 0.0 }
  0.5 * (1.0 + sign * (1.0 - @math.exp(-@base.M_2_PI * x * x)).sqrt())
}

///|
/// Radoicic-Stefanica approximation for implied Black standard deviation.
pub fn black_formula_implied_std_dev_approximation_rs(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  black_price : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  check_black_parameters(strike, forward, displacement)
  check_black_price(black_price)
  check_discount(discount)
  let forward = forward + displacement
  let strike = strike + displacement
  let ey = forward / strike
  let ey2 = ey * ey
  let y = @math.ln(ey)
  let alpha = black_price / (strike * discount)
  let r = 2.0 * alpha + (if option_type is Call { -ey + 1.0 } else { ey - 1.0 })
  let r2 = r * r
  let a = @math.exp((1.0 - @base.M_2_PI) * y)
  let a2 = @ql_math.squared(a - 1.0 / a)
  let b = @math.exp(@base.M_2_PI * y)
  let b2 = 4.0 * (b + 1.0 / b) -
    2.0 * strike / forward * (a + 1.0 / a) * (ey2 + 1.0 - r2)
  let c = 0.0.max(
    (r2 - @ql_math.squared(ey - 1.0)) * (@ql_math.squared(ey + 1.0) - r2) / ey2,
  )
  let beta = 2.0 * c / (b2 + (b2 * b2 + 4.0 * a2 * c).sqrt())
  let gamma = -@base.M_PI_2 * @math.ln(beta)
  let boundary = strike *
    discount *
    (if y >= 0.0 {
      let z = (2.0 * y).sqrt()
      if option_type is Call {
        ey * rs_af(z) - 0.5
      } else {
        0.5 - ey * rs_af(-z)
      }
    } else {
      let z = (-2.0 * y).sqrt()
      if option_type is Call {
        0.5 * ey - rs_af(-z)
      } else {
        rs_af(z) - 0.5 * ey
      }
    })
  if black_price <= boundary {
    if gamma.is_finite() {
      (gamma + y.abs()).sqrt() - (gamma - y.abs()).sqrt()
    } else {
      0.0
    }
  } else {
    (gamma + y).sqrt() + (gamma - y).sqrt()
  }
}

///|
priv struct BlackImpliedStdDevEquation {
  half_option_sign : Double
  signed_strike : Double
  signed_forward : Double
  undiscounted_price : Double
  signed_moneyness : Double
  normal : @distributions.CumulativeNormalDistribution
}

///|
impl @solvers1d.SolverFunction for BlackImpliedStdDevEquation with fn value(
  self,
  std_dev,
) {
  if std_dev == 0.0 {
    return (self.signed_forward - self.signed_strike).max(0.0) -
      self.undiscounted_price
  }
  let temp = self.half_option_sign * std_dev
  let d = self.signed_moneyness / std_dev
  let result = self.signed_forward * self.normal.evaluate(d + temp) -
    self.signed_strike * self.normal.evaluate(d - temp)
  0.0.max(result) - self.undiscounted_price
}

///|
impl @solvers1d.SolverFunction for BlackImpliedStdDevEquation with fn derivative(
  self,
  std_dev,
) {
  let signed_d1 = self.signed_moneyness / std_dev +
    self.half_option_sign * std_dev
  Some(self.signed_forward * self.normal.derivative(signed_d1))
}

///|
/// Invert the Black price using the out-of-the-money option and safeguarded Newton iterations.
pub fn black_formula_implied_std_dev(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  black_price : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
  guess~ : Double = @base.null(),
  accuracy~ : Double = 1.0e-6,
  max_iterations~ : @base.Natural = 100,
) -> Double raise {
  check_black_parameters(strike, forward, displacement)
  check_discount(discount)
  check_black_price(black_price)
  let other_price = black_price -
    option_sign(option_type) * (forward - strike) * discount
  @base.ql_require(
    other_price >= 0.0,
    "negative price implied by put-call parity",
  )
  let (option_type, black_price) = match option_type {
    Put if strike > forward => (@valuation.OptionType::Call, other_price)
    Call if strike < forward => (@valuation.OptionType::Put, other_price)
    _ => (option_type, black_price)
  }
  let strike = strike + displacement
  let forward = forward + displacement
  // QuantLib passes the displacement to the seed approximation after shifting.
  let guess = if @base.is_null(guess) {
    black_formula_implied_std_dev_approximation(
      option_type,
      strike,
      forward,
      black_price,
      discount~,
      displacement~,
    )
  } else {
    @base.ql_require(guess >= 0.0, "stdDev guess must be non-negative")
    guess
  }
  check_black_parameters(strike, forward, 0.0)
  let undiscounted_price = black_price / discount
  @base.ql_require(
    undiscounted_price >= 0.0,
    "undiscounted Black price must be non-negative",
  )
  let sign = option_sign(option_type)
  let equation : BlackImpliedStdDevEquation = {
    half_option_sign: 0.5 * sign,
    signed_strike: sign * strike,
    signed_forward: sign * forward,
    undiscounted_price,
    signed_moneyness: sign * @math.ln(forward / strike),
    normal: @distributions.CumulativeNormalDistribution::new(),
  }
  let solver = @solvers1d.NewtonSafe::new()
  // The shared solver stores evaluation counts as Int32.
  solver.set_max_evaluations(
    max_iterations.min(2147483647U).reinterpret_as_int(),
  )
  let std_dev = solver.solve_with_bracket(equation, accuracy, guess, 0.0, 24.0)
  check_implied_std_dev(std_dev)
  std_dev
}

///|
/// Li's adaptive successive over-relaxation with a Radoicic-Stefanica seed.
pub fn black_formula_implied_std_dev_li_rs(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  black_price : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
  guess~ : Double = @base.null(),
  omega~ : Double = 1.0,
  accuracy~ : Double = 1.0e-6,
  max_iterations~ : @base.Natural = 100,
) -> Double raise @base.QlError {
  check_discount(discount)
  check_black_price(black_price)
  let strike = strike + displacement
  let forward = forward + displacement
  let guess = if @base.is_null(guess) {
    black_formula_implied_std_dev_approximation_rs(
      option_type,
      strike,
      forward,
      black_price,
      discount~,
      displacement~,
    )
  } else {
    @base.ql_require(guess >= 0.0, "stdDev guess must be non-negative")
    guess
  }
  let x = @math.ln(forward / strike)
  let price = black_price / (forward * discount)
  let cs = if option_type is Call {
    price
  } else {
    price + 1.0 - strike / forward
  }
  @base.ql_require(cs >= 0.0, "normalized call price must be positive")
  let (x, cs) = if x > 0.0 {
    let cs = forward / strike * cs + 1.0 - forward / strike
    @base.ql_require(cs >= 0.0, "negative option price from in-out duality")
    (-x, cs)
  } else {
    (x, cs)
  }
  if cs == 0.0 {
    return 0.0
  }
  let normal = @distributions.CumulativeNormalDistribution::new()
  let inverse = @distributions.MaddockInverseCumulativeNormal::new()
  let ax = 2.0 * x.abs()
  for iteration = 0U, v = guess {
    let v2 = v * v
    let phi = (v2 - ax) / (v2 + ax)
    let alpha = (1.0 + omega) / (1.0 + phi)
    let nm = @math.exp(-x) * normal.evaluate(x / v - 0.5 * v)
    let np = normal.evaluate(x / v + 0.5 * v)
    let k = inverse.evaluate((cs + nm + omega * np) / (1.0 + omega))
    let next = alpha * (k + (k * k + ax).sqrt()) + (1.0 - alpha) * v
    let dv = (next - v).abs()
    if dv > accuracy && iteration + 1 < max_iterations {
      continue iteration + 1, next
    }
    @base.ql_require(dv <= accuracy, "max iterations exceeded")
    @base.ql_require(v >= 0.0, "stdDev must be non-negative")
    break v
  }
}

///|
fn black_itm_probability(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  displacement : Double,
  half : Double,
) -> Double raise @base.QlError {
  check_black_parameters(strike, forward, displacement)
  let sign = option_sign(option_type)
  if std_dev == 0.0 {
    return if forward * sign > strike * sign { 1.0 } else { 0.0 }
  }
  let forward = forward + displacement
  let strike = strike + displacement
  if strike == 0.0 {
    return if option_type is Call { 1.0 } else { 0.0 }
  }
  let d = @math.ln(forward / strike) / std_dev + half * std_dev
  @distributions.CumulativeNormalDistribution::new().evaluate(sign * d)
}

///|
/// Risk-neutral probability of finishing in the money in the bond measure.
pub fn black_formula_cash_itm_probability(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  black_itm_probability(
    option_type, strike, forward, std_dev, displacement, -0.5,
  )
}

///|
/// Risk-neutral probability of finishing in the money in the asset measure.
pub fn black_formula_asset_itm_probability(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  black_itm_probability(
    option_type, strike, forward, std_dev, displacement, 0.5,
  )
}

///|
pub fn black_formula_std_dev_derivative(
  strike : Double,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  check_black_parameters(strike, forward, displacement)
  check_std_dev(std_dev)
  check_discount(discount)
  let forward = forward + displacement
  let strike = strike + displacement
  if std_dev == 0.0 || strike == 0.0 {
    return 0.0
  }
  let d1 = @math.ln(forward / strike) / std_dev + 0.5 * std_dev
  discount *
  forward *
  @distributions.CumulativeNormalDistribution::new().derivative(d1)
}

///|
pub fn black_formula_std_dev_second_derivative(
  strike : Double,
  forward : Double,
  std_dev : Double,
  discount~ : Double,
  displacement~ : Double,
) -> Double raise @base.QlError {
  check_black_parameters(strike, forward, displacement)
  check_std_dev(std_dev)
  check_discount(discount)
  let forward = forward + displacement
  let strike = strike + displacement
  if std_dev == 0.0 || strike == 0.0 {
    return 0.0
  }
  let log_moneyness = @math.ln(forward / strike)
  let d1 = log_moneyness / std_dev + 0.5 * std_dev
  let d1_derivative = -log_moneyness / (std_dev * std_dev) + 0.5
  discount *
  forward *
  @distributions.NormalDistribution::new().derivative(d1) *
  d1_derivative
}

///|
pub fn black_formula_vol_derivative(
  strike : Double,
  forward : Double,
  std_dev : Double,
  expiry : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  black_formula_std_dev_derivative(
    strike,
    forward,
    std_dev,
    discount~,
    displacement~,
  ) *
  expiry.sqrt()
}

///|
/// Discounted Bachelier price using absolute volatility times the square root of expiry.
pub fn bachelier_black_formula(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
) -> Double raise @base.QlError {
  check_std_dev(std_dev)
  check_discount(discount)
  let d = (forward - strike) * option_sign(option_type)
  if std_dev == 0.0 {
    return discount * d.max(0.0)
  }
  let h = d / std_dev
  let phi = @distributions.CumulativeNormalDistribution::new()
  let result = discount * (std_dev * phi.derivative(h) + d * phi.evaluate(h))
  @base.ql_ensure(result >= 0.0, "negative Bachelier option value")
  result
}

///|
pub fn bachelier_black_formula_forward_derivative(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
) -> Double raise @base.QlError {
  check_std_dev(std_dev)
  check_discount(discount)
  let sign = option_sign(option_type)
  let d = (forward - strike) * sign
  if std_dev == 0.0 {
    return deterministic_forward_derivative(d, sign, discount)
  }
  sign *
  @distributions.CumulativeNormalDistribution::new().evaluate(d / std_dev) *
  discount
}

///|
let choi_numerator : ReadOnlyArray[Double] = [
  1.266458051348246e+4, 2.493415285349361e+4, 6.106322407867059e+3, 1.848489695437094e+3,
  5.988761102690991e+2, 4.980340217855084e+1, 2.100960795068497e+1, 3.994961687345134e-1,
]

///|
let choi_denominator : ReadOnlyArray[Double] = [
  1.174240599306013e+1, -2.067719486400926e+2, 3.608817108375034e+3, 2.392008891720782e+4,
  1.598919697679745e+4, 1.323614537899738e+3, 1.495105008310999e+3, 3.093573936743112e+1,
  4.990534153589422e+1, 1.000000000000000e+0,
]

///|
fn choi_polynomial(
  coefficients : ReadOnlyArray[Double],
  eta : Double,
) -> Double {
  for i = 1, value = coefficients[0]; i < coefficients.length(); {
    continue i + 1, coefficients[i] + eta * value
  } nobreak {
    value
  }
}

///|
/// Choi-Kim-Kwak approximation for implied absolute volatility.
pub fn bachelier_black_formula_implied_vol_choi(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  tte : Double,
  bachelier_price : Double,
  discount~ : Double = 1.0,
) -> Double raise @base.QlError {
  @base.ql_require(tte > 0.0, "tte must be positive")
  let forward_premium = bachelier_price / discount
  let moneyness = forward - strike
  let straddle_premium = if option_type is Call {
    2.0 * forward_premium - moneyness
  } else {
    2.0 * forward_premium + moneyness
  }
  let nu = moneyness / straddle_premium
  @base.ql_require(
    nu < 1.0 || @ql_math.close_enough(nu, 1.0),
    "nu must be <= 1.0",
  )
  @base.ql_require(
    nu > -1.0 || @ql_math.close_enough(nu, -1.0),
    "nu must be >= -1.0",
  )
  let nu = nu.min(1.0 - @base.QL_EPSILON).max(-1.0 + @base.QL_EPSILON)
  let eta = if nu.abs() < @base.QL_EPSILON.sqrt() {
    1.0
  } else {
    // log1p keeps the inverse hyperbolic tangent accurate near zero.
    let abs_nu = nu.abs()
    abs_nu / (0.5 * @math.ln_1p(2.0 * abs_nu / (1.0 - abs_nu)))
  }
  @base.ql_require(eta >= 0.0, "eta must be non-negative")
  let h = eta.sqrt() *
    (
      choi_polynomial(choi_numerator, eta) /
      choi_polynomial(choi_denominator, eta)
    )
  (@base.M_PI / (2.0 * tte)).sqrt() * straddle_premium * h
}

///|
fn inverse_phi_tilde(target : Double) -> Double raise @base.QlError {
  @base.ql_require(target < 0.0, "inversePhiTilde requires a negative argument")
  let x = if target < -0.001882039271 {
    let g = 1.0 / (target - 0.5)
    let g2 = g * g
    let xi = (
        0.032114372355 -
        g2 * (0.016969777977 - g2 * (2.6207332461e-3 - 9.6066952861e-5 * g2))
      ) /
      (1.0 - g2 * (0.6635646938 - g2 * (0.14528712196 - 0.010472855461 * g2)))
    g * (0.3989422804014326 + xi * g * g)
  } else {
    let h = (-@math.ln(-target)).sqrt()
    (9.4883409779 - h * (9.6320903635 - h * (0.58556997323 + 2.1464093351 * h))) /
    (1.0 - h * (0.65174820867 + h * (1.5120247828 + 6.6437847132e-5 * h)))
  }
  let density = @distributions.NormalDistribution::new().evaluate(x)
  let cumulative = @distributions.MaddockCumulativeNormal::new().evaluate(x)
  let q = (cumulative + density / x - target) / density
  x +
  3.0 *
  q *
  x *
  x *
  (2.0 - q * x * (2.0 + x * x)) /
  (6.0 + q * x * (-12.0 + x * (6.0 * q + x * (-6.0 + q * x * (3.0 + x * x)))))
}

///|
/// Jaeckel's analytic inversion for implied absolute volatility.
pub fn bachelier_black_formula_implied_vol(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  tte : Double,
  bachelier_price : Double,
  discount~ : Double = 1.0,
) -> Double raise @base.QlError {
  let price = bachelier_price / discount
  if @ql_math.close_enough(strike, forward) {
    return price /
      (tte.sqrt() * @distributions.NormalDistribution::new().evaluate(0.0))
  }
  let intrinsic = (option_sign(option_type) * (forward - strike)).max(0.0)
  let time_value = price - intrinsic
  // Compare prices directly because subtraction cancels near intrinsic.
  if @ql_math.close_enough(price, intrinsic) {
    return 0.0
  }
  @base.ql_require(time_value > 0.0, "option price implies negative time value")
  let target = -(time_value / (strike - forward)).abs()
  let x = inverse_phi_tilde(target)
  ((strike - forward) / (x * tte.sqrt())).abs()
}

///|
pub fn bachelier_black_formula_std_dev_derivative(
  strike : Double,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
) -> Double raise @base.QlError {
  check_std_dev(std_dev)
  check_discount(discount)
  if std_dev == 0.0 {
    return 0.0
  }
  let d1 = (forward - strike) / std_dev
  discount * @distributions.CumulativeNormalDistribution::new().derivative(d1)
}

///|
pub fn bachelier_black_formula_asset_itm_probability(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
) -> Double raise @base.QlError {
  check_std_dev(std_dev)
  let d = (forward - strike) * option_sign(option_type)
  if std_dev == 0.0 {
    return if d > 0.0 { 1.0 } else { 0.0 }
  }
  @distributions.CumulativeNormalDistribution::new().evaluate(d / std_dev)
}

// The PlainVanillaPayoff overloads use explicit names in MoonBit.

///|
pub fn black_formula_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  black_formula(
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    std_dev,
    discount~,
    displacement~,
  )
}

///|
pub fn black_formula_forward_derivative_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  black_formula_forward_derivative(
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    std_dev,
    discount~,
    displacement~,
  )
}

///|
pub fn black_formula_implied_std_dev_approximation_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  black_price : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  black_formula_implied_std_dev_approximation(
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    black_price,
    discount~,
    displacement~,
  )
}

///|
pub fn black_formula_implied_std_dev_chambers_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  black_price : Double,
  black_atm_price : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  black_formula_implied_std_dev_chambers(
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    black_price,
    black_atm_price,
    discount~,
    displacement~,
  )
}

///|
pub fn black_formula_implied_std_dev_approximation_rs_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  black_price : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  black_formula_implied_std_dev_approximation_rs(
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    black_price,
    discount~,
    displacement~,
  )
}

///|
pub fn black_formula_implied_std_dev_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  black_price : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
  guess~ : Double = @base.null(),
  accuracy~ : Double = 1.0e-6,
  max_iterations~ : @base.Natural = 100,
) -> Double raise {
  black_formula_implied_std_dev(
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    black_price,
    discount~,
    displacement~,
    guess~,
    accuracy~,
    max_iterations~,
  )
}

///|
pub fn black_formula_implied_std_dev_li_rs_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  black_price : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
  guess~ : Double = @base.null(),
  omega~ : Double = 1.0,
  accuracy~ : Double = 1.0e-6,
  max_iterations~ : @base.Natural = 100,
) -> Double raise @base.QlError {
  black_formula_implied_std_dev_li_rs(
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    black_price,
    discount~,
    displacement~,
    guess~,
    omega~,
    accuracy~,
    max_iterations~,
  )
}

///|
pub fn black_formula_cash_itm_probability_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  std_dev : Double,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  black_formula_cash_itm_probability(
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    std_dev,
    displacement~,
  )
}

///|
pub fn black_formula_asset_itm_probability_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  std_dev : Double,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  black_formula_asset_itm_probability(
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    std_dev,
    displacement~,
  )
}

///|
pub fn black_formula_std_dev_derivative_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  black_formula_std_dev_derivative(
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    std_dev,
    discount~,
    displacement~,
  )
}

///|
pub fn black_formula_std_dev_second_derivative_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  black_formula_std_dev_second_derivative(
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    std_dev,
    discount~,
    displacement~,
  )
}

///|
pub fn bachelier_black_formula_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
) -> Double raise @base.QlError {
  bachelier_black_formula(
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    std_dev,
    discount~,
  )
}

///|
pub fn bachelier_black_formula_forward_derivative_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
) -> Double raise @base.QlError {
  bachelier_black_formula_forward_derivative(
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    std_dev,
    discount~,
  )
}

///|
pub fn bachelier_black_formula_std_dev_derivative_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
) -> Double raise @base.QlError {
  bachelier_black_formula_std_dev_derivative(
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    std_dev,
    discount~,
  )
}

///|
pub fn bachelier_black_formula_asset_itm_probability_from_payoff(
  payoff : @instruments.PlainVanillaPayoff,
  forward : Double,
  std_dev : Double,
) -> Double raise @base.QlError {
  bachelier_black_formula_asset_itm_probability(
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    forward,
    std_dev,
  )
}

///|
/// Chambers-Nawalkha approximation using an at-the-money option price.
pub fn black_formula_implied_std_dev_chambers(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  black_price : Double,
  black_atm_price : Double,
  discount~ : Double = 1.0,
  displacement~ : Double = 0.0,
) -> Double raise @base.QlError {
  check_black_parameters(strike, forward, displacement)
  check_black_price(black_price)
  @base.ql_require(black_atm_price >= 0.0, "blackAtmPrice must be non-negative")
  check_discount(discount)
  let forward = forward + displacement
  let strike = strike + displacement
  let black_price = black_price / discount
  let black_atm_price = black_atm_price / discount
  let s0 = @base.M_SQRT2 * @base.M_SQRTPI * black_atm_price / forward
  let dc = black_price - black_formula(option_type, strike, forward, s0)
  let std_dev = if @ql_math.close(dc, 0.0) {
    s0
  } else {
    let d1 = black_formula_std_dev_derivative(strike, forward, s0)
    let d2 = black_formula_std_dev_second_derivative(
      strike,
      forward,
      s0,
      discount=1.0,
      displacement=0.0,
    )
    let discriminant = d1 * d1 + 2.0 * d2 * dc
    let ds = if d2.abs() > 1.0e-10 && discriminant >= 0.0 {
      (-d1 + discriminant.sqrt()) / d2
    } else if d1.abs() > 1.0e-10 {
      dc / d1
    } else {
      0.0
    }
    s0 + ds
  }
  check_implied_std_dev(std_dev)
  std_dev
}
