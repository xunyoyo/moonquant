// Ported from QuantLib v1.44 ql/experimental/barrieroption/perturbativebarrieroptionengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/barrieroption/perturbativebarrieroptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Lorella Fatone
// Copyright (C) 2008 Maria Cristina Recchioni
// Copyright (C) 2008 Francesco Zirilli
// Copyright (C) 2008 StatPro Italia srl

///|
/// Prices an up-and-out put with zero rebate by perturbation through order two.
pub struct PerturbativeBarrierOptionEngine {
  priv engine : @valuation.GenericEngine[
    @options.BarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv order : @base.Natural
  priv zero_gamma : Bool
  priv npoint : @base.Size
  priv npoint2 : @base.Size
}

///|
/// The two point counts control the outer and inner midpoint sums.
pub fn PerturbativeBarrierOptionEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  order~ : @base.Natural = 1,
  zero_gamma~ : Bool = false,
  npoint~ : @base.Size = 1000,
  npoint2~ : @base.Size = 100,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.BarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, order, zero_gamma, npoint, npoint2, }
}

///|
pub impl @options.BarrierOptionEngine for PerturbativeBarrierOptionEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @observe.Observable for PerturbativeBarrierOptionEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for PerturbativeBarrierOptionEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for PerturbativeBarrierOptionEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub fn PerturbativeBarrierOptionEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  @base.ql_require(
    arguments.barrier_type is Some(@instruments.UpOut),
    "this engine only manages up-and-out options",
  )
  @base.ql_require(
    arguments.rebate == Some(0.0),
    "this engine does not manage non-null rebates",
  )
  // QuantLib's dynamic_pointer_cast to PlainVanillaPayoff (K0053/K0056).
  let plain = match arguments.payoff {
    Some(payoff) => @instruments.as_plain_vanilla_payoff(payoff)
    None => None
  }
  guard plain is Some(payoff) &&
    @instruments.TypePayoff::option_type(payoff) == @valuation.Put else {
    return @base.ql_require(false, "this engine only manages put options")
  }
  let process = self.process
  let spot = @processes.StochasticProcess1D::x0(process)
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let barrier = arguments.barrier.unwrap_or(@base.QL_MAX_REAL)
  guard arguments.exercise is Some(exercise) else {
    return @base.ql_fail(
      "missing exercise in PerturbativeBarrierOptionEngine::calculate",
    )
  }
  let maturity = @processes.StochasticProcess1D::time(
    process,
    @valuation.Exercise::last_date(exercise),
  )
  @base.ql_require(self.order <= 2, "order must be <= 2")
  @base.ql_require(
    self.npoint > 0 && self.npoint2 > 0,
    "integration point counts must be positive",
  )
  let market = PerturbativeBarrierMarket::{
    risk_free: process.risk_free_rate().get(),
    dividend: process.dividend_yield().get(),
    volatility: process.black_volatility().get(),
    spot,
  }
  let value = self.up_and_out_put(strike, spot, barrier, 0.0, maturity, market)
  self.engine.get_results().instrument_results.set_values(value~)
}

///|
priv struct PerturbativeBarrierMarket {
  risk_free : &@yield.YieldTermStructure
  dividend : &@yield.YieldTermStructure
  volatility : &@equityfx.BlackVolTermStructure
  spot : Double
}

///|
fn PerturbativeBarrierMarket::risk_free_forward(
  self : Self,
  from : Double,
  to : Double,
) -> Double raise @base.QlError {
  self.risk_free.forward_rate_times(from, to, @curvebase.Continuous).rate()
}

///|
fn PerturbativeBarrierMarket::alpha(
  self : Self,
  from : Double,
  to : Double,
) -> Double raise @base.QlError {
  self.risk_free_forward(from, to) -
  self.dividend.forward_rate_times(from, to, @curvebase.Continuous).rate()
}

///|
fn PerturbativeBarrierMarket::variance(
  self : Self,
  from : Double,
  to : Double,
) -> Double raise @base.QlError {
  self.volatility.black_forward_variance_time(
    from,
    to,
    self.spot,
    extrapolate=true,
  )
}

///|
fn PerturbativeBarrierMarket::perturbation(
  self : Self,
  time : Double,
  gamma : Double,
) -> Double raise @base.QlError {
  let alpha = self.alpha(time, time)
  let sigma = self.volatility.black_forward_vol_time(
    time,
    time,
    self.spot,
    extrapolate=true,
  )
  alpha - gamma * 0.5 * (sigma * sigma)
}

///|
/// BarrierUPD in the source. The time integrals use midpoint quadrature.
fn PerturbativeBarrierOptionEngine::up_and_out_put(
  self : Self,
  strike : Double,
  spot : Double,
  barrier : Double,
  start : Double,
  maturity : Double,
  market : PerturbativeBarrierMarket,
) -> Double raise @base.QlError {
  let gamma = if self.zero_gamma {
    0.0
  } else {
    let integrated_alpha = market.alpha(start, maturity) * (maturity - start)
    integrated_alpha / (0.5 * market.variance(start, maturity))
  }
  let log_strike = @math.ln(strike / barrier)
  let x_star = if log_strike > 0.0 { 0.0 } else { log_strike }
  let variance = market.variance(start, maturity)
  let log_discount = -(market.risk_free_forward(start, maturity) *
    (maturity - start))
  let one_minus_gamma = 1.0 - gamma
  let one_plus_gamma = 1.0 + gamma
  let barrier_factor = barrier * @math.exp(0.5 * one_plus_gamma * x_star) -
    strike * @math.exp(-0.5 * one_minus_gamma * x_star)
  let relative_spot = spot / barrier
  let x = @math.ln(relative_spot)
  let inv_std_dev = 1.0 / variance.sqrt()
  let half_variance = 0.5 * variance
  let scaled_x = x * inv_std_dev
  let scaled_minus_gamma = (x_star + one_minus_gamma * half_variance) *
    inv_std_dev
  let scaled_plus_gamma = (x_star - one_plus_gamma * half_variance) *
    inv_std_dev
  let e1 = perturbative_phid(scaled_minus_gamma - scaled_x)
  let e2 = perturbative_phid(scaled_minus_gamma + scaled_x)
  let e3 = perturbative_phid(scaled_plus_gamma - scaled_x)
  let e4 = perturbative_phid(scaled_plus_gamma + scaled_x)
  let discount = @math.exp(log_discount)
  let v0 = strike * e1 - strike * @math.exp(one_minus_gamma * x) * e2
  let v0 = (
      v0 +
      @math.exp(gamma * half_variance) *
      (-barrier * relative_spot * e3 + barrier * @math.exp(-gamma * x) * e4)
    ) *
    discount
  if self.order == 0 {
    return v0
  }

  let dt = (maturity - start) / self.npoint.to_double()
  let tt = 0.5 * market.variance(start, maturity)
  let et = @math.exp(0.5 * one_minus_gamma * x)
  let mut v1 = 0.0
  for i in 0..<self.npoint {
    let time = start + dt * (2.0 * i.to_double() + 1.0) * 0.5
    let p = 0.5 * market.variance(time, maturity)
    let exp_gamma_p = @math.exp(gamma * p)
    let e = perturbative_v(p, tt, x, x_star, gamma) +
      perturbative_v(p, tt, x, -x_star, gamma) -
      perturbative_v(p, tt, -x, x_star, gamma) -
      perturbative_v(p, tt, -x, -x_star, gamma)
    let sum = e *
      (
        -strike * @math.exp(-x_star * 0.5 * one_minus_gamma) +
        barrier * @math.exp(x_star * 0.5 * one_plus_gamma)
      )
    let b = gamma - 1.0
    let l = perturbative_llold(p, tt, x, b, -x_star, gamma) -
      perturbative_llold(p, tt, -x, b, -x_star, gamma)
    let sum = sum + strike * one_minus_gamma * l
    let b = -one_plus_gamma
    let l = perturbative_llold(p, tt, x, b, x_star, gamma) -
      perturbative_llold(p, tt, -x, b, x_star, gamma)
    let sum = sum + -exp_gamma_p * barrier * l
    let b = one_plus_gamma
    let l = perturbative_llold(p, tt, x, b, -x_star, gamma) -
      perturbative_llold(p, tt, -x, b, -x_star, gamma)
    let sum = sum + exp_gamma_p * barrier * gamma * l
    let b = gamma - 1.0
    let f = perturbative_ff(p, tt, x, b, gamma) -
      perturbative_ff(p, tt, -x, b, gamma)
    let sum = sum + -strike * one_minus_gamma * f
    let b = one_plus_gamma
    let f = perturbative_ff(p, tt, x, b, gamma) -
      perturbative_ff(p, tt, -x, b, gamma)
    let sum = sum + -exp_gamma_p * gamma * barrier * f
    v1 = v1 + market.perturbation(time, gamma) * sum
  }
  let v1 = discount * et * v1 * dt / (@base.M_SQRTPI * 2.0)
  if self.order == 1 {
    return v0 + v1
  }

  let workspace = PerturbativeQuadrature::new()
  let mut v2 = 0.0
  for i in 0..<self.npoint {
    let time = start + dt * (2.0 * i.to_double() + 1.0) * 0.5
    let p = 0.5 * market.variance(time, maturity)
    let dtp = (maturity - time) / self.npoint2.to_double()
    let outer = market.perturbation(time, gamma)
    let mut inner_sum = 0.0
    for j in 0..<self.npoint2 {
      let inner_time = time + dtp * (2.0 * j.to_double() + 1.0) * 0.5
      let s = 0.5 * market.variance(inner_time, maturity)
      let exp_gamma_s = @math.exp(gamma * s)
      let inner = market.perturbation(inner_time, gamma)
      let b = -1.0 + gamma
      let l = perturbative_dll(s, p, tt, -x, b, -x_star, gamma, workspace) -
        perturbative_dll(s, p, tt, x, b, -x_star, gamma, workspace)
      let sum = l * strike * one_minus_gamma
      let b = -1.0 - gamma
      let l = perturbative_dll(s, p, tt, -x, b, x_star, gamma, workspace) -
        perturbative_dll(s, p, tt, x, b, x_star, gamma, workspace)
      let sum = sum - exp_gamma_s * barrier * l
      let b = one_plus_gamma
      let l = perturbative_dll(s, p, tt, -x, b, -x_star, gamma, workspace) -
        perturbative_dll(s, p, tt, x, b, -x_star, gamma, workspace)
      let sum = sum + exp_gamma_s * gamma * barrier * l
      let e = perturbative_dvv(s, p, tt, -x, x_star, gamma) -
        perturbative_dvv(s, p, tt, x, x_star, gamma)
      let e = e +
        (
          perturbative_dvv(s, p, tt, -x, -x_star, gamma) -
          perturbative_dvv(s, p, tt, x, -x_star, gamma)
        )
      let sum = sum + barrier_factor * e
      let b = -1.0 + gamma
      let f = perturbative_dff(s, p, tt, -x, b, gamma) -
        perturbative_dff(s, p, tt, x, b, gamma)
      let sum = sum - one_minus_gamma * strike * f
      let b = one_plus_gamma
      let f = perturbative_dff(s, p, tt, -x, b, gamma) -
        perturbative_dff(s, p, tt, x, b, gamma)
      let sum = (sum - exp_gamma_s * gamma * barrier * f) *
        0.5 *
        one_minus_gamma

      let b = -1.0 + gamma
      let l = -perturbative_ddll(s, p, tt, -x, b, -x_star, gamma, workspace) +
        perturbative_ddll(s, p, tt, x, b, -x_star, gamma, workspace)
      let sum = sum + l * strike * one_minus_gamma
      let b = -1.0 - gamma
      let l = -perturbative_ddll(s, p, tt, -x, b, x_star, gamma, workspace) +
        perturbative_ddll(s, p, tt, x, b, x_star, gamma, workspace)
      let sum = sum - exp_gamma_s * barrier * l
      let b = one_plus_gamma
      let l = -perturbative_ddll(s, p, tt, -x, b, -x_star, gamma, workspace) +
        perturbative_ddll(s, p, tt, x, b, -x_star, gamma, workspace)
      let sum = sum + exp_gamma_s * gamma * barrier * l
      let e = -perturbative_ddvv(s, p, tt, -x, x_star, gamma) +
        perturbative_ddvv(s, p, tt, x, x_star, gamma)
      // QuantLib v1.44 BarrierUPD uses D_E for the reflected derivative terms (K0078).
      let e = e +
        (
          -perturbative_dvv(s, p, tt, -x, -x_star, gamma) +
          perturbative_dvv(s, p, tt, x, -x_star, gamma)
        )
      let sum = sum + barrier_factor * e
      let b = -1.0 + gamma
      let f = -perturbative_ddff(s, p, tt, -x, b, gamma) +
        perturbative_ddff(s, p, tt, x, b, gamma)
      let sum = sum - one_minus_gamma * strike * f
      let b = one_plus_gamma
      let f = -perturbative_ddff(s, p, tt, -x, b, gamma) +
        perturbative_ddff(s, p, tt, x, b, gamma)
      let sum = sum - exp_gamma_s * gamma * barrier * f
      inner_sum = inner_sum + inner * sum
    }
    v2 = v2 + inner_sum * outer * dtp
  }
  let v2 = discount * et * v2 * dt
  v0 + v1 + v2
}

///|
let perturbative_sqrt_two_pi : Double = @base.M_SQRT2 * @base.M_SQRTPI

///|
/// PHID uses the Hart approximation and its original tail cutoffs.
fn perturbative_phid(z : Double) -> Double {
  let a = z.abs()
  let p = if a > 37.0 {
    0.0
  } else {
    let exponential = @math.exp(-a * a / 2.0)
    if a < 7.071067811865475 {
      let p = 0.03526249659989109 * a + 0.7003830644436881
      let p = p * a + 6.373962203531650
      let p = p * a + 33.91286607838300
      let p = p * a + 112.0792914978709
      let p = p * a + 221.2135961699311
      let p = p * a + 220.2068679123761
      let q = 0.088388347648318440 * a + 1.7556671631826420
      let q = q * a + 16.064177579206950
      let q = q * a + 86.78073220294608
      let q = q * a + 296.5642487796737
      let q = q * a + 637.3336333788311
      let q = q * a + 793.8265125199484
      let q = q * a + 440.4137358247522
      exponential * p / q
    } else {
      exponential /
      (a + 1.0 / (a + 2.0 / (a + 3.0 / (a + 4.0 / (a + 0.65))))) /
      perturbative_sqrt_two_pi
    }
  }
  if z > 0.0 {
    1.0 - p
  } else {
    p
  }
}

///|
let perturbative_normal_nodes_3 : FixedArray[(Double, Double)] = [
  (-0.9324695142031522, 0.1713244923791705),
  (-0.6612093864662647, 0.3607615730481384),
  (-0.2386191860831970, 0.4679139345726904),
]

///|
let perturbative_normal_nodes_6 : FixedArray[(Double, Double)] = [
  (-0.9815606342467191, 0.0471753363865111),
  (-0.9041172563704750, 0.1069393259953183),
  (-0.7699026741943050, 0.1600783285433464),
  (-0.5873179542866171, 0.2031674267230659),
  (-0.3678314989981802, 0.2334925365383547),
  (-0.1252334085114692, 0.2491470458134029),
]

///|
let perturbative_normal_nodes_10 : FixedArray[(Double, Double)] = [
  (-0.9931285991850949, 0.01761400713915212),
  (-0.9639719272779138, 0.04060142980038694),
  (-0.9122344282513259, 0.06267204833410906),
  (-0.8391169718222188, 0.08327674157670475),
  (-0.7463319064601508, 0.1019301198172404),
  (-0.6360536807265150, 0.1181945319615184),
  (-0.5108670019508271, 0.1316886384491766),
  (-0.3737060887154196, 0.1420961093183821),
  (-0.2277858511416451, 0.1491729864726037),
  (-0.07652652113349733, 0.1527533871307259),
]

///|
/// ND2 computes the upper-tail bivariate normal probability.
fn perturbative_nd2(h : Double, k : Double, r : Double) -> Double {
  let abs_r = r.abs()
  let nodes = if abs_r < 0.3 {
    perturbative_normal_nodes_3
  } else if abs_r < 0.75 {
    perturbative_normal_nodes_6
  } else {
    perturbative_normal_nodes_10
  }
  let hk = h * k
  let mut bvn = 0.0
  if abs_r < 0.925 {
    if abs_r > 0.0 {
      let hs = (h * h + k * k) / 2.0
      let asr = @math.asin(r)
      for pair in nodes {
        let (node, weight) = pair
        for sign = -1; sign <= 1; sign = sign + 2 {
          let sn = @math.sin(asr * (sign.to_double() * node + 1.0) / 2.0)
          bvn = bvn + weight * @math.exp((sn * hk - hs) / (1.0 - sn * sn))
        }
      }
      bvn = bvn * asr / (2.0 * @base.M_TWOPI)
    }
    return bvn + perturbative_phid(-h) * perturbative_phid(-k)
  }

  let (k, hk) = if r < 0.0 { (-k, -hk) } else { (k, hk) }
  if abs_r < 1.0 {
    let variance = (1.0 - r) * (1.0 + r)
    let aa = variance.sqrt()
    let bs = (h - k) * (h - k)
    let c = (4.0 - hk) / 8.0
    let d = (12.0 - hk) / 16.0
    let asr = -(bs / variance + hk) / 2.0
    if asr > -100.0 {
      bvn = aa *
        @math.exp(asr) *
        (
          1.0 -
          c * (bs - variance) * (1.0 - d * bs / 5.0) / 3.0 +
          c * d * variance * variance / 5.0
        )
    }
    if -hk < 100.0 {
      let bb = bs.sqrt()
      bvn = bvn -
        @math.exp(-hk / 2.0) *
        perturbative_sqrt_two_pi *
        perturbative_phid(-bb / aa) *
        bb *
        (1.0 - c * bs * (1.0 - d * bs / 5.0) / 3.0)
    }
    let aa = aa / 2.0
    for pair in nodes {
      let (node, weight) = pair
      for sign = -1; sign <= 1; sign = sign + 2 {
        let root_xs = aa * (sign.to_double() * node + 1.0)
        let xs = root_xs * root_xs
        let rs = @math.pow(1.0 - xs, 2.0)
        let asr = -(bs / xs + hk) / 2.0
        if asr > -100.0 {
          bvn = bvn +
            aa *
            weight *
            @math.exp(asr) *
            (
              @math.exp(-hk * (1.0 - rs) / (2.0 * (1.0 + rs))) / rs -
              (1.0 + c * xs * (1.0 + d * xs))
            )
        }
      }
    }
    bvn = -bvn / @base.M_TWOPI
  }
  if r > 0.0 {
    // std::max(h, k) returns h when the comparison is unordered.
    let bound = if h < k { k } else { h }
    bvn + perturbative_phid(-bound)
  } else if k > h {
    -bvn + perturbative_phid(k) - perturbative_phid(h)
  } else {
    -bvn
  }
}

///|
priv struct PerturbativeNormal3 {
  h1 : Double
  h2 : Double
  h3 : Double
  r12 : Double
  r13 : Double
  r23 : Double
}

///|
/// TVTL with NU = 0, the only mode used by the engine.
fn PerturbativeNormal3::cdf(
  self : Self,
  tolerance : Double,
  workspace : PerturbativeQuadrature,
) -> Double {
  let mut h1 = self.h1
  let mut h2 = self.h2
  let mut h3 = self.h3
  let mut r12 = self.r12
  let mut r13 = self.r13
  let mut r23 = self.r23
  if r12.abs() > r13.abs() {
    h2 = h3
    h3 = self.h2
    r12 = r13
    r13 = self.r12
  }
  if r13.abs() > r23.abs() {
    h1 = h2
    h2 = self.h1
    r23 = r13
    r13 = self.r23
  }
  let eps = if 1.0e-14 < tolerance { tolerance } else { 1.0e-14 }
  let value = if h1.abs() + h2.abs() + h3.abs() < eps {
    (1.0 + (@math.asin(r12) + @math.asin(r13) + @math.asin(r23)) / @base.M_PI_2) /
    8.0
  } else if r12.abs() + r13.abs() < eps {
    perturbative_phid(h1) * perturbative_nd2(-h2, -h3, r23)
  } else if r13.abs() + r23.abs() < eps {
    perturbative_phid(h3) * perturbative_nd2(-h1, -h2, r12)
  } else if r12.abs() + r23.abs() < eps {
    perturbative_phid(h2) * perturbative_nd2(-h1, -h3, r13)
  } else if 1.0 - r23 < eps {
    let bound = if h3 < h2 { h3 } else { h2 }
    perturbative_nd2(-h1, -bound, r12)
  } else if r23 + 1.0 < eps {
    if h2 > -h3 {
      perturbative_nd2(-h1, -h2, r12) - perturbative_nd2(-h1, h3, r12)
    } else {
      0.0
    }
  } else {
    let singular = perturbative_nd2(-h2, -h3, r23) * perturbative_phid(h1)
    let rua = @math.asin(r12)
    let rub = @math.asin(r13)
    let integrand = fn(x) {
      let (r12, rr2) = perturbative_sincs(rua * x)
      let (r13, rr3) = perturbative_sincs(rub * x)
      let mut value = 0.0
      if rua.abs() > 0.0 {
        value += rua * perturbative_pntgnd(h1, h2, h3, r13, r23, r12, rr2)
      }
      if rub.abs() > 0.0 {
        value += rub * perturbative_pntgnd(h1, h3, h2, r12, r23, r13, rr3)
      }
      value
    }
    singular +
    workspace.integrate(0.0, 1.0, eps, integrand) / (4.0 * @base.M_PI_2)
  }
  // Preserve the ordering of std::max(0, std::min(value, 1)), including NaN.
  let upper = if 1.0 < value { 1.0 } else { value }
  if 0.0 < upper {
    upper
  } else {
    0.0
  }
}

///|
/// SINCS returns sin(x) and cos(x)^2 with a series near +/-pi/2.
fn perturbative_sincs(x : Double) -> (Double, Double) {
  let distance = @base.M_PI_2 - x.abs()
  let ee = distance * distance
  if ee < 5.0e-5 {
    let magnitude = (1.0 - ee * (1.0 - ee / 12.0) / 2.0).abs()
    let sx = if x > 0.0 { magnitude } else { -magnitude }
    (sx, ee * (1.0 - ee * (1.0 - 2.0 * ee / 15.0) / 3.0))
  } else {
    let sx = @math.sin(x)
    (sx, 1.0 - sx * sx)
  }
}

///|
/// PNTGND evaluates the Plackett integrand in normal mode (NUC = 0).
fn perturbative_pntgnd(
  a : Double,
  b : Double,
  c : Double,
  ra : Double,
  rb : Double,
  r : Double,
  rr : Double,
) -> Double {
  let dt = rr * (rr - (ra - rb) * (ra - rb) - 2.0 * ra * rb * (1.0 - r))
  if dt > 0.0 {
    let bt = (c * rr + a * (r * rb - ra) + b * (r * ra - rb)) / dt.sqrt()
    // QuantLib v1.44 PNTGND takes the square root before dividing by RR (K0078).
    let ft = (a - r * b).sqrt() / rr + b * b
    if bt > -10.0 && ft < 100.0 {
      let density = @math.exp(-ft / 2.0)
      if bt < 10.0 {
        density * perturbative_phid(bt)
      } else {
        density
      }
    } else {
      // The source evaluates STUDNT(0, bt / scale) / pow(scale, 0).
      let nu = 0.0
      let scale = (1.0 + ft / nu).sqrt()
      perturbative_phid(bt / scale)
    }
  } else {
    0.0
  }
}

///|
priv struct PerturbativeQuadrature {
  lower : FixedArray[Double]
  upper : FixedArray[Double]
  errors : FixedArray[Double]
  values : FixedArray[Double]
}

///|
fn PerturbativeQuadrature::new() -> Self {
  {
    lower: FixedArray::make(100, 0.0),
    upper: FixedArray::make(100, 0.0),
    errors: FixedArray::make(100, 0.0),
    values: FixedArray::make(100, 0.0),
  }
}

///|
/// ADONET bisects the interval with the largest error, up to 100 intervals.
fn PerturbativeQuadrature::integrate(
  self : Self,
  a : Double,
  b : Double,
  tolerance : Double,
  integrand : (Double) -> Double,
) -> Double {
  self.lower[0] = a
  self.upper[0] = b
  let mut error = 1.0
  let mut largest = 0
  let mut integral = 0.0
  for last = 1; 4.0 * error > tolerance && last < 100; last = last + 1 {
    let midpoint = (self.lower[largest] + self.upper[largest]) / 2.0
    self.upper[last] = self.upper[largest]
    self.lower[last] = midpoint
    self.upper[largest] = midpoint
    let (left, left_error) = perturbative_kronrod(
      self.lower[largest],
      self.upper[largest],
      integrand,
    )
    let (right, right_error) = perturbative_kronrod(
      self.lower[last],
      self.upper[last],
      integrand,
    )
    self.values[largest] = left
    self.errors[largest] = left_error
    self.values[last] = right
    self.errors[last] = right_error
    integral = 0.0
    let mut squared_error = 0.0
    for i in 0..<=last {
      let local_error = self.errors[i]
      if local_error > self.errors[largest] {
        largest = i
      }
      integral += self.values[i]
      squared_error += local_error * local_error
    }
    error = squared_error.sqrt()
  }
  integral
}

///|
let perturbative_gauss_weights : FixedArray[Double] = [
  0.2729250867779007, 0.05566856711617449, 0.1255803694649048, 0.1862902109277352,
  0.2331937645919914, 0.2628045445102478,
]

///|
let perturbative_kronrod_nodes : FixedArray[(Double, Double)] = [
  (0.0, 0.1365777947111183),
  (0.9963696138895427, 0.00976544104596129),
  (0.9782286581460570, 0.02715655468210443),
  (0.9416771085780681, 0.04582937856442671),
  (0.8870625997680953, 0.06309742475037484),
  (0.8160574566562211, 0.07866457193222764),
  (0.7301520055740492, 0.09295309859690074),
  (0.6305995201619651, 0.1058720744813894),
  (0.5190961292068118, 0.1167395024610472),
  (0.3979441409523776, 0.1251587991003195),
  (0.2695431559523450, 0.1312806842298057),
  (0.1361130007993617, 0.1351935727998845),
]

///|
/// KRNRDT returns the Kronrod estimate and its difference from the Gauss estimate.
fn perturbative_kronrod(
  a : Double,
  b : Double,
  integrand : (Double) -> Double,
) -> (Double, Double) {
  let width = (b - a) / 2.0
  let center = (b + a) / 2.0
  let fc = integrand(center)
  let mut gauss = fc * perturbative_gauss_weights[0]
  let mut kronrod = fc * perturbative_kronrod_nodes[0].1
  for j in 1..<perturbative_kronrod_nodes.length() {
    let (node, weight) = perturbative_kronrod_nodes[j]
    let t = width * node
    let fc = integrand(center - t) + integrand(center + t)
    kronrod += weight * fc
    if j % 2 == 0 {
      gauss += perturbative_gauss_weights[j / 2] * fc
    }
  }
  (width * kronrod, (width * (kronrod - gauss)).abs())
}

///|
/// F in the first-order correction.
fn perturbative_ff(
  p : Double,
  tt : Double,
  a : Double,
  b : Double,
  gamma : Double,
) -> Double {
  let z = -(b * p - b * tt + a) / (2.0 * (tt - p)).sqrt()
  let c = 2.0 * @base.M_SQRTPI * perturbative_phid(z)
  let exponent = (b * b - (1.0 - gamma) * (1.0 - gamma)) / 4.0
  @math.exp(-0.5 * a * b) * @math.exp(exponent * (tt - p)) * c
}

///|
/// E in the first-order correction.
fn perturbative_v(
  p : Double,
  tt : Double,
  a : Double,
  b : Double,
  gamma : Double,
) -> Double {
  let z = -(p * (a - b) + b * tt) / (2.0 * p * tt * (tt - p)).sqrt()
  let c = perturbative_phid(z)
  let scale = @math.exp((a - b) * (a - b) / (4.0 * tt)) *
    @math.exp((1.0 - gamma) * (1.0 - gamma) * tt / 4.0) *
    tt.sqrt()
  c / scale
}

///|
/// L in the first-order correction.
fn perturbative_llold(
  p : Double,
  tt : Double,
  a : Double,
  b : Double,
  c : Double,
  gamma : Double,
) -> Double {
  let x = (-a + b * (tt - p)) / (2.0 * (tt - p)).sqrt()
  let y = (-a + b * tt + c) / (2.0 * tt).sqrt()
  let rho = ((tt - p) / tt).sqrt()
  let exponent = (b * b - (1.0 - gamma) * (1.0 - gamma)) / 4.0
  let probability = perturbative_nd2(-x, -y, rho)
  2.0 *
  @base.M_SQRTPI *
  @math.exp(-a * b * 0.5) *
  @math.exp(exponent * (tt - p)) *
  probability
}

///|
/// D_E in the second-order correction.
fn perturbative_dvv(
  s : Double,
  p : Double,
  tt : Double,
  a : Double,
  b : Double,
  gamma : Double,
) -> Double {
  let z = (a * p + b * (tt - p)) / (2.0 * p * tt * (tt - p)).sqrt()
  let scale = @math.exp((a - b) * (a - b) / (4.0 * tt)) *
    @math.exp((1.0 - gamma) * (1.0 - gamma) * tt / 4.0) *
    tt.sqrt()
  let c0 = -perturbative_phid(z) / scale
  let x = (a * p + b * (tt - p)) / (2.0 * tt * p * (tt - p)).sqrt()
  let y = (a * s + b * (tt - s)) / (2.0 * tt * s * (tt - s)).sqrt()
  let rho = (s * (tt - p) / (p * (tt - s))).sqrt()
  let c1 = perturbative_nd2(-x, -y, rho) / scale
  let scale = @math.exp((a + b) * (a + b) / (4.0 * tt)) *
    @math.exp((1.0 - gamma) * (1.0 - gamma) * tt / 4.0) *
    tt.sqrt()
  let x = (a * p - b * (tt - p)) / (2.0 * tt * p * (tt - p)).sqrt()
  let y = (a * s - b * (tt - s)) / (2.0 * tt * s * (tt - s)).sqrt()
  let c2 = perturbative_nd2(-x, -y, rho) / scale
  (c0 + c1 + c2) / (2.0 * @base.M_SQRTPI)
}

///|
/// D_F in the second-order correction.
fn perturbative_dff(
  s : Double,
  p : Double,
  tt : Double,
  a : Double,
  b : Double,
  gamma : Double,
) -> Double {
  let x = (a - b * (tt - p)) / (2.0 * (tt - p)).sqrt()
  let c0 = -perturbative_phid(x) * @math.exp(-0.5 * a * b)
  let x = (a + b * (tt - p)) / (2.0 * (tt - p)).sqrt()
  let y = (a + b * (tt - s)) / (2.0 * (tt - s)).sqrt()
  let rho = ((tt - p) / (tt - s)).sqrt()
  let c1 = @math.exp(0.5 * a * b) * perturbative_nd2(-x, -y, rho)
  let x = (a - b * (tt - p)) / (2.0 * (tt - p)).sqrt()
  let y = (a - b * (tt - s)) / (2.0 * (tt - s)).sqrt()
  let c2 = @math.exp(-0.5 * a * b) * perturbative_nd2(-x, -y, rho)
  let scale = @math.exp(
    (b * b - (1.0 - gamma) * (1.0 - gamma)) * (tt - s) / 4.0,
  )
  (c0 + c1 + c2) * scale
}

///|
fn perturbative_l_distributions(
  s : Double,
  p : Double,
  tt : Double,
  a : Double,
  b : Double,
  c : Double,
) -> (PerturbativeNormal3, PerturbativeNormal3) {
  let r12 = ((tt - p) / (tt - s)).sqrt()
  let r13 = ((tt - p) / tt).sqrt()
  let r23 = ((tt - s) / tt).sqrt()
  let direct = PerturbativeNormal3::{
    h1: (a + b * (tt - p)) / (2.0 * (tt - p)).sqrt(),
    h2: (a + b * (tt - s)) / (2.0 * (tt - s)).sqrt(),
    h3: (a + b * tt + c) / (2.0 * tt).sqrt(),
    r12,
    r13,
    r23,
  }
  let reflected = PerturbativeNormal3::{
    h1: (a - b * (tt - p)) / (2.0 * (tt - p)).sqrt(),
    h2: (-a + b * (tt - s)) / (2.0 * (tt - s)).sqrt(),
    h3: (-a + b * tt + c) / (2.0 * tt).sqrt(),
    r12: -r12,
    r13: -r13,
    r23,
  }
  (direct, reflected)
}

///|
/// D_L in the second-order correction.
fn perturbative_dll(
  s : Double,
  p : Double,
  tt : Double,
  a : Double,
  b : Double,
  c : Double,
  gamma : Double,
  workspace : PerturbativeQuadrature,
) -> Double {
  let (direct, reflected) = perturbative_l_distributions(s, p, tt, a, b, c)
  let c0 = @math.exp(0.5 * a * b) * direct.cdf(1.0e-12, workspace)
  let c1 = -@math.exp(-0.5 * a * b) * reflected.cdf(1.0e-12, workspace)
  let scale = @math.exp(
    (b * b - (1.0 - gamma) * (1.0 - gamma)) * (tt - s) / 4.0,
  )
  (c0 + c1) * scale
}

///|
/// Derivative of D_F with respect to a.
fn perturbative_ddff(
  s : Double,
  p : Double,
  tt : Double,
  a : Double,
  b : Double,
  gamma : Double,
) -> Double {
  let xp = (a + b * (tt - p)) / (2.0 * (tt - p)).sqrt()
  let yp = (a + b * (tt - s)) / (2.0 * (tt - s)).sqrt()
  let xm = (a - b * (tt - p)) / (2.0 * (tt - p)).sqrt()
  let ym = (a - b * (tt - s)) / (2.0 * (tt - s)).sqrt()
  let rho = ((tt - p) / (tt - s)).sqrt()
  let exp_plus = @math.exp(0.5 * a * b)
  let exp_minus = @math.exp(-0.5 * a * b)
  let c0 = perturbative_phid(xm) * exp_minus
  let c1 = exp_plus * perturbative_nd2(-xp, -yp, rho)
  let c2 = -exp_minus * perturbative_nd2(-xm, -ym, rho)
  let c0 = 0.5 * b * (c0 + c1 + c2)
  let zp = b * (p - s).sqrt() / @base.M_SQRT2
  let zs = a * (p - s).sqrt() / (2.0 * (tt - p) * (tt - s)).sqrt()
  let c1 = @math.exp(-0.5 * xp * xp) *
    exp_plus *
    perturbative_phid(zp) /
    (2.0 * (@base.M_PI * (tt - p)).sqrt())
  let c2 = @math.exp(-0.5 * yp * yp) *
    exp_plus *
    perturbative_phid(zs) /
    (2.0 * (@base.M_PI * (tt - s)).sqrt())
  let c3 = -@math.exp(-0.5 * xm * xm) *
    exp_minus *
    perturbative_phid(zp) /
    (2.0 * (@base.M_PI * (tt - p)).sqrt())
  let c4 = @math.exp(-0.5 * ym * ym) *
    exp_minus *
    perturbative_phid(zs) /
    (2.0 * (@base.M_PI * (tt - s)).sqrt())
  let scale = @math.exp(
    (b * b - (1.0 - gamma) * (1.0 - gamma)) * (tt - p) / 4.0,
  )
  (c0 + c1 + c2 + c3 + c4) * scale
}

///|
/// Derivn3 conditions on the selected integration limit.
fn perturbative_derivn3(
  limit : Double,
  x_bound : Double,
  y_bound : Double,
  rho_x : Double,
  rho_y : Double,
  rho_xy : Double,
  sigma_x : Double,
  sigma_y : Double,
  sigma_product : Double,
) -> Double {
  let density = @math.exp(-0.5 * limit * limit)
  let x = (x_bound - rho_x * limit) / sigma_x
  let y = (y_bound - rho_y * limit) / sigma_y
  let rho = (rho_xy - rho_x * rho_y) / sigma_product
  density * perturbative_nd2(-x, -y, rho) / perturbative_sqrt_two_pi
}

///|
fn PerturbativeNormal3::derivatives(self : Self) -> (Double, Double, Double) {
  let { h1, h2, h3, r12, r13, r23, } = self
  let s12 = (1.0 - r12 * r12).sqrt()
  let s13 = (1.0 - r13 * r13).sqrt()
  let s23 = (1.0 - r23 * r23).sqrt()
  (
    perturbative_derivn3(h1, h3, h2, r13, r12, r23, s13, s12, s12 * s13),
    perturbative_derivn3(h2, h1, h3, r12, r23, r13, s12, s23, s12 * s23),
    perturbative_derivn3(h3, h1, h2, r13, r23, r12, s13, s23, s13 * s23),
  )
}

///|
/// Derivative of D_L with respect to a.
fn perturbative_ddll(
  s : Double,
  p : Double,
  tt : Double,
  a : Double,
  b : Double,
  c : Double,
  gamma : Double,
  workspace : PerturbativeQuadrature,
) -> Double {
  let (direct, reflected) = perturbative_l_distributions(s, p, tt, a, b, c)
  let c0 = 0.5 * b * direct.cdf(1.0e-12, workspace)
  let (d1, d2, d3) = direct.derivatives()
  let c0 = c0 +
    d1 / (2.0 * (tt - p)).sqrt() +
    d2 / (2.0 * (tt - s)).sqrt() +
    d3 / (2.0 * tt).sqrt()
  let c0 = @math.exp(0.5 * a * b) * c0
  let c1 = 0.5 * b * reflected.cdf(1.0e-12, workspace)
  let (d1, d2, d3) = reflected.derivatives()
  let c1 = c1 -
    d1 / (2.0 * (tt - p)).sqrt() +
    d2 / (2.0 * (tt - s)).sqrt() +
    d3 / (2.0 * tt).sqrt()
  let c1 = @math.exp(-0.5 * a * b) * c1
  let scale = @math.exp(
    (b * b - (1.0 - gamma) * (1.0 - gamma)) * (tt - s) / 4.0,
  )
  (c0 + c1) * scale
}

///|
/// Derivative of D_E with respect to a.
fn perturbative_ddvv(
  s : Double,
  p : Double,
  tt : Double,
  a : Double,
  b : Double,
  gamma : Double,
) -> Double {
  let z = (a * p + b * (tt - p)) / (2.0 * p * tt * (tt - p)).sqrt()
  let scale = @math.exp(-(a - b) * (a - b) / (4.0 * tt)) / tt
  let c0 = 0.5 * scale * perturbative_phid(z) * (a - b)
  let x = (a * p + b * (tt - p)) / (2.0 * tt * p * (tt - p)).sqrt()
  let y = (a * s + b * (tt - s)) / (2.0 * tt * s * (tt - s)).sqrt()
  let rho = (s * (tt - p) / (p * (tt - s))).sqrt()
  let c1 = -0.5 * scale * perturbative_nd2(-x, -y, rho) * (a - b)
  let scale = @math.exp(-(a + b) * (a + b) / (4.0 * tt)) / tt
  let x = (a * p - b * (tt - p)) / (2.0 * tt * p * (tt - p)).sqrt()
  let y = (a * s - b * (tt - s)) / (2.0 * tt * s * (tt - s)).sqrt()
  let c2 = -0.5 * scale * perturbative_nd2(-x, -y, rho) * (a + b)

  let x_plus = (a + b) * (a + b) / (4.0 * tt)
  let x_minus = (a - b) * (a - b) / (4.0 * tt)
  let z = -b * ((p - s) / (2.0 * p * s).sqrt()).sqrt()
  let aux = (p / (@base.M_PI * tt * (tt - p))).sqrt() * perturbative_phid(z)
  let y = (a * p - b * (tt - p)) *
    (a * p - b * (tt - p)) /
    (4.0 * p * tt * (tt - p))
  let c3 = aux * @math.exp(-x_plus) * @math.exp(-y) / 2.0
  let y = (a * p + b * (tt - p)) *
    (a * p + b * (tt - p)) /
    (4.0 * p * tt * (tt - p))
  let c4 = aux * @math.exp(-x_minus) * @math.exp(-y) / 2.0
  let z = a * ((p - s) / (2.0 * (tt - p) * (tt - s)).sqrt()).sqrt()
  let aux = (s / (@base.M_PI * tt * (tt - s))).sqrt() * perturbative_phid(z)
  let y = (a * s - b * (tt - s)) *
    (a * s - b * (tt - s)) /
    (4.0 * s * tt * (tt - s))
  let c5 = aux * @math.exp(-x_plus) * @math.exp(-y) / 2.0
  let y = (a * s + b * (tt - s)) *
    (a * s + b * (tt - s)) /
    (4.0 * s * tt * (tt - s))
  let c6 = aux * @math.exp(-x_minus) * @math.exp(-y) / 2.0
  let scale = @math.exp((1.0 - gamma) * (1.0 - gamma) * tt / 4.0) * tt.sqrt()
  (c0 + c1 + c2 + c3 + c4 + c5 + c6) / (scale * 2.0 * @base.M_SQRTPI)
}
