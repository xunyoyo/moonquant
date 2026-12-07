// Ported from QuantLib v1.44 ql/pricingengines/blackcalculator.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/blackcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004, 2005, 2006 Ferdinando Ametrano
// Copyright (C) 2006 StatPro Italia srl

///|
/// Black calculator state, including the protected C++ members.
pub struct BlackCalculatorBase {
  strike : Double
  forward : Double
  std_dev : Double
  discount : Double
  variance : Double
  d1 : Double
  d2 : Double
  alpha : Double
  beta : Double
  d_alpha_d_d1 : Double
  d_beta_d_d2 : Double
  n_d1 : Double
  cum_d1 : Double
  n_d2 : Double
  cum_d2 : Double
  x : Double
  dx_d_spot : Double
  dx_d_strike : Double
}

///|
/// Black 1976 option calculator.
pub struct BlackCalculator {
  base : BlackCalculatorBase
}

///|
/// Construct from an option type and strike.
pub fn BlackCalculator::new(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
) -> BlackCalculator raise {
  let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
  BlackCalculator::from_payoff(payoff, forward, std_dev, discount~)
}

///|
/// Construct from a striked payoff. The C++ overloads map to `new` and
/// `from_payoff` because MoonBit does not overload functions.
pub fn BlackCalculator::from_payoff(
  payoff : &@instruments.StrikedTypePayoff,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
) -> BlackCalculator raise {
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  @base.ql_require(strike >= 0.0, "strike must be non-negative")
  @base.ql_require(forward > 0.0, "forward must be positive")
  @base.ql_require(std_dev >= 0.0, "stdDev must be non-negative")
  @base.ql_require(discount > 0.0, "discount must be positive")

  let variance = std_dev * std_dev
  let (d1, d2, cum_d1, cum_d2, n_d1, n_d2) = if std_dev >= @base.QL_EPSILON {
    if @ql_math.close(strike, 0.0) {
      (@base.QL_MAX_REAL, @base.QL_MAX_REAL, 1.0, 1.0, 0.0, 0.0)
    } else {
      let d1 = @math.ln(forward / strike) / std_dev + 0.5 * std_dev
      let d2 = d1 - std_dev
      let normal = @distributions.CumulativeNormalDistribution::new()
      (
        d1,
        d2,
        normal.evaluate(d1),
        normal.evaluate(d2),
        normal.derivative(d1),
        normal.derivative(d2),
      )
    }
  } else if @ql_math.close(forward, strike) {
    let n = @base.M_SQRT_2 * @base.M_1_SQRTPI
    (0.0, 0.0, 0.5, 0.5, n, n)
  } else if forward > strike {
    (@base.QL_MAX_REAL, @base.QL_MAX_REAL, 1.0, 1.0, 0.0, 0.0)
  } else {
    (@base.QL_MIN_REAL, @base.QL_MIN_REAL, 0.0, 0.0, 0.0, 0.0)
  }

  let option_type = @instruments.TypePayoff::option_type(payoff)
  let (initial_alpha, initial_d_alpha_d_d1, initial_beta, initial_d_beta_d_d2) = match
    option_type {
    Call => (cum_d1, n_d1, -cum_d2, -n_d2)
    Put => (cum_d1 - 1.0, n_d1, 1.0 - cum_d2, -n_d2)
  }
  let mut alpha = initial_alpha
  let mut d_alpha_d_d1 = initial_d_alpha_d_d1
  let mut beta = initial_beta
  let mut d_beta_d_d2 = initial_d_beta_d_d2
  let mut x = strike
  let mut dx_d_strike = 1.0

  match @instruments.StrikedTypePayoff::payoff_kind(payoff) {
    @instruments.PlainVanilla => ()
    @instruments.CashOrNothing => {
      alpha = 0.0
      d_alpha_d_d1 = 0.0
      // Choose an in-the-money price even when adding one would round to strike.
      x = @valuation.Payoff::evaluate(
        payoff,
        if option_type == Call {
          2.0 * strike + 1.0
        } else {
          -1.0
        },
      )
      dx_d_strike = 0.0
      match option_type {
        Call => {
          beta = cum_d2
          d_beta_d_d2 = n_d2
        }
        Put => {
          beta = 1.0 - cum_d2
          d_beta_d_d2 = -n_d2
        }
      }
    }
    @instruments.AssetOrNothing => {
      beta = 0.0
      d_beta_d_d2 = 0.0
      match option_type {
        Call => {
          alpha = cum_d1
          d_alpha_d_d1 = n_d1
        }
        Put => {
          alpha = 1.0 - cum_d1
          d_alpha_d_d1 = -n_d1
        }
      }
    }
    @instruments.Gap => {
      x = match @instruments.StrikedTypePayoff::second_strike(payoff) {
        Some(second_strike) => second_strike
        None => @base.ql_fail("gap payoff requires a second strike")
      }
      dx_d_strike = 0.0
    }
    _ =>
      @base.ql_fail(
        "unsupported payoff type: " + @valuation.Payoff::name(payoff),
      )
  }

  {
    base: {
      strike,
      forward,
      std_dev,
      discount,
      variance,
      d1,
      d2,
      alpha,
      beta,
      d_alpha_d_d1,
      d_beta_d_d2,
      n_d1,
      cum_d1,
      n_d2,
      cum_d2,
      x,
      dx_d_spot: 0.0,
      dx_d_strike,
    },
  }
}

///|
pub fn BlackCalculator::base(self : BlackCalculator) -> BlackCalculatorBase {
  self.base
}

///|
pub fn BlackCalculator::alpha(self : BlackCalculator) -> Double {
  self.base.alpha
}

///|
pub fn BlackCalculator::beta(self : BlackCalculator) -> Double {
  self.base.beta
}

///|
pub fn BlackCalculator::value(self : BlackCalculator) -> Double {
  self.base.discount *
  (self.base.forward * self.base.alpha + self.base.x * self.base.beta)
}

///|
fn BlackCalculatorBase::zero_volatility_delta(
  self : BlackCalculatorBase,
) -> Double {
  // QuantLib selects the zero-volatility branch using the payoff's alpha.
  if @ql_math.close(self.forward, self.strike) {
    if self.alpha >= 0.0 {
      0.5
    } else {
      -0.5
    }
  } else if self.forward > self.strike {
    if self.alpha >= 0.0 {
      1.0
    } else {
      0.0
    }
  } else if self.alpha >= 0.0 {
    0.0
  } else {
    -1.0
  }
}

///|
pub fn BlackCalculator::delta_forward(self : BlackCalculator) -> Double {
  if self.base.std_dev <= @base.QL_EPSILON {
    let delta = self.base.zero_volatility_delta()
    if delta == 0.0 {
      0.0
    } else {
      self.base.discount * delta
    }
  } else {
    let temp = self.base.std_dev * self.base.forward
    let d_alpha_d_forward = self.base.d_alpha_d_d1 / temp
    let d_beta_d_forward = self.base.d_beta_d_d2 / temp
    let result = d_alpha_d_forward * self.base.forward +
      self.base.alpha +
      d_beta_d_forward * self.base.x
    self.base.discount * result
  }
}

///|
pub fn BlackCalculator::delta(
  self : BlackCalculator,
  spot : Double,
) -> Double raise @base.QlError {
  @base.ql_require(spot > 0.0, "positive spot value required")
  let forward_ds = self.base.forward / spot
  if self.base.std_dev <= @base.QL_EPSILON {
    let delta = self.base.zero_volatility_delta()
    if delta == 0.0 {
      0.0
    } else {
      self.base.discount * delta * forward_ds
    }
  } else {
    let temp = self.base.std_dev * spot
    let d_alpha_ds = self.base.d_alpha_d_d1 / temp
    let d_beta_ds = self.base.d_beta_d_d2 / temp
    let result = d_alpha_ds * self.base.forward +
      self.base.alpha * forward_ds +
      d_beta_ds * self.base.x +
      self.base.beta * self.base.dx_d_spot
    self.base.discount * result
  }
}

///|
pub fn BlackCalculator::elasticity_forward(self : BlackCalculator) -> Double {
  black_elasticity_value(self.value(), self.delta_forward(), self.base.forward)
}

///|
pub fn BlackCalculator::elasticity(
  self : BlackCalculator,
  spot : Double,
) -> Double raise @base.QlError {
  black_elasticity_value(self.value(), self.delta(spot), spot)
}

///|
fn black_elasticity_value(
  value : Double,
  delta : Double,
  underlying : Double,
) -> Double {
  if value > @base.QL_EPSILON {
    delta / value * underlying
  } else if delta.abs() < @base.QL_EPSILON {
    0.0
  } else if delta > 0.0 {
    @base.QL_MAX_REAL
  } else {
    @base.QL_MIN_REAL
  }
}

///|
pub fn BlackCalculator::gamma_forward(self : BlackCalculator) -> Double {
  if self.base.std_dev <= @base.QL_EPSILON {
    0.0
  } else {
    let temp = self.base.std_dev * self.base.forward
    let d_alpha_d_forward = self.base.d_alpha_d_d1 / temp
    let d_beta_d_forward = self.base.d_beta_d_d2 / temp
    let d2_alpha_d_forward2 = -d_alpha_d_forward /
      self.base.forward *
      (1.0 + self.base.d1 / self.base.std_dev)
    let d2_beta_d_forward2 = -d_beta_d_forward /
      self.base.forward *
      (1.0 + self.base.d2 / self.base.std_dev)
    let result = d2_alpha_d_forward2 * self.base.forward +
      2.0 * d_alpha_d_forward +
      d2_beta_d_forward2 * self.base.x
    self.base.discount * result
  }
}

///|
pub fn BlackCalculator::gamma(
  self : BlackCalculator,
  spot : Double,
) -> Double raise @base.QlError {
  @base.ql_require(spot > 0.0, "positive spot value required")
  if self.base.std_dev <= @base.QL_EPSILON {
    0.0
  } else {
    let forward_ds = self.base.forward / spot
    let temp = self.base.std_dev * spot
    let d_alpha_ds = self.base.d_alpha_d_d1 / temp
    let d_beta_ds = self.base.d_beta_d_d2 / temp
    let d2_alpha_ds2 = -d_alpha_ds /
      spot *
      (1.0 + self.base.d1 / self.base.std_dev)
    let d2_beta_ds2 = -d_beta_ds /
      spot *
      (1.0 + self.base.d2 / self.base.std_dev)
    let result = d2_alpha_ds2 * self.base.forward +
      2.0 * d_alpha_ds * forward_ds +
      d2_beta_ds2 * self.base.x +
      2.0 * d_beta_ds * self.base.dx_d_spot
    self.base.discount * result
  }
}

///|
pub fn BlackCalculator::theta(
  self : BlackCalculator,
  spot : Double,
  maturity : Double,
) -> Double raise @base.QlError {
  @base.ql_require(maturity >= 0.0, "maturity must be non-negative")
  if @ql_math.close(maturity, 0.0) {
    0.0
  } else {
    -(@math.ln(self.base.discount) * self.value() +
    @math.ln(self.base.forward / spot) * spot * self.delta(spot) +
    0.5 * self.base.variance * spot * spot * self.gamma(spot)) /
    maturity
  }
}

///|
pub fn BlackCalculator::theta_per_day(
  self : BlackCalculator,
  spot : Double,
  maturity : Double,
) -> Double raise @base.QlError {
  self.theta(spot, maturity) / 365.0
}

///|
pub fn BlackCalculator::vega(
  self : BlackCalculator,
  maturity : Double,
) -> Double raise @base.QlError {
  @base.ql_require(maturity >= 0.0, "negative maturity not allowed")
  if self.base.std_dev <= @base.QL_EPSILON {
    0.0
  } else {
    let temp = @math.ln(self.base.strike / self.base.forward) /
      self.base.variance
    let d_alpha_d_sigma = self.base.d_alpha_d_d1 * (temp + 0.5)
    let d_beta_d_sigma = self.base.d_beta_d_d2 * (temp - 0.5)
    let result = d_alpha_d_sigma * self.base.forward +
      d_beta_d_sigma * self.base.x
    self.base.discount * maturity.sqrt() * result
  }
}

///|
pub fn BlackCalculator::rho(
  self : BlackCalculator,
  maturity : Double,
) -> Double raise @base.QlError {
  @base.ql_require(maturity >= 0.0, "negative maturity not allowed")
  if self.base.std_dev <= @base.QL_EPSILON {
    maturity * (self.delta_forward() * self.base.forward - self.value())
  } else {
    let d_alpha_dr = self.base.d_alpha_d_d1 / self.base.std_dev
    let d_beta_dr = self.base.d_beta_d_d2 / self.base.std_dev
    let temp = d_alpha_dr * self.base.forward +
      self.base.alpha * self.base.forward +
      d_beta_dr * self.base.x
    maturity * (self.base.discount * temp - self.value())
  }
}

///|
pub fn BlackCalculator::dividend_rho(
  self : BlackCalculator,
  maturity : Double,
) -> Double raise @base.QlError {
  @base.ql_require(maturity >= 0.0, "negative maturity not allowed")
  if self.base.std_dev <= @base.QL_EPSILON {
    let delta_forward = self.delta_forward() / self.base.discount
    -maturity * self.base.discount * delta_forward * self.base.forward
  } else {
    let d_alpha_dq = -self.base.d_alpha_d_d1 / self.base.std_dev
    let d_beta_dq = -self.base.d_beta_d_d2 / self.base.std_dev
    let temp = d_alpha_dq * self.base.forward -
      self.base.alpha * self.base.forward +
      d_beta_dq * self.base.x
    maturity * self.base.discount * temp
  }
}

///|
pub fn BlackCalculator::itm_cash_probability(self : BlackCalculator) -> Double {
  self.base.cum_d2
}

///|
pub fn BlackCalculator::itm_asset_probability(self : BlackCalculator) -> Double {
  self.base.cum_d1
}

///|
pub fn BlackCalculator::strike_sensitivity(self : BlackCalculator) -> Double {
  if self.base.std_dev <= @base.QL_EPSILON {
    if @ql_math.close(self.base.forward, self.base.strike) {
      self.base.discount * (if self.base.alpha >= 0.0 { -0.5 } else { 0.5 })
    } else if self.base.forward > self.base.strike {
      self.base.discount * (if self.base.alpha >= 0.0 { -1.0 } else { 0.0 })
    } else {
      self.base.discount * (if self.base.alpha >= 0.0 { -0.0 } else { 1.0 })
    }
  } else {
    let temp = self.base.std_dev * self.base.strike
    let d_alpha_d_strike = -self.base.d_alpha_d_d1 / temp
    let d_beta_d_strike = -self.base.d_beta_d_d2 / temp
    let result = d_alpha_d_strike * self.base.forward +
      d_beta_d_strike * self.base.x +
      self.base.beta * self.base.dx_d_strike
    self.base.discount * result
  }
}

///|
pub fn BlackCalculator::strike_gamma(self : BlackCalculator) -> Double {
  if self.base.std_dev <= @base.QL_EPSILON {
    0.0
  } else {
    let temp = self.base.std_dev * self.base.strike
    let d_alpha_d_strike = -self.base.d_alpha_d_d1 / temp
    let d_beta_d_strike = -self.base.d_beta_d_d2 / temp
    let d2_alpha_d_strike2 = -d_alpha_d_strike /
      self.base.strike *
      (1.0 - self.base.d1 / self.base.std_dev)
    let d2_beta_d_strike2 = -d_beta_d_strike /
      self.base.strike *
      (1.0 - self.base.d2 / self.base.std_dev)
    let result = d2_alpha_d_strike2 * self.base.forward +
      d2_beta_d_strike2 * self.base.x +
      2.0 * d_beta_d_strike * self.base.dx_d_strike
    self.base.discount * result
  }
}

///|
pub fn BlackCalculator::vanna(
  self : BlackCalculator,
  spot : Double,
  maturity : Double,
) -> Double raise @base.QlError {
  @base.ql_require(spot > 0.0, "positive spot value required")
  @base.ql_require(maturity >= 0.0, "negative maturity not allowed")
  if self.base.std_dev <= @base.QL_EPSILON {
    0.0
  } else {
    -self.base.d2 / (spot * self.base.std_dev) * self.vega(maturity)
  }
}

///|
pub fn BlackCalculator::volga(
  self : BlackCalculator,
  maturity : Double,
) -> Double raise @base.QlError {
  @base.ql_require(maturity >= 0.0, "negative maturity not allowed")
  if self.base.std_dev <= @base.QL_EPSILON {
    0.0
  } else {
    self.vega(maturity) * self.base.d1 * self.base.d2 / self.base.std_dev
  }
}
