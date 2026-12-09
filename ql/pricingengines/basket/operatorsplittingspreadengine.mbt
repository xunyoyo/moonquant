// Ported from QuantLib v1.44 ql/pricingengines/basket/operatorsplittingspreadengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/operatorsplittingspreadengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2024 Klaus Spanderen

///|
pub(all) enum Order {
  First
  Second
}

///|
/// Analytic operator-splitting approximation for European spread options.
pub struct OperatorSplittingSpreadEngine {
  priv base : SpreadBlackScholesVanillaEngineBase
  // Protected in QuantLib (K0016).
  order : Order
}

///|
pub fn OperatorSplittingSpreadEngine::new(
  process1 : @equity.GeneralizedBlackScholesProcess,
  process2 : @equity.GeneralizedBlackScholesProcess,
  correlation : Double,
  order~ : Order = Second,
) -> Self raise @base.QlError {
  {
    base: SpreadBlackScholesVanillaEngineBase::new(
      process1, process2, correlation,
    ),
    order,
  }
}

///|
pub impl @observe.Observable for OperatorSplittingSpreadEngine with fn node(
  self,
) {
  @observe.Observable::node(self.base.core)
}

///|
pub impl @valuation.AbstractPricingEngine for OperatorSplittingSpreadEngine with fn reset(
  self,
) {
  self.base.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for OperatorSplittingSpreadEngine with fn calculate(
  self,
) raise {
  SpreadBlackScholesVanillaEngine::calculate_from_arguments(self)
}

///|
pub impl @options.BasketOptionEngine for OperatorSplittingSpreadEngine with fn core(
  self,
) {
  self.base.core
}

///|
pub impl SpreadBlackScholesVanillaEngine for OperatorSplittingSpreadEngine with fn spread_base(
  self,
) {
  self.base
}

///|
pub impl SpreadBlackScholesVanillaEngine for OperatorSplittingSpreadEngine with fn calculate_spread(
  self,
  f1,
  f2,
  k,
  option_type,
  variance1,
  variance2,
  discount,
) raise {
  let rho = self.base.correlation
  let vol1 = variance1.sqrt()
  let vol2 = variance2.sqrt()
  let r2 = f2 + k
  let sig2 = vol2 * f2 / r2
  let sig_m = (variance1 + sig2 * (sig2 - 2.0 * rho * vol1)).sqrt()
  let d1 = (@math.ln(f1) - @math.ln(r2)) / sig_m + 0.5 * sig_m
  let d2 = d1 - sig_m
  let normal = @distributions.CumulativeNormalDistribution::new()
  let kirk_call = discount *
    (f1 * normal.evaluate(d1) - r2 * normal.evaluate(d2))
  let vs = vol2 / (sig_m * sig_m)
  let rs = @ql_math.squared(rho * vol1 - sig2)
  let density = @distributions.NormalDistribution::new().evaluate(d2)
  let first_correction = -sig2 *
    sig2 *
    k *
    discount *
    density *
    vs *
    (
      -d2 * rs / sig2 -
      0.5 * vs * sig_m * k / r2 * (rs * d1 * d2 + (1.0 - rho * rho) * variance1)
    )
  let first_order = kirk_call + 0.5 * first_correction
  let call_price = match self.order {
    First => first_order
    Second => {
      let r1 = f1 / r2
      let second_correction = if rs < @math.pow(@base.QL_EPSILON, 0.625) {
        splitting_second_correction_limit(r1, r2, k, vol1, vol2)
      } else {
        splitting_second_correction(r1, r2, f2, k, vol1, vol2, rho, discount)
      }
      first_order + 0.125 * second_correction
    }
  }
  if option_type == @valuation.Call {
    call_price
  } else {
    call_price - discount * (f1 - f2 - k)
  }
}

///|
// QuantLib uses this limit when the general correction's squared denominator is near zero.
fn splitting_second_correction_limit(
  r1 : Double,
  r2 : Double,
  k : Double,
  vol1 : Double,
  vol2 : Double,
) -> Double {
  let vol12 = vol1 * vol1
  let vol22 = vol2 * vol2
  let vol24 = vol22 * vol22
  let vol26 = vol22 * vol24
  let k2 = k * k
  let r22 = r2 * r2
  let r24 = r22 * r22
  let km_r22 = @ql_math.squared(k - r2)
  let ln_r1 = @math.ln(r1)
  let numerator = -0.0625 *
    (
      k2 *
      km_r22 *
      vol26 *
      (
        -8.0 * r22 * r24 * (7.0 * k2 - 7.0 * k * r2 + r22) * vol12 * vol12 +
        km_r22 *
        r24 *
        vol12 *
        (-112.0 * k * r2 + 16.0 * r22 + k2 * (124.0 + 3.0 * vol12)) *
        vol22 -
        2.0 *
        km_r22 *
        km_r22 *
        r22 *
        (-28.0 * k * r2 + 4.0 * r22 + k2 * (34.0 + 3.0 * vol12)) *
        vol24 +
        3.0 * k2 * km_r22 * km_r22 * km_r22 * vol26 -
        4.0 *
        k *
        (k - r2) *
        r24 *
        ln_r1 *
        (
          -4.0 * r22 * vol12 +
          4.0 * km_r22 * vol22 +
          3.0 * k * (k - r2) * vol22 * ln_r1
        )
      )
    )
  let exponent = @ql_math.squared(
      -(r22 * vol12) + km_r22 * vol22 + 2.0 * r22 * ln_r1,
    ) /
    (8.0 * r24 * vol12 - 8.0 * km_r22 * r22 * vol22)
  numerator /
  (
    @math.exp(exponent) *
    @base.M_SQRTPI *
    @base.M_SQRT2 *
    r22 *
    r24 *
    r2 *
    @ql_math.squared(r22 * vol12 - km_r22 * vol22) *
    (vol12 - km_r22 * vol22 / r22).sqrt()
  )
}

///|
// Analytic second application of Lo's differential operator. The intermediates
// follow the notation and evaluation order of the QuantLib formula.
fn splitting_second_correction(
  r1 : Double,
  r2 : Double,
  f2 : Double,
  k : Double,
  vol1 : Double,
  vol2 : Double,
  rho : Double,
  discount : Double,
) -> Double {
  let vol12 = vol1 * vol1
  let vol22 = vol2 * vol2
  let vol23 = vol22 * vol2
  let f22 = f2 * f2
  let f23 = f22 * f2
  let f24 = f22 * f22
  let ir2 = 1.0 / r2
  let ir22 = ir2 * ir2
  let ir23 = ir22 * ir2
  let ir24 = ir22 * ir22
  let a = vol12 - 2.0 * f2 * ir2 * rho * vol1 * vol2 + f22 * ir22 * vol22
  let a2 = a * a
  let b = a / 2.0 + @math.ln(r1)
  let b2 = b * b
  let c = a.sqrt()
  let d = b / c
  let e = rho * vol1 - f2 * ir2 * vol2
  let e2 = e * e
  let f = d - c
  let g = -2.0 * ir2 * rho * vol1 * vol2 +
    2.0 * f2 * ir22 * rho * vol1 * vol2 +
    2.0 * f2 * ir22 * vol22 -
    2.0 * f22 * ir23 * vol22
  let h = rho * rho
  let j = 1.0 - h
  let iat = 1.0 / c
  let l = b * iat - c
  let m = f * (1.0 - r2 * rho * vol1 / (f2 * vol2)) -
    e * ir2 * k * (d * l + j * vol12 / (e * e)) * vol2 / (2.0 * c)
  let n = iat * (1.0 - r2 * rho * vol1 / (f2 * vol2)) / r1 -
    e * ir2 * k * (f * iat / r1 + b / (a * r1)) * vol2 / (2.0 * c)
  let o = discount * @math.exp(-0.5 * f * f)
  let p = d * l + j * vol12 / (e * e)
  let q = -2.0 * j * vol12 * (-(ir2 * vol2) + f2 * ir22 * vol2) / (e * e * e)
  let s = q -
    b2 * g / (2.0 * a2) -
    b * f * g / (2.0 * a * c) +
    f * g / (2.0 * c)
  let u = f * (-(rho * vol1 / (f2 * vol2)) + r2 * rho * vol1 / (f22 * vol2))
  let v = -0.5 * (b * g * (1.0 - r2 * rho * vol1 / (f2 * vol2))) / (a * c)
  let w = 3.0 * g * g / (4.0 * a2 * c) -
    (
      4.0 * ir22 * rho * vol1 * vol2 -
      4.0 * f2 * ir23 * rho * vol1 * vol2 +
      2.0 * ir22 * vol22 -
      8.0 * f2 * ir23 * vol22 +
      6.0 * f22 * ir24 * vol22
    ) /
    (2.0 * a * c)
  let x = u +
    v +
    e * g * ir2 * k * p * vol2 / (4.0 * a * c) +
    e * ir22 * k * p * vol2 / (2.0 * c) -
    e * ir2 * k * s * vol2 / (2.0 * c) -
    ir2 * k * p * vol2 * (-(ir2 * vol2) + f2 * ir22 * vol2) / (2.0 * c)
  let y = (4.0 * ir22 - 4.0 * f2 * ir23) * rho * vol1 * vol2 +
    (2.0 * ir22 - 8.0 * f2 * ir23 + 6.0 * f22 * ir24) * vol22
  let z = 4.0 * ir22 * rho * vol1 * vol2 -
    4.0 * f2 * ir23 * rho * vol1 * vol2 +
    2.0 * ir22 * vol22 -
    8.0 * f2 * ir23 * vol22 +
    6.0 * f22 * ir24 * vol22

  let term1 = -2.0 *
    c *
    b2 *
    e2 *
    e *
    (-1.0 + f * f) *
    f23 *
    f24 *
    g *
    g *
    ir22 *
    m *
    vol23
  let term2 = 2.0 *
    b2 *
    e2 *
    e2 *
    f23 *
    f24 *
    g *
    g *
    ir2 *
    ir22 *
    k *
    vol22 *
    vol22
  let term3 = 2.0 *
    a *
    b *
    e2 *
    e *
    f23 *
    f22 *
    g *
    ir22 *
    vol2 *
    (-8.0 * e2 * f2 * ir2 * k * vol22 + 7.0 * f * f22 * g * m * vol22)
  let term4 = a *
    c *
    e2 *
    e *
    f23 *
    f22 *
    g *
    ir22 *
    vol2 *
    (
      4.0 *
      e *
      f2 *
      vol2 *
      (-2.0 * b * (-1.0 + f * f) * m + e * f * ir2 * k * vol2) +
      f22 *
      g *
      (16.0 * m + e * (2.0 * f + 3.0 * b * iat) * ir2 * k * vol2) *
      vol22
    )
  let term5 = 4.0 *
    a2 *
    a *
    c *
    e2 *
    (
      e2 *
      f22 *
      vol2 *
      (
        4.0 * f22 * iat * ir22 * r2 * rho * vol1 +
        8.0 * f23 * ir22 * n * r1 * vol2 -
        4.0 * f24 * 3.0 * ir23 * n * r1 * vol2 -
        f23 * ir22 * (4.0 * iat * rho * vol1 + f22 * ir2 * k * p * vol23 * w)
      ) +
      4.0 *
      f23 *
      f22 *
      vol22 *
      vol22 *
      (
        ir22 * (-2.0 * f2 * ir2 + 3.0 * f22 * ir22) * m +
        f22 * (2.0 * ir2 - 3.0 * f2 * ir22) * ir23 * m +
        f22 * ir22 * (-ir2 + f2 * ir22) * x
      ) +
      2.0 *
      e *
      f22 *
      (
        2.0 * f24 * f2 * ir24 * n * r1 * vol23 +
        2.0 * f * f2 * f22 * ir22 * rho * vol1 * vol22 -
        2.0 * f * f22 * ir22 * r2 * rho * vol1 * vol22 -
        b * f24 * ir22 * r2 * rho * vol1 * vol22 * w -
        2.0 *
        f24 *
        vol2 *
        (
          ir23 * n * r1 * vol22 +
          4.0 * ir23 * m * vol22 -
          2.0 * ir22 * vol22 * x
        ) +
        f23 *
        (
          2.0 * ir22 * m * vol23 +
          6.0 * f22 * ir24 * m * vol23 +
          b * f22 * ir22 * vol23 * w -
          4.0 * f22 * ir23 * vol23 * x
        )
      )
    )
  let term6 = 2.0 *
    a2 *
    c *
    e2 *
    f23 *
    f22 *
    vol2 *
    (
      8.0 * f22 * g * ir22 * (-ir2 + f2 * ir22) * m * vol23 +
      e2 *
      ir22 *
      vol2 *
      (8.0 * f2 * g * n * r1 + b * f22 * iat * ir2 * k * vol22 * (y - z)) +
      4.0 *
      e *
      vol22 *
      (
        4.0 * f2 * g * ir22 * m +
        f22 * (-4.0 * g * ir23 * m + 2.0 * g * ir22 * x + ir22 * m * z)
      )
    )
  let term7 = 2.0 *
    a2 *
    a *
    f22 *
    (
      -4.0 * e2 * e2 * e * f * f24 * iat * ir24 * k * vol23 +
      8.0 *
      e *
      f2 *
      f24 *
      ir23 *
      (-ir22 + f2 * ir23) *
      j *
      k *
      vol12 *
      vol23 *
      vol22 +
      12.0 *
      f2 *
      f24 *
      ir23 *
      @ql_math.squared(ir2 - f2 * ir22) *
      j *
      k *
      vol12 *
      vol23 *
      vol23 +
      e2 *
      e2 *
      f2 *
      vol22 *
      (
        2.0 *
        f24 *
        ir22 *
        k *
        vol22 *
        (2.0 * (ir23 * p - ir22 * s) + b2 * iat * ir2 * w) +
        f *
        (
          4.0 * f22 * ir22 * (4.0 * m + f22 * iat * ir2 * ir22 * k * vol22) -
          4.0 * f23 * (6.0 * ir23 * m + iat * ir24 * k * vol22 - 2.0 * ir22 * x) +
          f24 * ir23 * k * vol22 * (2.0 * b * w + iat * y)
        )
      ) -
      2.0 *
      e2 *
      e *
      f22 *
      ir22 *
      (
        4.0 * f * f22 * (ir2 - f2 * ir22) * m * vol23 +
        f22 *
        vol22 *
        (
          f2 *
          vol2 *
          (
            2.0 *
            k *
            (
              f2 * ir24 * p +
              f2 * ir24 * p +
              ir22 * s -
              ir23 * (2.0 * p + f2 * s)
            ) *
            vol22 +
            y -
            z
          ) +
          r2 * rho * vol1 * (-y + z)
        )
      )
    )
  let term8 = 2.0 *
    a2 *
    e2 *
    f23 *
    (
      2.0 *
      e2 *
      e *
      f23 *
      ir22 *
      k *
      (2.0 * b * ir22 + g * (-1.0 + f * iat) * ir2) *
      vol23 +
      4.0 *
      b *
      f *
      f22 *
      f22 *
      g *
      ir22 *
      (-ir2 + f2 * ir22) *
      m *
      vol22 *
      vol22 +
      2.0 *
      e2 *
      f22 *
      ir22 *
      vol2 *
      (
        2.0 * b * f2 * ir2 * (ir2 - f2 * ir22) * k * vol23 +
        g *
        (
          2.0 * r2 * rho * vol1 +
          2.0 * f2 * (-1.0 + 3.0 * f * m + b * f * n * r1) * vol2 +
          f22 * k * (-(ir22 * p) + ir2 * s) * vol23
        )
      ) +
      e *
      vol22 *
      (
        f2 *
        f22 *
        g *
        ir22 *
        (
          g * r2 * rho * vol1 +
          f2 * g * (-1.0 + f * m) * vol2 +
          2.0 * f2 * ir2 * (-ir2 + f2 * ir22) * k * p * vol23
        ) +
        2.0 *
        b *
        (
          2.0 * f2 * f22 * g * ir22 * rho * vol1 -
          2.0 * f22 * g * ir22 * r2 * rho * vol1 +
          4.0 * f * f23 * g * ir22 * m * vol2 +
          f *
          f24 *
          vol2 *
          (-4.0 * g * ir23 * m + 2.0 * g * ir22 * x + ir22 * m * z)
        )
      )
    )
  let numerator = k *
    o *
    vol23 *
    (term1 + term2 + term3 - term4 - term5 + term6 + term7 - term8)
  numerator /
  (16.0 * a2 * a2 * c * e2 * f23 * @base.M_SQRT2 * @base.M_SQRTPI * vol2)
}
