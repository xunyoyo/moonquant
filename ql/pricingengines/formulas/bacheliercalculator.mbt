// Ported from QuantLib v1.44 ql/pricingengines/bacheliercalculator.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/bacheliercalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004, 2005 Ferdinando Ametrano
// Copyright (C) 2006 StatPro Italia srl

///|
/// Bachelier calculator state, including the protected members of the C++ class.
pub struct BachelierCalculatorBase {
  strike : Double
  forward : Double
  std_dev : Double
  discount : Double
  variance : Double
  d : Double
  alpha : Double
  beta : Double
  d_alpha_d_d : Double
  d_beta_d_d : Double
  n_d : Double
  cum_d : Double
  x : Double
  dx_d_strike : Double
  dx_d_spot : Double
}

///|
/// The Bachelier pricing formula and its sensitivities.
pub struct BachelierCalculator {
  base : BachelierCalculatorBase
}

///|
/// Construct from an option type and strike.
pub fn BachelierCalculator::new(
  option_type : @valuation.OptionType,
  strike : Double,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
) -> BachelierCalculator raise {
  let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
  BachelierCalculator::from_payoff(payoff, forward, std_dev, discount~)
}

///|
/// Construct from a striked payoff. The C++ overloads are represented by
/// `new` and `from_payoff` because MoonBit does not overload functions.
pub fn BachelierCalculator::from_payoff(
  payoff : &@instruments.StrikedTypePayoff,
  forward : Double,
  std_dev : Double,
  discount~ : Double = 1.0,
) -> BachelierCalculator raise {
  @base.ql_require(std_dev >= 0.0, "stdDev must be non-negative")
  @base.ql_require(discount > 0.0, "discount must be positive")

  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let variance = std_dev * std_dev
  let (d, cum_d, n_d) = if std_dev >= @base.QL_EPSILON {
    let d = (forward - strike) / std_dev
    let normal = @distributions.CumulativeNormalDistribution::new()
    (d, normal.evaluate(d), normal.derivative(d))
  } else if @ql_math.close(forward, strike) {
    (0.0, 0.5, @base.M_SQRT_2 * @base.M_1_SQRTPI)
  } else if forward > strike {
    (@base.QL_MAX_REAL, 1.0, 0.0)
  } else {
    (@base.QL_MIN_REAL, 0.0, 0.0)
  }

  let option_type = @instruments.TypePayoff::option_type(payoff)
  let (initial_alpha, initial_d_alpha_d_d, initial_beta, initial_d_beta_d_d) = match
    option_type {
    Call => (cum_d, n_d, -cum_d, -n_d)
    Put => (cum_d - 1.0, n_d, 1.0 - cum_d, -n_d)
  }
  let mut alpha = initial_alpha
  let mut d_alpha_d_d = initial_d_alpha_d_d
  let mut beta = initial_beta
  let mut d_beta_d_d = initial_d_beta_d_d
  let mut x = strike
  let mut dx_d_strike = 1.0

  match @instruments.StrikedTypePayoff::payoff_kind(payoff) {
    @instruments.PlainVanilla => ()
    @instruments.CashOrNothing => {
      alpha = 0.0
      d_alpha_d_d = 0.0
      x = @valuation.Payoff::evaluate(
        payoff,
        if option_type == Call {
          strike + 1.0
        } else {
          strike - 1.0
        },
      )
      dx_d_strike = 0.0
      match option_type {
        Call => {
          beta = cum_d
          d_beta_d_d = n_d
        }
        Put => {
          beta = 1.0 - cum_d
          d_beta_d_d = -n_d
        }
      }
    }
    @instruments.AssetOrNothing => {
      beta = 0.0
      d_beta_d_d = 0.0
      match option_type {
        Call => {
          alpha = cum_d
          d_alpha_d_d = n_d
        }
        Put => {
          alpha = 1.0 - cum_d
          d_alpha_d_d = -n_d
        }
      }
    }
    @instruments.Gap => {
      let at_strike = @valuation.Payoff::evaluate(payoff, strike)
      x = if option_type == Call {
        strike - at_strike
      } else {
        strike + at_strike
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
      d,
      alpha,
      beta,
      d_alpha_d_d,
      d_beta_d_d,
      n_d,
      cum_d,
      x,
      dx_d_strike,
      dx_d_spot: 0.0,
    },
  }
}

///|
pub fn BachelierCalculator::base(
  self : BachelierCalculator,
) -> BachelierCalculatorBase {
  self.base
}

///|
pub fn BachelierCalculator::alpha(self : BachelierCalculator) -> Double {
  self.base.alpha
}

///|
pub fn BachelierCalculator::beta(self : BachelierCalculator) -> Double {
  self.base.beta
}

///|
pub fn BachelierCalculator::value(self : BachelierCalculator) -> Double {
  let intrinsic = self.base.forward - self.base.strike
  let time_value = if self.base.std_dev > @base.QL_EPSILON {
    self.base.std_dev * self.base.n_d
  } else {
    0.0
  }
  let result = if self.base.alpha >= 0.0 {
    intrinsic * self.base.cum_d + time_value
  } else {
    -intrinsic * (1.0 - self.base.cum_d) + time_value
  }
  self.base.discount * result.max(0.0)
}

///|
pub fn BachelierCalculator::delta_forward(self : BachelierCalculator) -> Double {
  if self.base.alpha >= 0.0 {
    self.base.discount * self.base.cum_d
  } else {
    self.base.discount * (self.base.cum_d - 1.0)
  }
}

///|
pub fn BachelierCalculator::delta(
  self : BachelierCalculator,
  spot : Double,
) -> Double {
  self.delta_forward() * self.base.forward / spot
}

///|
pub fn BachelierCalculator::elasticity_forward(
  self : BachelierCalculator,
) -> Double {
  elasticity_value(self.value(), self.delta_forward(), self.base.forward)
}

///|
pub fn BachelierCalculator::elasticity(
  self : BachelierCalculator,
  spot : Double,
) -> Double {
  elasticity_value(self.value(), self.delta(spot), spot)
}

///|
fn elasticity_value(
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
pub fn BachelierCalculator::gamma_forward(self : BachelierCalculator) -> Double {
  if self.base.std_dev <= @base.QL_EPSILON {
    0.0
  } else {
    self.base.discount * self.base.n_d / self.base.std_dev
  }
}

///|
pub fn BachelierCalculator::gamma(
  self : BachelierCalculator,
  spot : Double,
) -> Double {
  if self.base.std_dev <= @base.QL_EPSILON {
    0.0
  } else {
    let forward_ds = self.base.forward / spot
    self.base.discount *
    self.base.n_d /
    self.base.std_dev *
    forward_ds *
    forward_ds
  }
}

///|
pub fn BachelierCalculator::theta(
  self : BachelierCalculator,
  spot : Double,
  maturity : Double,
) -> Double raise @base.QlError {
  @base.ql_require(maturity >= 0.0, "maturity must be non-negative")
  if @ql_math.close(maturity, 0.0) {
    0.0
  } else {
    -(@math.ln(self.base.discount) * self.value() +
    @math.ln(self.base.forward / spot) * spot * self.delta(spot) +
    0.5 * self.base.variance * self.gamma(spot)) /
    maturity
  }
}

///|
pub fn BachelierCalculator::theta_per_day(
  self : BachelierCalculator,
  spot : Double,
  maturity : Double,
) -> Double raise @base.QlError {
  self.theta(spot, maturity) / 365.0
}

///|
pub fn BachelierCalculator::vega(
  self : BachelierCalculator,
  maturity : Double,
) -> Double raise @base.QlError {
  @base.ql_require(maturity >= 0.0, "negative maturity not allowed")
  if maturity <= @base.QL_EPSILON || self.base.std_dev <= @base.QL_EPSILON {
    0.0
  } else {
    self.base.discount * maturity.sqrt() * self.base.n_d
  }
}

///|
pub fn BachelierCalculator::rho(
  self : BachelierCalculator,
  maturity : Double,
) -> Double raise @base.QlError {
  @base.ql_require(maturity >= 0.0, "negative maturity not allowed")
  maturity * (self.delta_forward() * self.base.forward - self.value())
}

///|
pub fn BachelierCalculator::dividend_rho(
  self : BachelierCalculator,
  maturity : Double,
) -> Double raise @base.QlError {
  @base.ql_require(maturity >= 0.0, "negative maturity not allowed")
  let delta_forward = if self.base.alpha >= 0.0 {
    self.base.cum_d
  } else {
    self.base.cum_d - 1.0
  }
  -maturity * self.base.discount * delta_forward * self.base.forward
}

///|
pub fn BachelierCalculator::itm_cash_probability(
  self : BachelierCalculator,
) -> Double {
  if self.base.alpha >= 0.0 {
    self.base.cum_d
  } else {
    1.0 - self.base.cum_d
  }
}

///|
pub fn BachelierCalculator::itm_asset_probability(
  self : BachelierCalculator,
) -> Double {
  if self.base.alpha >= 0.0 {
    self.base.cum_d
  } else {
    1.0 - self.base.cum_d
  }
}

///|
pub fn BachelierCalculator::strike_sensitivity(
  self : BachelierCalculator,
) -> Double {
  if self.base.alpha >= 0.0 {
    -self.base.discount * self.base.cum_d
  } else {
    self.base.discount * (1.0 - self.base.cum_d)
  }
}

///|
pub fn BachelierCalculator::strike_gamma(self : BachelierCalculator) -> Double {
  if self.base.std_dev <= @base.QL_EPSILON {
    0.0
  } else {
    self.base.discount * self.base.n_d / self.base.std_dev
  }
}

///|
pub fn BachelierCalculator::vanna(
  self : BachelierCalculator,
  maturity : Double,
) -> Double {
  if maturity <= @base.QL_EPSILON || self.base.std_dev <= @base.QL_EPSILON {
    0.0
  } else {
    -self.base.d * self.base.n_d * maturity.sqrt() / self.base.std_dev
  }
}

///|
pub fn BachelierCalculator::volga(
  self : BachelierCalculator,
  maturity : Double,
) -> Double {
  if maturity <= @base.QL_EPSILON || self.base.std_dev <= @base.QL_EPSILON {
    0.0
  } else {
    self.base.d *
    self.base.d /
    self.base.std_dev *
    self.base.discount *
    maturity.sqrt() *
    self.base.n_d
  }
}
