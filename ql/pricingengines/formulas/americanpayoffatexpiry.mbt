// Ported from QuantLib v1.44 ql/pricingengines/americanpayoffatexpiry.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/americanpayoffatexpiry.cpp.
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
/// Analytic formula for American exercise payoff-at-expiry options.
pub struct AmericanPayoffAtExpiry {
  discount : Double
  k : Double
  x : Double
  cum_d1 : Double
  y : Double
  cum_d2 : Double
}

///|
pub fn AmericanPayoffAtExpiry::new(
  spot : Double,
  discount : Double,
  dividend_discount : Double,
  variance : Double,
  payoff : &@instruments.StrikedTypePayoff,
  knock_in~ : Bool = true,
) -> AmericanPayoffAtExpiry raise {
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
  let forward = spot * dividend_discount / discount
  let mut mu = @math.ln(dividend_discount / discount) / variance - 0.5
  let payoff_kind = @instruments.StrikedTypePayoff::payoff_kind(payoff)
  let cash_probe = match option_type {
    Call => strike + 1.0
    Put => strike - 1.0
  }
  let k = match payoff_kind {
    @instruments.CashOrNothing =>
      @valuation.Payoff::evaluate(payoff, cash_probe)
    @instruments.AssetOrNothing => {
      mu += 1.0
      forward
    }
    _ => 0.0
  }

  let log_h_s = @math.ln(strike / spot)
  let log_s_h = @math.ln(spot / strike)
  let (eta, phi) = match option_type {
    Call => (-1.0, if knock_in { 1.0 } else { -1.0 })
    Put => (1.0, if knock_in { -1.0 } else { 1.0 })
  }

  let normal = @distributions.CumulativeNormalDistribution::new()
  let (initial_cum_d1, initial_cum_d2, initial_n_d1, initial_n_d2) = if variance >=
    @base.QL_EPSILON {
    let d1 = phi * (log_s_h / standard_deviation + mu * standard_deviation)
    let d2 = eta * (log_h_s / standard_deviation + mu * standard_deviation)
    (
      normal.evaluate(d1),
      normal.evaluate(d2),
      normal.derivative(d1),
      normal.derivative(d2),
    )
  } else {
    (
      if log_s_h * phi > 0.0 {
        1.0
      } else {
        0.0
      },
      if log_h_s * eta > 0.0 {
        1.0
      } else {
        0.0
      },
      0.0,
      0.0,
    )
  }
  let mut cum_d1 = initial_cum_d1
  let mut cum_d2 = initial_cum_d2
  let mut n_d1 = initial_n_d1
  let mut n_d2 = initial_n_d2

  match option_type {
    Call =>
      if strike <= spot {
        if knock_in {
          cum_d1 = 0.5
          cum_d2 = 0.5
        } else {
          cum_d1 = 0.0
          cum_d2 = 0.0
        }
        n_d1 = 0.0
        n_d2 = 0.0
      }
    Put =>
      if strike >= spot {
        if knock_in {
          cum_d1 = 0.5
          cum_d2 = 0.5
        } else {
          cum_d1 = 0.0
          cum_d2 = 0.0
        }
        n_d1 = 0.0
        n_d2 = 0.0
      }
  }
  let _ = (n_d1, n_d2)

  let in_the_money = (option_type == Call && strike < spot) ||
    (option_type == Put && strike > spot)
  let x = 1.0
  let mut y = if in_the_money {
    1.0
  } else if cum_d2 == 0.0 {
    0.0
  } else {
    @math.pow(strike / spot, 2.0 * mu)
  }
  if !knock_in {
    y *= -1.0
  }

  { discount, k, x, cum_d1, y, cum_d2, }
}

///|
pub fn AmericanPayoffAtExpiry::value(self : AmericanPayoffAtExpiry) -> Double {
  self.discount * self.k * (self.x * self.cum_d1 + self.y * self.cum_d2)
}
