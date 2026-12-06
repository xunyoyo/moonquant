// Ported from QuantLib v1.44 ql/pricingengines/americanpayoffathit.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/americanpayoffathit.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano
//
// This file is part of QuantLib, a free-software/open-source library
// for financial quantitative analysts and developers - http://quantlib.org/
//
// QuantLib is free software: you can redistribute it and/or modify it
// under the terms of the QuantLib license. You should have received a
// copy of the license along with this program; if not, please email
// <quantlib-dev@lists.sf.net>. The license is also available online at
// <https://www.quantlib.org/license.shtml>.
//
// This program is distributed in the hope that it will be useful, but WITHOUT
// ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
// FOR A PARTICULAR PURPOSE. See the license for more details.

///|
/// Analytic formula for American exercise payoff-at-hit options.
pub struct AmericanPayoffAtHit {
  k : Double
  forward : Double
  alpha : Double
  x : Double
  beta : Double
  spot : Double
  standard_deviation : Double
  d1 : Double
  d2 : Double
  d_alpha_d_d1 : Double
  d_beta_d_d2 : Double
  mu : Double
  lambda : Double
  mu_plus_lambda : Double
  mu_minus_lambda : Double
  log_h_s : Double
  in_the_money : Bool
  variance : Double
}

///|
pub fn AmericanPayoffAtHit::new(
  spot : Double,
  discount : Double,
  dividend_discount : Double,
  variance : Double,
  payoff : &@instruments.StrikedTypePayoff,
) -> AmericanPayoffAtHit raise {
  @base.ql_require(spot > 0.0, "positive spot value required")
  @base.ql_require(discount > 0.0, "positive discount required")
  @base.ql_require(
    dividend_discount > 0.0,
    "positive dividend discount required",
  )
  @base.ql_require(variance >= 0.0, "negative variance not allowed")

  let standard_deviation = variance.sqrt()
  let option_type = @instruments.TypePayoff::option_type(payoff)
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let log_h_s = @math.ln(strike / spot)
  let (mu, lambda) = if variance >= @base.QL_EPSILON {
    let mu = @math.ln(dividend_discount / discount) / variance - 0.5
    let lambda = (mu * mu - 2.0 * @math.ln(discount) / variance).sqrt()
    (mu, lambda)
  } else {
    let mu = @math.ln(dividend_discount / discount) / variance - 0.5
    let lambda = (mu * mu - 2.0 * @math.ln(discount) / variance).sqrt()
    (mu, lambda)
  }

  let (d1, d2, cum_d1, cum_d2, cum_minus_d1, cum_minus_d2, n_d1, n_d2) = if variance >=
    @base.QL_EPSILON {
    let d1 = log_h_s / standard_deviation + lambda * standard_deviation
    let d2 = d1 - 2.0 * lambda * standard_deviation
    let normal = @distributions.CumulativeNormalDistribution::new()
    (
      d1,
      d2,
      normal.evaluate(d1),
      normal.evaluate(d2),
      normal.evaluate(-d1),
      normal.evaluate(-d2),
      normal.derivative(d1),
      normal.derivative(d2),
    )
  } else {
    let cum = if log_h_s > 0.0 { 1.0 } else { 0.0 }
    (0.0, 0.0, cum, cum, 1.0 - cum, 1.0 - cum, 0.0, 0.0)
  }

  let (alpha, d_alpha_d_d1, beta, d_beta_d_d2) = match option_type {
    Call =>
      if strike > spot {
        (cum_minus_d1, -n_d1, cum_minus_d2, -n_d2)
      } else {
        (0.5, 0.0, 0.5, 0.0)
      }
    Put =>
      if strike < spot {
        (cum_d1, n_d1, cum_d2, n_d2)
      } else {
        (0.5, 0.0, 0.5, 0.0)
      }
  }

  let mu_plus_lambda = mu + lambda
  let mu_minus_lambda = mu - lambda
  let in_the_money = (option_type == Call && strike < spot) ||
    (option_type == Put && strike > spot)
  let (
    initial_forward,
    initial_x,
    initial_alpha,
    initial_d_alpha_d_d1,
    initial_beta,
    initial_d_beta_d_d2,
  ) = if in_the_money {
    (1.0, 1.0, alpha, d_alpha_d_d1, beta, d_beta_d_d2)
  } else {
    (
      @math.pow(strike / spot, mu_plus_lambda),
      @math.pow(strike / spot, mu_minus_lambda),
      alpha,
      d_alpha_d_d1,
      beta,
      d_beta_d_d2,
    )
  }
  let mut forward = initial_forward
  let mut x = initial_x
  let mut alpha = initial_alpha
  let mut d_alpha_d_d1 = initial_d_alpha_d_d1
  let mut beta = initial_beta
  let mut d_beta_d_d2 = initial_d_beta_d_d2

  if !in_the_money && variance >= @base.QL_EPSILON {
    let sign = if option_type == Call { -1.0 } else { 1.0 }
    if !forward.is_finite() {
      alpha = @math.exp(
        mu_plus_lambda * log_h_s + log_cumulative_normal(sign * d1),
      )
      d_alpha_d_d1 = sign *
        @math.exp(
          mu_plus_lambda * log_h_s -
          0.5 * d1 * d1 -
          0.5 * @math.ln(@base.M_TWOPI),
        )
      forward = 1.0
    }
    if !x.is_finite() {
      beta = @math.exp(
        mu_minus_lambda * log_h_s + log_cumulative_normal(sign * d2),
      )
      d_beta_d_d2 = sign *
        @math.exp(
          mu_minus_lambda * log_h_s -
          0.5 * d2 * d2 -
          0.5 * @math.ln(@base.M_TWOPI),
        )
      x = 1.0
    }
  }

  let payoff_kind = @instruments.StrikedTypePayoff::payoff_kind(payoff)
  let cash_probe = match option_type {
    Call => strike + 1.0
    Put => strike - 1.0
  }
  let k = match payoff_kind {
    @instruments.CashOrNothing =>
      @valuation.Payoff::evaluate(payoff, cash_probe)
    @instruments.AssetOrNothing => if in_the_money { spot } else { strike }
    _ => 0.0
  }

  {
    k,
    forward,
    alpha,
    x,
    beta,
    spot,
    standard_deviation,
    d1,
    d2,
    d_alpha_d_d1,
    d_beta_d_d2,
    mu,
    lambda,
    mu_plus_lambda,
    mu_minus_lambda,
    log_h_s,
    in_the_money,
    variance,
  }
}

///|
pub fn AmericanPayoffAtHit::value(self : AmericanPayoffAtHit) -> Double {
  self.k * (self.forward * self.alpha + self.x * self.beta)
}

///|
pub fn AmericanPayoffAtHit::delta(self : AmericanPayoffAtHit) -> Double {
  let temp_delta = -self.spot * self.standard_deviation
  let d_alpha_ds = self.d_alpha_d_d1 / temp_delta
  let d_beta_ds = self.d_beta_d_d2 / temp_delta
  let (d_forward_ds, dx_ds) = if self.in_the_money {
    (0.0, 0.0)
  } else {
    (
      -self.mu_plus_lambda * self.forward / self.spot,
      -self.mu_minus_lambda * self.x / self.spot,
    )
  }
  self.k *
  (
    d_alpha_ds * self.forward +
    self.alpha * d_forward_ds +
    d_beta_ds * self.x +
    self.beta * dx_ds
  )
}

///|
pub fn AmericanPayoffAtHit::gamma(self : AmericanPayoffAtHit) -> Double {
  let temp_delta = -self.spot * self.standard_deviation
  let d_alpha_ds = self.d_alpha_d_d1 / temp_delta
  let d_beta_ds = self.d_beta_d_d2 / temp_delta
  let d2_alpha_ds2 = -d_alpha_ds /
    self.spot *
    (1.0 - self.d1 / self.standard_deviation)
  let d2_beta_ds2 = -d_beta_ds /
    self.spot *
    (1.0 - self.d2 / self.standard_deviation)
  let (d_forward_ds, dx_ds, d2_forward_ds2, d2_x_ds2) = if self.in_the_money {
    (0.0, 0.0, 0.0, 0.0)
  } else {
    (
      -self.mu_plus_lambda * self.forward / self.spot,
      -self.mu_minus_lambda * self.x / self.spot,
      self.mu_plus_lambda *
      self.forward /
      (self.spot * self.spot) *
      (1.0 + self.mu_plus_lambda),
      self.mu_minus_lambda *
      self.x /
      (self.spot * self.spot) *
      (1.0 + self.mu_minus_lambda),
    )
  }
  self.k *
  (
    d2_alpha_ds2 * self.forward +
    2.0 * d_alpha_ds * d_forward_ds +
    self.alpha * d2_forward_ds2 +
    d2_beta_ds2 * self.x +
    2.0 * d_beta_ds * dx_ds +
    self.beta * d2_x_ds2
  )
}

///|
pub fn AmericanPayoffAtHit::rho(
  self : AmericanPayoffAtHit,
  maturity : Double,
) -> Double raise @base.QlError {
  @base.ql_require(maturity >= 0.0, "negative maturity not allowed")
  let d_alpha_dr = -self.d_alpha_d_d1 /
    (self.lambda * self.standard_deviation) *
    (1.0 + self.mu)
  let d_beta_dr = self.d_beta_d_d2 /
    (self.lambda * self.standard_deviation) *
    (1.0 + self.mu)
  let (d_forward_dr, dx_dr) = if self.in_the_money {
    (0.0, 0.0)
  } else {
    (
      self.forward *
      (1.0 + (1.0 + self.mu) / self.lambda) *
      self.log_h_s /
      self.variance,
      self.x *
      (1.0 - (1.0 + self.mu) / self.lambda) *
      self.log_h_s /
      self.variance,
    )
  }
  maturity *
  self.k *
  (
    d_alpha_dr * self.forward +
    self.alpha * d_forward_dr +
    d_beta_dr * self.x +
    self.beta * dx_dr
  )
}

///|
fn log_cumulative_normal(x : Double) -> Double raise {
  if x > -30.0 {
    @math.ln(@distributions.CumulativeNormalDistribution::new().evaluate(x))
  } else {
    let z2 = 1.0 / (x * x)
    -0.5 * x * x -
    @math.ln(-x) -
    0.5 * @math.ln(@base.M_TWOPI) +
    @math.ln(1.0 - z2 * (1.0 - z2 * (3.0 - 15.0 * z2)))
  }
}
