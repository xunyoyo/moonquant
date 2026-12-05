// Ported from QuantLib v1.44 ql/math/distributions/bivariatenormaldistribution.hpp.
// Ported from QuantLib v1.44 ql/math/distributions/bivariatenormaldistribution.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2005 Gary Kennedy
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003 StatPro Italia srl

///|
/// Drezner's 1978 approximation to the cumulative bivariate normal.
pub struct BivariateCumulativeNormalDistributionDr78 {
  priv rho : Double
  priv rho_squared : Double
}

///|
pub fn BivariateCumulativeNormalDistributionDr78::new(
  rho : Double,
) -> BivariateCumulativeNormalDistributionDr78 raise @base.QlError {
  @base.ql_require(rho >= -1.0, "rho must be >= -1.0 (\{rho} not allowed)")
  @base.ql_require(rho <= 1.0, "rho must be <= 1.0 (\{rho} not allowed)")
  { rho, rho_squared: rho * rho, }
}

///|
/// Evaluates the joint cumulative probability at `(a, b)`.
pub fn BivariateCumulativeNormalDistributionDr78::call(
  self : BivariateCumulativeNormalDistributionDr78,
  a : Double,
  b : Double,
) -> Double raise @base.QlError {
  let normal = @distributions.CumulativeNormalDistribution::new()
  let cumulative_a = normal.evaluate(a)
  let cumulative_b = normal.evaluate(b)
  let maximum_cumulative = if cumulative_a > cumulative_b {
    cumulative_a
  } else {
    cumulative_b
  }
  let minimum_cumulative = if cumulative_a < cumulative_b {
    cumulative_a
  } else {
    cumulative_b
  }
  if 1.0 - maximum_cumulative < 1.0e-15 {
    return minimum_cumulative
  }
  if minimum_cumulative < 1.0e-15 {
    return minimum_cumulative
  }

  let a1 = a / (2.0 * (1.0 - self.rho_squared)).sqrt()
  let b1 = b / (2.0 * (1.0 - self.rho_squared)).sqrt()
  let mut result = -1.0
  if a <= 0.0 && b <= 0.0 && self.rho <= 0.0 {
    let x = [0.24840615, 0.39233107, 0.21141819, 0.03324666, 0.00082485334]
    let y = [0.10024215, 0.48281397, 1.06094980, 1.77972940, 2.6697604]
    let mut sum = 0.0
    for i in 0..<5 {
      for j in 0..<5 {
        sum += x[i] *
          x[j] *
          @core_math.exp(
            a1 * (2.0 * y[i] - a1) +
            b1 * (2.0 * y[j] - b1) +
            2.0 * self.rho * (y[i] - a1) * (y[j] - b1),
          )
      }
    }
    result = (1.0 - self.rho_squared).sqrt() / @base.M_PI * sum
  } else if a <= 0.0 && b >= 0.0 && self.rho >= 0.0 {
    let opposite = BivariateCumulativeNormalDistributionDr78::new(-self.rho)
    result = cumulative_a - opposite.call(a, -b)
  } else if a >= 0.0 && b <= 0.0 && self.rho >= 0.0 {
    let opposite = BivariateCumulativeNormalDistributionDr78::new(-self.rho)
    result = cumulative_b - opposite.call(-a, b)
  } else if a >= 0.0 && b >= 0.0 && self.rho <= 0.0 {
    result = cumulative_a + cumulative_b - 1.0 + self.call(-a, -b)
  } else if a * b * self.rho > 0.0 {
    let denominator = (a * a - 2.0 * self.rho * a * b + b * b).sqrt()
    let sign_a = if a > 0.0 { 1.0 } else { -1.0 }
    let rho1 = (self.rho * a - b) * sign_a / denominator
    let first = BivariateCumulativeNormalDistributionDr78::new(rho1)
    let sign_b = if b > 0.0 { 1.0 } else { -1.0 }
    let rho2 = (self.rho * b - a) * sign_b / denominator
    let second = BivariateCumulativeNormalDistributionDr78::new(rho2)
    let delta = (1.0 - sign_a * sign_b) / 4.0
    result = first.call(a, 0.0) + second.call(b, 0.0) - delta
  } else {
    @base.ql_fail("case not handled")
  }
  result
}

///|
/// West's 2004 near double precision approximation.
pub struct BivariateCumulativeNormalDistributionWe04DP {
  priv correlation : Double
  priv cumulative_normal : @distributions.CumulativeNormalDistribution
}

///|
pub fn BivariateCumulativeNormalDistributionWe04DP::new(
  rho : Double,
) -> BivariateCumulativeNormalDistributionWe04DP raise @base.QlError {
  @base.ql_require(rho >= -1.0, "rho must be >= -1.0 (\{rho} not allowed)")
  @base.ql_require(rho <= 1.0, "rho must be <= 1.0 (\{rho} not allowed)")
  {
    correlation: rho,
    cumulative_normal: @distributions.CumulativeNormalDistribution::new(),
  }
}

///|
/// Evaluates the joint cumulative probability at `(x, y)`.
pub fn BivariateCumulativeNormalDistributionWe04DP::call(
  self : BivariateCumulativeNormalDistributionWe04DP,
  x : Double,
  y : Double,
) -> Double raise {
  let quadrature = TabulatedGaussLegendre::new()
  if self.correlation.abs() < 0.3 {
    quadrature.set_order(6)
  } else if self.correlation.abs() < 0.75 {
    quadrature.set_order(12)
  }
  let h = -x
  let mut k = -y
  let mut hk = h * k
  let mut value = 0.0
  if self.correlation.abs() < 0.925 {
    if self.correlation.abs() > 0.0 {
      let arcsine = @core_math.asin(self.correlation)
      let integrand : (Double) -> Double raise = x => {
        let sine = @core_math.sin(arcsine * (-x + 1.0) * 0.5)
        @core_math.exp(
          (sine * hk - (h * h + k * k) / 2.0) / (1.0 - sine * sine),
        )
      }
      value = quadrature.call(integrand)
      value *= arcsine * (0.25 / @base.M_PI)
    }
    value += self.cumulative_normal.evaluate(-h) *
      self.cumulative_normal.evaluate(-k)
  } else {
    if self.correlation < 0.0 {
      k *= -1.0
      hk *= -1.0
    }
    if self.correlation.abs() < 1.0 {
      let squared_complement = (1.0 - self.correlation) *
        (1.0 + self.correlation)
      let mut a = squared_complement.sqrt()
      let difference_squared = (h - k) * (h - k)
      let c = (4.0 - hk) / 8.0
      let d = (12.0 - hk) / 16.0
      let approximation_exponent = -(difference_squared / squared_complement +
        hk) /
        2.0
      if approximation_exponent > -100.0 {
        value = a *
          @core_math.exp(approximation_exponent) *
          (
            1.0 -
            c *
            (difference_squared - squared_complement) *
            (1.0 - d * difference_squared / 5.0) /
            3.0 +
            c * d * squared_complement * squared_complement / 5.0
          )
      }
      if -hk < 100.0 {
        let b = difference_squared.sqrt()
        value -= @core_math.exp(-hk / 2.0) *
          2.506628274631 *
          self.cumulative_normal.evaluate(-b / a) *
          b *
          (
            1.0 -
            c * difference_squared * (1.0 - d * difference_squared / 5.0) / 3.0
          )
      }
      a /= 2.0
      let integrand : (Double) -> Double raise = z => {
        let xs = a * (-z + 1.0) * (a * (-z + 1.0))
        let rs = (1.0 - xs).sqrt()
        let exponent = -((difference_squared / xs + hk) / 2.0)
        if exponent > -100.0 {
          a *
          @core_math.exp(exponent) *
          (
            @core_math.exp(-hk * (1.0 - rs) / (2.0 * (1.0 + rs))) / rs -
            (1.0 + c * xs * (1.0 + d * xs))
          )
        } else {
          0.0
        }
      }
      value += quadrature.call(integrand)
      value /= -2.0 * @base.M_PI
    }
    if self.correlation > 0.0 {
      let tail_at_maximum = if h > k { h } else { k }
      value += self.cumulative_normal.evaluate(-tail_at_maximum)
    } else {
      value *= -1.0
      if k > h {
        if h >= 0.0 {
          value += self.cumulative_normal.evaluate(-h) -
            self.cumulative_normal.evaluate(-k)
        } else {
          value += self.cumulative_normal.evaluate(k) -
            self.cumulative_normal.evaluate(h)
        }
      }
    }
  }
  value
}

///|
/// QuantLib's default bivariate cumulative normal implementation.
pub type BivariateCumulativeNormalDistribution = BivariateCumulativeNormalDistributionWe04DP
