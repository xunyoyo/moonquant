// Ported from QuantLib v1.44 ql/pricingengines/vanilla/qdfpamericanengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/qdfpamericanengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2022 Klaus Spanderen

///|
/// Quadrature and iteration counts for the exercise boundary and final price.
pub(open) trait QdFpIterationScheme {
  fn get_number_of_chebyshev_interpolation_nodes(Self) -> Int32
  fn get_number_of_naive_fixed_point_steps(Self) -> Int32
  fn get_number_of_jacobi_newton_fixed_point_steps(Self) -> Int32
  fn get_fixed_point_integrator(Self) -> &@integrals.Integrator raise
  fn get_exercise_boundary_to_price_integrator(Self) -> &@integrals.Integrator raise
}

///|
/// Gauss-Legendre (l,m,n)-p scheme.
pub struct QdFpLegendreScheme {
  priv steps : Int32
  priv nodes : Int32
  priv fixed_point_integrator : &@integrals.Integrator
  priv price_integrator : &@integrals.Integrator
}

///|
pub fn QdFpLegendreScheme::new(
  l : Int32,
  m : Int32,
  n : Int32,
  p : Int32,
) -> QdFpLegendreScheme raise @base.QlError {
  let fixed_point : @integrals.GaussLegendreIntegrator = @integrals.GaussLegendreIntegrator::new(
    l,
  )
  let price : @integrals.GaussLegendreIntegrator = @integrals.GaussLegendreIntegrator::new(
    p,
  )
  @base.ql_require(m > 0, "at least one fixed point iteration step is needed")
  @base.ql_require(n > 0, "at least one interpolation point is needed")
  {
    steps: m,
    nodes: n,
    fixed_point_integrator: fixed_point,
    price_integrator: price,
  }
}

///|
pub impl QdFpIterationScheme for QdFpLegendreScheme with fn get_number_of_chebyshev_interpolation_nodes(
  self,
) {
  self.nodes
}

///|
pub impl QdFpIterationScheme for QdFpLegendreScheme with fn get_number_of_naive_fixed_point_steps(
  self,
) {
  self.steps - 1
}

///|
pub impl QdFpIterationScheme for QdFpLegendreScheme with fn get_number_of_jacobi_newton_fixed_point_steps(
  _self,
) {
  1
}

///|
pub impl QdFpIterationScheme for QdFpLegendreScheme with fn get_fixed_point_integrator(
  self,
) {
  self.fixed_point_integrator
}

///|
pub impl QdFpIterationScheme for QdFpLegendreScheme with fn get_exercise_boundary_to_price_integrator(
  self,
) {
  self.price_integrator
}

///|
/// Gauss-Legendre for the boundary and tanh-sinh for conversion to price.
pub struct QdFpLegendreTanhSinhScheme {
  priv legendre : QdFpLegendreScheme
  priv eps : Double
}

///|
pub fn QdFpLegendreTanhSinhScheme::new(
  l : Int32,
  m : Int32,
  n : Int32,
  eps : Double,
) -> QdFpLegendreTanhSinhScheme raise @base.QlError {
  { legendre: QdFpLegendreScheme::new(l, m, n, 1), eps, }
}

///|
pub impl QdFpIterationScheme for QdFpLegendreTanhSinhScheme with fn get_number_of_chebyshev_interpolation_nodes(
  self,
) {
  QdFpIterationScheme::get_number_of_chebyshev_interpolation_nodes(
    self.legendre,
  )
}

///|
pub impl QdFpIterationScheme for QdFpLegendreTanhSinhScheme with fn get_number_of_naive_fixed_point_steps(
  self,
) {
  QdFpIterationScheme::get_number_of_naive_fixed_point_steps(self.legendre)
}

///|
pub impl QdFpIterationScheme for QdFpLegendreTanhSinhScheme with fn get_number_of_jacobi_newton_fixed_point_steps(
  self,
) {
  QdFpIterationScheme::get_number_of_jacobi_newton_fixed_point_steps(
    self.legendre,
  )
}

///|
pub impl QdFpIterationScheme for QdFpLegendreTanhSinhScheme with fn get_fixed_point_integrator(
  self,
) {
  QdFpIterationScheme::get_fixed_point_integrator(self.legendre)
}

///|
pub impl QdFpIterationScheme for QdFpLegendreTanhSinhScheme with fn get_exercise_boundary_to_price_integrator(
  self,
) {
  @integrals.TanhSinhIntegral::new(relative_tolerance=self.eps)
}

///|
/// A shared tanh-sinh rule for the boundary and the final price.
pub struct QdFpTanhSinhIterationScheme {
  priv steps : Int32
  priv nodes : Int32
  priv integrator : &@integrals.Integrator
}

///|
pub fn QdFpTanhSinhIterationScheme::new(
  m : Int32,
  n : Int32,
  eps : Double,
) -> QdFpTanhSinhIterationScheme raise @base.QlError {
  // Matches the default QuantLib path with Boost 1.69 or later.
  {
    steps: m,
    nodes: n,
    integrator: @integrals.TanhSinhIntegral::new(relative_tolerance=eps),
  }
}

///|
pub impl QdFpIterationScheme for QdFpTanhSinhIterationScheme with fn get_number_of_chebyshev_interpolation_nodes(
  self,
) {
  self.nodes
}

///|
pub impl QdFpIterationScheme for QdFpTanhSinhIterationScheme with fn get_number_of_naive_fixed_point_steps(
  self,
) {
  self.steps - 1
}

///|
pub impl QdFpIterationScheme for QdFpTanhSinhIterationScheme with fn get_number_of_jacobi_newton_fixed_point_steps(
  _self,
) {
  1
}

///|
pub impl QdFpIterationScheme for QdFpTanhSinhIterationScheme with fn get_fixed_point_integrator(
  self,
) {
  self.integrator
}

///|
pub impl QdFpIterationScheme for QdFpTanhSinhIterationScheme with fn get_exercise_boundary_to_price_integrator(
  self,
) {
  self.integrator
}

///|
#derive(Eq)
pub(all) enum FixedPointEquation {
  FP_A
  FP_B
  Auto
}

///|
pub struct QdFpAmericanEngine {
  priv state : QdPutCallParityEngineBase
  priv iteration_scheme : &QdFpIterationScheme
  priv fp_equation : FixedPointEquation
}

///|
pub fn QdFpAmericanEngine::new(
  process : @equity.GeneralizedBlackScholesProcess?,
  iteration_scheme? : &QdFpIterationScheme,
  fp_equation~ : FixedPointEquation = Auto,
) -> QdFpAmericanEngine raise {
  let iteration_scheme = match iteration_scheme {
    Some(scheme) => scheme
    None => QdFpAmericanEngine::accurate_scheme()
  }
  {
    state: QdPutCallParityEngineBase::new(process),
    iteration_scheme,
    fp_equation,
  }
}

///|
let qd_fp_fast : Ref[&QdFpIterationScheme?] = { val: None, }

///|
let qd_fp_accurate : Ref[&QdFpIterationScheme?] = { val: None, }

///|
let qd_fp_high_precision : Ref[&QdFpIterationScheme?] = { val: None, }

///|
pub fn QdFpAmericanEngine::fast_scheme() -> &QdFpIterationScheme raise @base.QlError {
  if qd_fp_fast.val is Some(scheme) {
    return scheme
  }
  let scheme : &QdFpIterationScheme = QdFpLegendreScheme::new(7, 2, 7, 27)
  qd_fp_fast.val = Some(scheme)
  scheme
}

///|
pub fn QdFpAmericanEngine::accurate_scheme() -> &QdFpIterationScheme raise @base.QlError {
  if qd_fp_accurate.val is Some(scheme) {
    return scheme
  }
  let scheme : &QdFpIterationScheme = QdFpLegendreTanhSinhScheme::new(
    25, 5, 13, 1.0e-8,
  )
  qd_fp_accurate.val = Some(scheme)
  scheme
}

///|
pub fn QdFpAmericanEngine::high_precision_scheme() -> &QdFpIterationScheme raise @base.QlError {
  if qd_fp_high_precision.val is Some(scheme) {
    return scheme
  }
  let scheme : &QdFpIterationScheme = QdFpTanhSinhIterationScheme::new(
    10, 30, 1.0e-10,
  )
  qd_fp_high_precision.val = Some(scheme)
  scheme
}

///|
priv struct QdFpBoundaryEquation {
  strike : Double
  r : Double
  q : Double
  vol : Double
  boundary : (Double) -> Double raise
  integrator : &@integrals.Integrator
  phi : @distributions.NormalDistribution
  cdf : @distributions.CumulativeNormalDistribution
  use_equation_a : Bool
}

///|
fn QdFpBoundaryEquation::d(
  self : QdFpBoundaryEquation,
  t : Double,
  z : Double,
) -> (Double, Double) {
  let v = self.vol * t.sqrt()
  let d1 = (@math.ln(z) + (self.r - self.q) * t) / v + 0.5 * v
  (d1, d1 - v)
}

///|
fn QdFpBoundaryEquation::expiry_ratio(
  self : QdFpBoundaryEquation,
  alpha : Double,
) -> Double {
  if @ql_math.close_enough(self.q, 0.0) {
    alpha * self.r * (if self.q < 0.0 { -1.0 } else { 1.0 }) / @base.QL_EPSILON
  } else {
    alpha * self.r / self.q
  }
}

///|
fn QdFpBoundaryEquation::values_a(
  self : QdFpBoundaryEquation,
  tau : Double,
  b : Double,
) -> (Double, Double, Double) raise {
  let { r, q, strike, vol, phi, cdf, .. } = self
  let v = vol * tau.sqrt()
  let alpha = strike * @math.exp(-(r - q) * tau)
  if tau < @ql_math.squared(@base.QL_EPSILON) {
    if @ql_math.close_enough(b, strike) {
      let n = 1.0 / (@base.M_SQRT2 * @base.M_SQRTPI * v)
      return (n, n + 0.5, alpha)
    }
    if b > strike {
      return (0.0, 1.0, 0.0)
    }
    return (0.0, 0.0, self.expiry_ratio(alpha))
  }
  let stv = tau.sqrt() / vol
  // The Integrator interface also covers Gauss-Legendre. Its rule uses the
  // same nodes and descending summation as the fused C++ Legendre loop.
  let k12 = self.integrator.call(
    fn(y) raise {
      let m = 0.25 * tau * @ql_math.squared(1.0 + y)
      let df = @math.exp(q * tau - q * m)
      let boundary = (self.boundary)(tau - m)
      if y <= 5.0 * @base.QL_EPSILON - 1.0 {
        if @ql_math.close_enough(b, boundary) {
          df * stv / (@base.M_SQRT2 * @base.M_SQRTPI)
        } else {
          0.0
        }
      } else {
        let (dp, _) = self.d(m, b / boundary)
        df * (0.5 * tau * (y + 1.0) * cdf.evaluate(dp) + stv * phi.evaluate(dp))
      }
    },
    -1.0,
    1.0,
  )
  let k3 = self.integrator.call(
    fn(y) raise {
      let m = 0.25 * tau * @ql_math.squared(1.0 + y)
      let df = @math.exp(r * tau - r * m)
      let boundary = (self.boundary)(tau - m)
      if y <= 5.0 * @base.QL_EPSILON - 1.0 {
        if @ql_math.close_enough(b, boundary) {
          df * stv / (@base.M_SQRT2 * @base.M_SQRTPI)
        } else {
          0.0
        }
      } else {
        let (_, dm) = self.d(m, b / boundary)
        df * stv * phi.evaluate(dm)
      }
    },
    -1.0,
    1.0,
  )
  let (dp, dm) = self.d(tau, b / strike)
  let n = phi.evaluate(dm) / v + r * k3
  let denominator = phi.evaluate(dp) / v + cdf.evaluate(dp) + q * k12
  (n, denominator, alpha * n / denominator)
}

///|
fn QdFpBoundaryEquation::values_b(
  self : QdFpBoundaryEquation,
  tau : Double,
  b : Double,
) -> (Double, Double, Double) raise {
  let { r, q, strike, cdf, .. } = self
  let alpha = strike * @math.exp(-(r - q) * tau)
  if tau < @ql_math.squared(@base.QL_EPSILON) {
    if @ql_math.close_enough(b, strike) {
      return (0.5, 0.5, alpha)
    }
    if b < strike {
      return (0.0, 0.0, self.expiry_ratio(alpha))
    }
    return (1.0, 1.0, alpha)
  }
  fn integral(rate : Double, numerator : Bool) -> Double raise {
    self.integrator.call(
      fn(u) raise {
        let df = @math.exp(rate * u)
        let boundary = (self.boundary)(u)
        if u >= tau * (1.0 - 5.0 * @base.QL_EPSILON) {
          if @ql_math.close_enough(b, boundary) {
            0.5 * df
          } else {
            df * (if b < boundary { 0.0 } else { 1.0 })
          }
        } else {
          let (dp, dm) = self.d(tau - u, b / boundary)
          df * cdf.evaluate(if numerator { dm } else { dp })
        }
      },
      0.0,
      tau,
    )
  }
  let ni = integral(r, true)
  let di = integral(q, false)
  let (dp, dm) = self.d(tau, b / strike)
  let n = cdf.evaluate(dm) + r * ni
  let denominator = cdf.evaluate(dp) + q * di
  (n, denominator, alpha * n / denominator)
}

///|
fn QdFpBoundaryEquation::values(
  self : QdFpBoundaryEquation,
  tau : Double,
  b : Double,
) -> (Double, Double, Double) raise {
  if self.use_equation_a {
    self.values_a(tau, b)
  } else {
    self.values_b(tau, b)
  }
}

///|
fn QdFpBoundaryEquation::derivatives(
  self : QdFpBoundaryEquation,
  tau : Double,
  b : Double,
) -> (Double, Double) {
  let { strike, r, q, vol, phi, .. } = self
  if self.use_equation_a {
    if tau < @ql_math.squared(@base.QL_EPSILON) {
      if !@ql_math.close_enough(b, strike) {
        return (0.0, 0.0)
      }
      let sqrt_tau = tau.sqrt()
      let vol2 = vol * vol
      let dd = @base.M_1_SQRTPI *
        @base.M_SQRT_2 *
        (
          -(0.5 * vol2 + r - q) / (b * vol * vol2 * sqrt_tau) +
          1.0 / (b * vol * sqrt_tau)
        )
      let nd = @base.M_1_SQRTPI *
        @base.M_SQRT_2 *
        (-0.5 * vol2 + r - q) /
        (b * vol * vol2 * sqrt_tau)
      return (nd, dd)
    }
    let (dp, dm) = self.d(tau, b / strike)
    let dd = -phi.evaluate(dp) * dp / (b * vol * vol * tau) +
      phi.evaluate(dp) / (b * vol * tau.sqrt())
    let nd = -phi.evaluate(dm) * dm / (b * vol * vol * tau)
    (nd, dd)
  } else {
    let (dp, dm) = self.d(tau, b / strike)
    let scale = b * vol * tau.sqrt()
    (phi.evaluate(dm) / scale, phi.evaluate(dp) / scale)
  }
}

///|
pub impl QdPutCallParityEngine for QdFpAmericanEngine with fn base(self) {
  self.state
}

///|
pub impl QdPutCallParityEngine for QdFpAmericanEngine with fn calculate_put(
  self,
  s,
  strike,
  r,
  q,
  vol,
  maturity,
) raise {
  if r < 0.0 && q < r {
    return @base.ql_fail("double-boundary case q<r<0 for a put option is given")
  }
  let x_max = QdPlusAmericanEngine::x_max(strike, r, q)
  let scheme = self.iteration_scheme
  let nodes = scheme.get_number_of_chebyshev_interpolation_nodes()
  let qd_plus = QdPlusAmericanEngine::new(
    self.state.process,
    interpolation_points=nodes + 1,
    solver_type=Halley,
    eps=1.0e-8,
  )
  let interp = qd_plus.get_put_exercise_boundary(s, strike, r, q, vol, maturity)
  let sqrt_t = maturity.sqrt()
  let x = interp.nodes().map(z => 0.5 * sqrt_t * (1.0 + z))
  fn boundary(tau : Double) -> Double raise {
    let z = 2.0 * (tau.abs() / maturity).sqrt() - 1.0
    x_max *
    @math.exp(-qd_max(0.0, interp.value(z, allow_extrapolation=true)).sqrt())
  }
  fn h(value : Double) -> Double {
    @ql_math.squared(@math.ln(value / x_max))
  }
  let eqn = {
    strike,
    r,
    q,
    vol,
    boundary,
    integrator: scheme.get_fixed_point_integrator(),
    phi: @distributions.NormalDistribution::new(),
    cdf: @distributions.CumulativeNormalDistribution::new(),
    use_equation_a: self.fp_equation == FP_A ||
    (self.fp_equation == Auto && (r - q).abs() < 0.001),
  }
  let y = Array::make(x.length(), 0.0)
  for _ in 0..<scheme.get_number_of_jacobi_newton_fixed_point_steps() {
    for i in 1..<x.length() {
      let tau = @ql_math.squared(x[i])
      let b = boundary(tau)
      let (n, d, fv) = eqn.values(tau, b)
      y[i] = if tau < @base.QL_EPSILON {
        h(fv)
      } else {
        let (nd, dd) = eqn.derivatives(tau, b)
        let fd = strike *
          @math.exp(-(r - q) * tau) *
          (nd / d - dd * n / (d * d))
        h(b - (fv - b) / (fd - 1.0))
      }
    }
    interp.updateY(y)
  }
  for _ in 0..<scheme.get_number_of_naive_fixed_point_steps() {
    for i in 1..<x.length() {
      let tau = @ql_math.squared(x[i])
      let (_, _, fv) = eqn.values(tau, boundary(tau))
      y[i] = h(fv)
    }
    interp.updateY(y)
  }
  let premium_integrand = QdPlusAddOnValue::new(
    maturity,
    s,
    strike,
    r,
    q,
    vol,
    x_max,
    interp.as_interpolation(),
  )
  let add_on = scheme
    .get_exercise_boundary_to_price_integrator()
    .call(z => premium_integrand.call(z), 0.0, sqrt_t)
  let european_value = @formulas.BlackCalculator::new(
    @valuation.Put,
    strike,
    s * @math.exp((r - q) * maturity),
    vol * sqrt_t,
    discount=@math.exp(-r * maturity),
  ).value()
  qd_max(european_value, 0.0) + qd_max(0.0, add_on)
}

///|
pub impl @observe.Observable for QdFpAmericanEngine with fn node(self) {
  @observe.Observable::node(self.state.core)
}

///|
pub impl @valuation.AbstractPricingEngine for QdFpAmericanEngine with fn reset(
  self,
) {
  self.state.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for QdFpAmericanEngine with fn calculate(
  self,
) raise {
  QdPutCallParityEngine::calculate_qd(self)
}

///|
pub impl @valuation.AbstractPricingEngine for QdFpAmericanEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for QdFpAmericanEngine with fn core(
  self,
) {
  self.state.core
}
