// Ported from QuantLib v1.44 ql/pricingengines/vanilla/qdplusamericanengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/qdplusamericanengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2022 Klaus Spanderen

///|
/// Shared state for American engines that price calls by put-call symmetry.
pub struct QdPutCallParityEngineBase {
  core : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  // The C++ process_ is protected and may be empty for boundary calculations.
  process : @equity.GeneralizedBlackScholesProcess?
}

///|
pub fn QdPutCallParityEngineBase::new(
  process : @equity.GeneralizedBlackScholesProcess?,
) -> QdPutCallParityEngineBase raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  if process is Some(process) {
    @observe.Observable::node(core).register_with(
      @observe.Observable::node(process),
    )
  }
  { core, process, }
}

///|
/// Subclasses supply the protected C++ calculatePut hook and delegate
/// AbstractPricingEngine::calculate to calculate_qd (K0016, K0055).
pub(open) trait QdPutCallParityEngine: @instruments.OneAssetOptionEngine {
  fn base(Self) -> QdPutCallParityEngineBase
  fn calculate_put(Self, Double, Double, Double, Double, Double, Double) -> Double raise
  fn calculate_qd(Self) -> Unit raise = _
}

///|
impl QdPutCallParityEngine with fn calculate_qd(self) raise {
  let state = self.base()
  let arguments = state.core.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.American,
    "not an American option",
  )
  // The C++ StrikedTypePayoff dynamic cast uses the registered payoff view (K0056).
  guard arguments.payoff.bind(@instruments.as_striked_type_payoff)
    is Some(payoff) else {
    return @base.ql_require(false, "non-striked payoff given")
  }
  let process = match state.process {
    Some(process) => process
    None => @base.ql_fail("no process given")
  }
  let spot = @processes.StochasticProcess1D::x0(process)
  @base.ql_require(spot >= 0.0, "negative underlying given")
  let expiry = exercise.last_date()
  let maturity = @processes.StochasticProcess1D::time(process, expiry)
  let s = @processes.StochasticProcess1D::x0(process)
  let strike = payoff.strike()
  let risk_free = process.risk_free_rate().get()
  let r = -@math.ln(@yield.YieldTermStructure::discount(risk_free, expiry)) /
    maturity
  let dividends = process.dividend_yield().get()
  let q = -@math.ln(@yield.YieldTermStructure::discount(dividends, expiry)) /
    maturity
  let volatility = process.black_volatility().get()
  let vol = volatility.black_vol_time(maturity, strike)

  @base.ql_require(s >= 0.0, "zero or positive underlying value is required")
  @base.ql_require(strike >= 0.0, "zero or positive strike is required")
  @base.ql_require(vol >= 0.0, "zero or positive volatility is required")
  let value = match @instruments.TypePayoff::option_type(payoff) {
    Put =>
      qd_calculate_put_with_edge_cases(self, s, strike, r, q, vol, maturity)
    Call =>
      qd_calculate_put_with_edge_cases(self, strike, s, q, r, vol, maturity)
  }
  let results = state.core.get_results().instrument_results
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
  let exercise_value = @valuation.Payoff::evaluate(payoff, s)
  results.set_values(
    value=qd_max(value, exercise_value),
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
}

///|
// Preserve std::max's first operand when the comparison is unordered or tied.
fn qd_max(a : Double, b : Double) -> Double {
  if a < b {
    b
  } else {
    a
  }
}

///|
fn qd_european_put(
  s : Double,
  strike : Double,
  r : Double,
  q : Double,
  vol : Double,
  maturity : Double,
) -> Double raise {
  let black = @formulas.BlackCalculator::new(
    @valuation.Put,
    strike,
    s * @math.exp((r - q) * maturity),
    vol * maturity.sqrt(),
    discount=@math.exp(-r * maturity),
  )
  qd_max(0.0, black.value())
}

///|
fn qd_calculate_put_with_edge_cases(
  engine : &QdPutCallParityEngine,
  s : Double,
  strike : Double,
  r : Double,
  q : Double,
  vol : Double,
  maturity : Double,
) -> Double raise {
  if @ql_math.close(strike, 0.0) {
    return 0.0
  }
  if @ql_math.close(s, 0.0) {
    return qd_max(strike, strike * @math.exp(-r * maturity))
  }
  if r <= 0.0 && r <= q {
    return qd_european_put(s, strike, r, q, vol, maturity)
  }
  if @ql_math.close(vol, 0.0) {
    let intrinsic = t => {
      qd_max(0.0, strike * @math.exp(-r * t) - s * @math.exp(-q * t))
    }
    let npv0 = intrinsic(0.0)
    let npv_t = intrinsic(maturity)
    let extremum_time = if @ql_math.close_enough(r, q) {
      @base.QL_MAX_REAL
    } else {
      @math.ln(r * strike / (q * s)) / (r - q)
    }
    let endpoint_value = qd_max(npv0, npv_t)
    return if extremum_time > 0.0 && extremum_time < maturity {
      qd_max(endpoint_value, intrinsic(extremum_time))
    } else {
      endpoint_value
    }
  }
  engine.calculate_put(s, strike, r, q, vol, maturity)
}

///|
/// Early-exercise premium integrand for a transformed put exercise boundary.
pub struct QdPlusAddOnValue {
  priv maturity : Double
  priv spot : Double
  priv strike : Double
  priv r : Double
  priv q : Double
  priv vol : Double
  priv x_max : Double
  priv q_z : @interpolations.Interpolation
  priv phi : @distributions.CumulativeNormalDistribution
}

///|
pub fn QdPlusAddOnValue::new(
  maturity : Double,
  spot : Double,
  strike : Double,
  r : Double,
  q : Double,
  vol : Double,
  x_max : Double,
  q_z : @interpolations.Interpolation,
) -> QdPlusAddOnValue raise @base.QlError {
  let phi = @distributions.CumulativeNormalDistribution::new()
  { maturity, spot, strike, r, q, vol, x_max, q_z, phi, }
}

///|
/// Evaluates the integrand at the square root of the integration time.
pub fn QdPlusAddOnValue::call(
  self : QdPlusAddOnValue,
  z : Double,
) -> Double raise @base.QlError {
  let t = z * z
  let q = self.q_z.call(
    2.0 * (qd_max(0.0, self.maturity - t) / self.maturity).sqrt() - 1.0,
    allow_extrapolation=true,
  )
  let boundary = self.x_max * @math.exp(-qd_max(0.0, q).sqrt())
  let dr = @math.exp(-self.r * t)
  let dq = @math.exp(-self.q * t)
  let v = self.vol * t.sqrt()
  let discounted_spot = self.spot * dq
  let discounted_boundary = boundary * dr
  let risk_free_carry = self.r * self.strike * dr
  let dividend_carry = self.q * self.spot * dq
  if v >= @base.QL_EPSILON {
    if boundary > @base.QL_EPSILON {
      let dp = @math.ln(discounted_spot / discounted_boundary) / v + 0.5 * v
      2.0 *
      z *
      (
        risk_free_carry * self.phi.evaluate(-dp + v) -
        dividend_carry * self.phi.evaluate(-dp)
      )
    } else {
      0.0
    }
  } else if @ql_math.close_enough(discounted_spot, discounted_boundary) {
    z * (risk_free_carry - dividend_carry)
  } else if discounted_boundary > discounted_spot {
    2.0 * z * (risk_free_carry - dividend_carry)
  } else {
    0.0
  }
}

///|
/// Root solver for QdPlusAmericanEngine's put exercise boundary.
#derive(Eq)
pub(all) enum SolverType {
  Brent
  Newton
  Ridder
  Halley
  SuperHalley
}

///|
/// Li's QD+ approximation for American options.
pub struct QdPlusAmericanEngine {
  priv state : QdPutCallParityEngineBase
  priv interpolation_points : Int32
  priv solver_type : SolverType
  priv eps : Double
  priv max_iter : Int32
}

///|
/// Constructs a pricing engine. Pass None for standalone boundary calculations.
pub fn QdPlusAmericanEngine::new(
  process : @equity.GeneralizedBlackScholesProcess?,
  interpolation_points~ : Int32 = 8,
  solver_type~ : SolverType = Halley,
  eps~ : Double = 1.0e-6,
  max_iter~ : Int32 = @base.null(),
) -> QdPlusAmericanEngine raise @base.QlError {
  let state = QdPutCallParityEngineBase::new(process)
  let max_iter = if @base.is_null(max_iter) {
    match solver_type {
      Brent | Newton | Ridder => 100
      Halley | SuperHalley => 10
    }
  } else {
    max_iter
  }
  { state, interpolation_points, solver_type, eps, max_iter, }
}

///|
/// Returns the short-maturity put exercise boundary (Andersen and Lake, Table 2).
pub fn QdPlusAmericanEngine::x_max(
  strike : Double,
  r : Double,
  q : Double,
) -> Double raise @base.QlError {
  if r > 0.0 && q > 0.0 {
    let ratio = r / q
    strike * (if ratio < 1.0 { ratio } else { 1.0 })
  } else if r > 0.0 && q <= 0.0 {
    strike
  } else if r == 0.0 && q < 0.0 {
    strike
  } else if r == 0.0 && q >= 0.0 {
    0.0
  } else if r < 0.0 && q >= 0.0 {
    0.0
  } else if r < 0.0 && q < r {
    strike
  } else if r < 0.0 && r <= q && q < 0.0 {
    0.0
  } else {
    @base.ql_fail("internal error")
  }
}

///|
priv struct QdPlusBoundaryPoint {
  spot : Double
  dp : Double
  dm : Double
  cum_dp : Double
  pdf_dp : Double
  npv : Double
  theta : Double
  charm : Double
}

///|
priv struct QdPlusBoundaryEvaluator {
  tau : Double
  strike : Double
  sigma2 : Double
  v : Double
  r : Double
  q : Double
  dr : Double
  dq : Double
  lambda : Double
  alpha : Double
  beta : Double
  x_max : Double
  x_min : Double
  cdf : @distributions.CumulativeNormalDistribution
  pdf : @distributions.NormalDistribution
  mut evaluations : Int32
  mut point : QdPlusBoundaryPoint?
}

///|
fn QdPlusBoundaryEvaluator::new(
  s : Double,
  strike : Double,
  r : Double,
  q : Double,
  vol : Double,
  tau : Double,
) -> QdPlusBoundaryEvaluator raise @base.QlError {
  let cdf = @distributions.CumulativeNormalDistribution::new()
  let pdf = @distributions.NormalDistribution::new()
  let sigma2 = vol * vol
  let v = vol * tau.sqrt()
  let dr = @math.exp(-r * tau)
  let dq = @math.exp(-q * tau)
  let ddr = if (r * tau).abs() > 1.0e-5 {
    r / (1.0 - dr)
  } else {
    1.0 / (tau * (1.0 - 0.5 * r * tau * (1.0 - r * tau / 3.0)))
  }
  let omega = 2.0 * (r - q) / sigma2
  let discriminant = (@ql_math.squared(omega - 1.0) + 8.0 * ddr / sigma2).sqrt()
  let lambda = 0.5 * (-(omega - 1.0) - discriminant)
  let lambda_prime = 2.0 * ddr * ddr / (sigma2 * discriminant)
  let lambda_term = 2.0 * lambda + omega - 1.0
  let alpha = 2.0 * dr / (sigma2 * lambda_term)
  let beta = alpha * (ddr + lambda_prime / lambda_term) - lambda
  let x_max = QdPlusAmericanEngine::x_max(strike, r, q)
  let midpoint = 0.5 * (strike + s)
  let x_min = @base.QL_EPSILON *
    1.0e4 *
    (if x_max < midpoint { x_max } else { midpoint })
  {
    tau,
    strike,
    sigma2,
    v,
    r,
    q,
    dr,
    dq,
    lambda,
    alpha,
    beta,
    x_max,
    x_min,
    cdf,
    pdf,
    evaluations: 0,
    point: None,
  }
}

///|
fn QdPlusBoundaryEvaluator::point_at(
  self : QdPlusBoundaryEvaluator,
  s : Double,
) -> QdPlusBoundaryPoint {
  if self.point is Some(point) && s == point.spot {
    return point
  }
  let spot = qd_max(@base.QL_EPSILON, s)
  let dp = @math.ln(spot * self.dq / (self.strike * self.dr)) / self.v +
    0.5 * self.v
  let dm = dp - self.v
  let cum_dp = self.cdf.evaluate(-dp)
  let cum_dm = self.cdf.evaluate(-dm)
  let pdf_dp = self.pdf.evaluate(dp)
  let npv = self.dr * self.strike * cum_dm - spot * self.dq * cum_dp
  let theta = self.r * self.strike * self.dr * cum_dm -
    self.q * spot * self.dq * cum_dp -
    self.sigma2 * spot / (2.0 * self.v) * self.dq * pdf_dp
  let charm = -self.dq *
    (
      pdf_dp * ((self.r - self.q) / self.v - dm / (2.0 * self.tau)) +
      self.q * cum_dp
    )
  let point = { spot, dp, dm, cum_dp, pdf_dp, npv, theta, charm, }
  self.point = Some(point)
  point
}

///|
impl @solvers1d.SolverFunction for QdPlusBoundaryEvaluator with fn value(
  self,
  s,
) {
  self.evaluations += 1
  let point = self.point_at(s)
  let intrinsic = self.strike - s
  let first_term = (1.0 - self.dq * point.cum_dp) * s
  if @ql_math.close_enough(intrinsic, point.npv) {
    first_term + self.alpha * point.theta / self.dr
  } else {
    let difference = intrinsic - point.npv
    let c0 = -self.beta -
      self.lambda +
      self.alpha * point.theta / (self.dr * difference)
    first_term + (self.lambda + c0) * difference
  }
}

///|
fn QdPlusBoundaryEvaluator::first_derivative(
  self : QdPlusBoundaryEvaluator,
  s : Double,
) -> Double {
  let point = self.point_at(s)
  let delta_term = 1.0 - self.dq * point.cum_dp
  delta_term +
  self.dq / self.v * point.pdf_dp +
  self.beta * delta_term +
  self.alpha / self.dr * point.charm
}

///|
impl @solvers1d.SolverFunction for QdPlusBoundaryEvaluator with fn derivative(
  self,
  s,
) {
  Some(self.first_derivative(s))
}

///|
fn QdPlusBoundaryEvaluator::second_derivative(
  self : QdPlusBoundaryEvaluator,
  s : Double,
) -> Double {
  let point = self.point_at(s)
  let gamma = point.pdf_dp * self.dq / (self.v * s)
  let colour = gamma *
    (
      self.q +
      (self.r - self.q) * point.dp / self.v +
      (1.0 - point.dp * point.dm) / (2.0 * self.tau)
    )
  self.dq *
  (
    point.pdf_dp / (s * self.v) -
    point.pdf_dp * point.dp / (s * self.v * self.v)
  ) +
  self.beta * gamma +
  self.alpha / self.dr * colour
}

///|
// Moves one representable step toward the target for the solver's strict bracket.
fn qd_next_after(value : Double, target : Double) -> Double {
  if value == target {
    return target
  }
  if value == 0.0 {
    let bits = if target > 0.0 { 1UL } else { 0x8000000000000001UL }
    return bits.reinterpret_as_double()
  }
  let bits = value.reinterpret_as_uint64()
  let next = if (target > value) == (value > 0.0) {
    bits + 1UL
  } else {
    bits - 1UL
  }
  next.reinterpret_as_double()
}

///|
fn QdPlusAmericanEngine::solve_with_builtin(
  self : QdPlusAmericanEngine,
  evaluator : QdPlusBoundaryEvaluator,
  solver : @solvers1d.Solver1D,
  s : Double,
  max_iter : Int32,
  initial_guess? : Double,
) -> Double raise {
  solver.set_max_evaluations(max_iter)
  solver.set_lower_bound(evaluator.x_min)
  let fx_min = @solvers1d.SolverFunction::value(evaluator, evaluator.x_min)
  let mut x_max = qd_max(0.5 * (evaluator.x_max + s), evaluator.x_max)
  while @solvers1d.SolverFunction::value(evaluator, x_max) * fx_min > 0.0 &&
        evaluator.evaluations < self.max_iter {
    x_max *= 2.0
  }
  let guess = match initial_guess {
    Some(guess) if !@base.is_null(guess) => guess
    _ => 0.5 * (x_max + s)
  }
  let guess = if guess >= x_max {
    qd_next_after(x_max, -1.0)
  } else if guess <= evaluator.x_min {
    qd_next_after(evaluator.x_min, @base.QL_MAX_REAL)
  } else {
    guess
  }
  solver.solve_with_bracket(evaluator, self.eps, guess, evaluator.x_min, x_max)
}

///|
fn QdPlusAmericanEngine::solve_with_halley(
  self : QdPlusAmericanEngine,
  evaluator : QdPlusBoundaryEvaluator,
  s : Double,
) -> Double raise {
  for x = evaluator.x_max {
    let fx = @solvers1d.SolverFunction::value(evaluator, x)
    let f_prime = evaluator.first_derivative(x)
    let lf = fx * evaluator.second_derivative(x) / (f_prime * f_prime)
    let step = if self.solver_type == Halley {
      1.0 / (1.0 - 0.5 * lf) * fx / f_prime
    } else {
      (1.0 + 0.5 * lf / (1.0 - lf)) * fx / f_prime
    }
    let next = qd_max(evaluator.x_min, x - step)
    if (next - x).abs() < 0.5 * self.eps {
      break next
    }
    if evaluator.evaluations >= self.max_iter {
      if @ql_math.close(fx.abs(), 0.0) {
        break next
      }
      break self.solve_with_builtin(
        evaluator,
        @solvers1d.Brent::new().solver,
        s,
        10 * self.max_iter,
        initial_guess=next,
      )
    }
    continue next
  }
}

///|
/// Returns the number of function evaluations and the put exercise boundary at tau.
pub fn QdPlusAmericanEngine::put_exercise_boundary_at_tau(
  self : QdPlusAmericanEngine,
  s : Double,
  strike : Double,
  r : Double,
  q : Double,
  vol : Double,
  _maturity : Double,
  tau : Double,
) -> (Int32, Double) raise {
  if tau < @base.QL_EPSILON {
    return (0, QdPlusAmericanEngine::x_max(strike, r, q))
  }
  let evaluator = QdPlusBoundaryEvaluator::new(s, strike, r, q, vol, tau)
  let root = match self.solver_type {
    Brent =>
      self.solve_with_builtin(
        evaluator,
        @solvers1d.Brent::new().solver,
        s,
        self.max_iter,
      )
    Newton =>
      self.solve_with_builtin(
        evaluator,
        @solvers1d.Newton::new().solver,
        s,
        self.max_iter,
      )
    Ridder =>
      self.solve_with_builtin(
        evaluator,
        @solvers1d.Ridder::new().solver,
        s,
        self.max_iter,
      )
    Halley | SuperHalley => self.solve_with_halley(evaluator, s)
  }
  (evaluator.evaluations, root)
}

///|
/// Interpolates the squared log ratio of the exercise boundary to x_max.
pub fn QdPlusAmericanEngine::get_put_exercise_boundary(
  self : QdPlusAmericanEngine,
  s : Double,
  strike : Double,
  r : Double,
  q : Double,
  vol : Double,
  maturity : Double,
) -> @interpolations.ChebyshevInterpolation raise {
  let x_max = QdPlusAmericanEngine::x_max(strike, r, q)
  @interpolations.ChebyshevInterpolation::from_function(
    self.interpolation_points,
    fn(z) raise {
      let tau = 0.25 * maturity * @ql_math.squared(1.0 + z)
      let (_, boundary) = self.put_exercise_boundary_at_tau(
        s, strike, r, q, vol, maturity, tau,
      )
      @ql_math.squared(@math.ln(boundary / x_max))
    },
    points_type=SecondKind,
  )
}

///|
pub impl QdPutCallParityEngine for QdPlusAmericanEngine with fn base(self) {
  self.state
}

///|
pub impl QdPutCallParityEngine for QdPlusAmericanEngine with fn calculate_put(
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
  let q_z = self.get_put_exercise_boundary(s, strike, r, q, vol, maturity)
  let x_max = QdPlusAmericanEngine::x_max(strike, r, q)
  let integrand = QdPlusAddOnValue::new(
    maturity,
    s,
    strike,
    r,
    q,
    vol,
    x_max,
    q_z.as_interpolation(),
  )
  // Matches the QuantLib path for Boost 1.69 and later.
  let quadrature = @integrals.TanhSinhIntegral::new(relative_tolerance=self.eps)
  let add_on = @integrals.Integrator::call(
    quadrature,
    z => integrand.call(z),
    0.0,
    maturity.sqrt(),
  )
  @base.ql_require(
    add_on > -10.0 * self.eps,
    "negative early exercise value \{add_on}",
  )
  qd_european_put(s, strike, r, q, vol, maturity) + qd_max(0.0, add_on)
}

///|
pub impl @observe.Observable for QdPlusAmericanEngine with fn node(self) {
  @observe.Observable::node(self.state.core)
}

///|
pub impl @valuation.AbstractPricingEngine for QdPlusAmericanEngine with fn reset(
  self,
) {
  self.state.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for QdPlusAmericanEngine with fn calculate(
  self,
) raise {
  QdPutCallParityEngine::calculate_qd(self)
}

///|
pub impl @valuation.AbstractPricingEngine for QdPlusAmericanEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for QdPlusAmericanEngine with fn core(
  self,
) {
  self.state.core
}
