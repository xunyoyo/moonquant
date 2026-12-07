// Ported from QuantLib v1.44 ql/models/volatility/garch.hpp.
// Ported from QuantLib v1.44 ql/models/volatility/garch.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Joseph Wang
// Copyright (C) 2012 Liquidnet Holdings, Inc.

///|
/// Initial parameter estimate strategy used when fitting a GARCH(1,1) model.
#derive(Eq)
pub(all) enum Mode {
  MomentMatchingGuess
  GammaGuess
  BestOfTwo
  DoubleOptimization
}

///|
let tolerance_level : Double = 1.0e-8

///|
/// GARCH(1,1) model for annualized volatilities.
pub struct Garch11 {
  priv mut alpha_ : Double
  priv mut beta_ : Double
  priv mut gamma_ : Double
  priv mut long_run_volatility : Double
  priv mut log_likelihood_ : Double
  priv mode_ : Mode
}

///|
/// Result of a GARCH calibration. The problem is absent when an optimizer
/// fails and the moment-matching estimate is used instead.
pub(all) struct Garch11CalibrationResult {
  problem : @optimization.Problem?
  alpha : Double
  beta : Double
  omega : Double
}

///|
pub fn Garch11::new(
  alpha : Double,
  beta : Double,
  long_run_volatility : Double,
) -> Garch11 {
  {
    alpha_: alpha,
    beta_: beta,
    gamma_: 1.0 - alpha - beta,
    long_run_volatility,
    log_likelihood_: 0.0,
    mode_: BestOfTwo,
  }
}

///|
pub fn Garch11::from_series(
  quotes : @fixings.TimeSeries[Double],
  mode~ : Mode = BestOfTwo,
) -> Garch11 raise {
  let model = {
    alpha_: 0.0,
    beta_: 0.0,
    gamma_: 0.0,
    long_run_volatility: 0.0,
    log_likelihood_: 0.0,
    mode_: mode,
  }
  model.calibrate(quotes)
  model
}

///|
pub fn Garch11::alpha(self : Garch11) -> Double {
  self.alpha_
}

///|
pub fn Garch11::beta(self : Garch11) -> Double {
  self.beta_
}

///|
pub fn Garch11::omega(self : Garch11) -> Double {
  self.long_run_volatility * self.gamma_
}

///|
pub fn Garch11::ltVol(self : Garch11) -> Double {
  self.long_run_volatility
}

///|
pub fn Garch11::logLikelihood(self : Garch11) -> Double {
  self.log_likelihood_
}

///|
pub fn Garch11::mode(self : Garch11) -> Mode {
  self.mode_
}

///|
pub fn Garch11::forecast(
  self : Garch11,
  return_value : Double,
  variance : Double,
) -> Double {
  self.gamma_ * self.long_run_volatility +
  self.alpha_ * return_value * return_value +
  self.beta_ * variance
}

///|
/// Converts returns into squared returns and calculates their running mean.
pub fn to_r2(values : ArrayView[Double]) -> (Array[Double], Double) {
  let squared = Array::make(values.length(), 0.0)
  let mut mean_squared = 0.0
  let mut weight = 1.0
  for i, value in values {
    let value_squared = value * value
    mean_squared = (1.0 - weight) * mean_squared + weight * value_squared
    squared[i] = value_squared
    weight /= weight + 1.0
  }
  (squared, mean_squared)
}

///|
fn garch_cost_value(
  squared_returns : ArrayView[Double],
  alpha : Double,
  beta : Double,
  omega : Double,
) -> Double {
  let mut total = 0.0
  let mut previous_squared_return = 0.0
  let mut variance = 0.0
  for value_squared in squared_returns {
    variance = omega + alpha * previous_squared_return + beta * variance
    total += @core_math.ln(variance) + value_squared / variance
    previous_squared_return = value_squared
  }
  if squared_returns.length() > 0 {
    total / (2.0 * squared_returns.length().to_double())
  } else {
    0.0
  }
}

///|
pub fn costFunction(
  values : ArrayView[Double],
  alpha : Double,
  beta : Double,
  omega : Double,
) -> Double {
  let (squared, _) = to_r2(values)
  garch_cost_value(squared[:], alpha, beta, omega)
}

///|
fn calibration_result(
  problem : @optimization.Problem?,
  alpha : Double,
  beta : Double,
  omega : Double,
) -> Garch11CalibrationResult {
  { problem, alpha, beta, omega, }
}

///|
fn fit_with_guess(
  squared_returns : Array[Double],
  optimizer : &@optimization.OptimizationMethod,
  criteria : @optimization.EndCriteria,
  constraint : @optimization.Constraint,
  initial_guess : @linear_algebra.QlArray,
) -> Garch11CalibrationResult raise {
  let cost = GarchCost::{ squared_returns, }
  let problem = @optimization.Problem::new(
    cost,
    constraint,
    initial_value=initial_guess,
  )
  ignore(
    @optimization.OptimizationMethod::minimize(optimizer, problem, criteria),
  )
  let optimum = problem.current_value()
  calibration_result(Some(problem), optimum[1], optimum[2], optimum[0])
}

///|
/// C++ overload declared at garch.hpp:171.
pub fn Garch11::calibrate_r2(
  mode : Mode,
  squared_returns : Array[Double],
  mean_squared : Double,
) -> Garch11CalibrationResult raise {
  let criteria = @optimization.EndCriteria::new(
    10000, 500, tolerance_level, tolerance_level, tolerance_level,
  )
  let optimizer = @optimization.Simplex::new(0.001)
  let optimizer_ref : &@optimization.OptimizationMethod = optimizer
  Garch11::calibrate_r2_with_method(
    mode, squared_returns, mean_squared, optimizer_ref, criteria,
  )
}

///|
/// C++ overload declared at garch.hpp:181.
pub fn Garch11::calibrate_r2_with_method(
  mode : Mode,
  squared_returns : Array[Double],
  mean_squared : Double,
  optimizer : &@optimization.OptimizationMethod,
  criteria : @optimization.EndCriteria,
) -> Garch11CalibrationResult raise {
  let count = squared_returns.length().to_double()
  @base.ql_require(count >= 4.0, "Data series is too short to fit GARCH model")
  @base.ql_require(mean_squared > 0.0, "Data series is constant")
  let centered = @linear_algebra.QlArray::from_iter(squared_returns.iter())
  for i in 0..<centered.length() {
    centered[i] = centered[i] - mean_squared
  }
  let max_lag = count.sqrt().to_int()
  let acf = @linear_algebra.autocovariances(centered, max_lag)
  @base.ql_require(acf[0] > 0.0, "Data series is constant")
  let mut gamma_lower = 0.0
  let mut alpha1 = 0.0
  let mut beta1 = 0.0
  let mut omega1 = 0.0
  let mut cost1 = @base.QL_MAX_REAL
  let mut alpha2 = 0.0
  let mut beta2 = 0.0
  let mut omega2 = 0.0
  let mut cost2 = @base.QL_MAX_REAL
  if mode != GammaGuess {
    let (lower, a, b, o) = initial_guess(acf, mean_squared, false)
    gamma_lower = lower
    alpha1 = a
    beta1 = b
    omega1 = o
    cost1 = garch_cost_value(squared_returns[:], a, b, o)
  }
  if mode != MomentMatchingGuess {
    let (lower, a, b, o) = initial_guess(acf, mean_squared, true)
    gamma_lower = lower
    alpha2 = a
    beta2 = b
    omega2 = o
    cost2 = garch_cost_value(squared_returns[:], a, b, o)
  }
  let constraint = @optimization.Constraint::new(implementation=GarchConstraint::{
    gamma_lower,
    gamma_upper: 1.0 - tolerance_level,
  })
  let (initial_alpha, initial_beta, initial_omega) = if cost1 <= cost2 {
    (alpha1, beta1, omega1)
  } else {
    (alpha2, beta2, omega2)
  }
  let initial = @linear_algebra.QlArray::new(3)
  initial[0] = initial_omega
  initial[1] = initial_alpha
  initial[2] = initial_beta
  if mode != DoubleOptimization {
    let fit = Ok(
      fit_with_guess(squared_returns, optimizer, criteria, constraint, initial),
    ) catch {
      error => Err(error)
    }
    return match fit {
      Ok(result) => result
      Err(_) =>
        calibration_result(None, initial_alpha, initial_beta, initial_omega)
    }
  }
  let first = Ok(
    fit_with_guess(
      squared_returns,
      optimizer,
      criteria,
      constraint,
      @linear_algebra.QlArray::from_iter([omega1, alpha1, beta1].iter()),
    ),
  ) catch {
    error => Err(error)
  }
  let second = Ok(
    fit_with_guess(
      squared_returns,
      optimizer,
      criteria,
      constraint,
      @linear_algebra.QlArray::from_iter([omega2, alpha2, beta2].iter()),
    ),
  ) catch {
    error => Err(error)
  }
  let first = match first {
    Ok(result) => result
    Err(_) => calibration_result(None, alpha1, beta1, omega1)
  }
  let second = match second {
    Ok(result) => result
    Err(_) => calibration_result(None, alpha2, beta2, omega2)
  }
  let first_cost = match first.problem {
    Some(_) =>
      if constraint.test_parameters(
          @linear_algebra.QlArray::from_iter(
            [first.omega, first.alpha, first.beta].iter(),
          ),
        ) {
        garch_cost_value(
          squared_returns[:],
          first.alpha,
          first.beta,
          first.omega,
        )
      } else {
        @base.QL_MAX_REAL
      }
    None => @base.QL_MAX_REAL
  }
  let second_cost = match second.problem {
    Some(_) =>
      if constraint.test_parameters(
          @linear_algebra.QlArray::from_iter(
            [second.omega, second.alpha, second.beta].iter(),
          ),
        ) {
        garch_cost_value(
          squared_returns[:],
          second.alpha,
          second.beta,
          second.omega,
        )
      } else {
        @base.QL_MAX_REAL
      }
    None => @base.QL_MAX_REAL
  }
  if first_cost <= second_cost {
    first
  } else {
    second
  }
}

///|
/// C++ overload declared at garch.hpp:193.
pub fn Garch11::calibrate_r2_with_guess(
  squared_returns : Array[Double],
  mean_squared : Double,
  optimizer : &@optimization.OptimizationMethod,
  criteria : @optimization.EndCriteria,
  initial_guess : @linear_algebra.QlArray,
) -> Garch11CalibrationResult raise {
  let centered = Array::map(squared_returns, value => value - mean_squared)
  Garch11::calibrate_r2_with_guess_centered(
    centered, optimizer, criteria, initial_guess,
  )
}

///|
/// C++ overload declared at garch.hpp:205.
pub fn Garch11::calibrate_r2_with_guess_centered(
  squared_returns : Array[Double],
  optimizer : &@optimization.OptimizationMethod,
  criteria : @optimization.EndCriteria,
  initial_guess : @linear_algebra.QlArray,
) -> Garch11CalibrationResult raise {
  let constraint = @optimization.Constraint::new(implementation=GarchConstraint::{
    gamma_lower: 0.0,
    gamma_upper: 1.0 - tolerance_level,
  })
  fit_with_guess(
    squared_returns, optimizer, criteria, constraint, initial_guess,
  )
}

///|
/// C++ overload declared at garch.hpp:216.
pub fn Garch11::calibrate_r2_with_constraint(
  squared_returns : Array[Double],
  mean_squared : Double,
  optimizer : &@optimization.OptimizationMethod,
  constraint : @optimization.Constraint,
  criteria : @optimization.EndCriteria,
  initial_guess : @linear_algebra.QlArray,
) -> Garch11CalibrationResult raise {
  let centered = Array::map(squared_returns, value => value - mean_squared)
  Garch11::calibrate_r2_with_constraint_centered(
    centered, optimizer, constraint, criteria, initial_guess,
  )
}

///|
/// C++ overload declared at garch.hpp:227.
pub fn Garch11::calibrate_r2_with_constraint_centered(
  squared_returns : Array[Double],
  optimizer : &@optimization.OptimizationMethod,
  constraint : @optimization.Constraint,
  criteria : @optimization.EndCriteria,
  initial_guess : @linear_algebra.QlArray,
) -> Garch11CalibrationResult raise {
  fit_with_guess(
    squared_returns, optimizer, criteria, constraint, initial_guess,
  )
}

///|
struct GarchCost {
  squared_returns : Array[Double]
}

///|
pub impl @optimization.CostFunction for GarchCost with fn value(self, x) {
  garch_cost_value(self.squared_returns[:], x[1], x[2], x[0])
}

///|
pub impl @optimization.CostFunction for GarchCost with fn values(self, x) {
  let residual = @linear_algebra.QlArray::new(self.squared_returns.length())
  let mut previous_squared_return = 0.0
  let mut variance = 0.0
  let norm = 2.0 * self.squared_returns.length().to_double()
  for i, value_squared in self.squared_returns {
    variance = x[0] + x[1] * previous_squared_return + x[2] * variance
    residual[i] = (@core_math.ln(variance) + value_squared / variance) / norm
    previous_squared_return = value_squared
  }
  residual
}

///|
struct GarchConstraint {
  gamma_lower : Double
  gamma_upper : Double
}

///|
struct AcfConstraint {
  gamma_lower : Double
  gamma_upper : Double
}

///|
impl @optimization.ConstraintImpl for AcfConstraint with fn is_satisfied(
  self,
  x,
) {
  @base.ql_require(x.length() >= 2, "size of parameters vector < 2")
  x[0] >= self.gamma_lower &&
  x[0] < self.gamma_upper &&
  x[1] >= 0.0 &&
  x[1] <= x[0]
}

///|
fn min_double(a : Double, b : Double) -> Double {
  if b < a {
    b
  } else {
    a
  }
}

///|
fn max_double(a : Double, b : Double) -> Double {
  if a < b {
    b
  } else {
    a
  }
}

///|
impl @optimization.ConstraintImpl for GarchConstraint with fn is_satisfied(
  self,
  x,
) {
  @base.ql_require(x.length() >= 3, "size of parameters vector < 3")
  x[0] > 0.0 &&
  x[1] >= 0.0 &&
  x[2] >= 0.0 &&
  x[1] + x[2] < self.gamma_upper &&
  x[1] + x[2] >= self.gamma_lower
}

///|
struct AcfFit {
  mean_squared : Double
  autocovariances : @linear_algebra.QlArray
  indices : Array[Int32]
}

///|
pub impl @optimization.LeastSquareProblem for AcfFit with fn size(self) {
  self.indices.length()
}

///|
fn AcfFit::acf_fit_values(
  self : AcfFit,
  x : @linear_algebra.QlArray,
  target : @linear_algebra.QlArray,
  fitted : @linear_algebra.QlArray,
) -> Unit {
  let a4 = self.autocovariances[0] + self.mean_squared * self.mean_squared
  let gamma = x[0]
  let beta = x[1]
  target[0] = self.mean_squared * self.mean_squared / a4
  fitted[0] = (
      1.0 - 3.0 * gamma * gamma - 2.0 * beta * beta + 4.0 * beta * gamma
    ) /
    (3.0 * (1.0 - gamma * gamma))
  target[1] = self.autocovariances[1] / a4
  fitted[1] = gamma * (1.0 - fitted[0]) - beta
  for i in 2..<self.indices.length() {
    let index = self.indices[i]
    target[i] = self.autocovariances[index] / a4
    fitted[i] = @core_math.pow(gamma, (index - 1).to_double()) * fitted[1]
  }
}

///|
pub impl @optimization.LeastSquareProblem for AcfFit with fn target_and_value(
  self,
  x,
  target,
  fitted,
) {
  self.acf_fit_values(x, target, fitted)
}

///|
pub impl @optimization.LeastSquareProblem for AcfFit with fn target_value_and_gradient(
  self,
  x,
  jacobian,
  target,
  fitted,
) {
  self.acf_fit_values(x, target, fitted)
  let a4 = self.autocovariances[0] + self.mean_squared * self.mean_squared
  let gamma = x[0]
  let beta = x[1]
  let w1 = 1.0 - 3.0 * gamma * gamma - 2.0 * beta * beta + 4.0 * beta * gamma
  let w2 = 1.0 - gamma * gamma
  jacobian.set(
    (0, 0),
    2.0 / 3.0 * ((2.0 * beta - 3.0 * gamma) * w2 + 2.0 * w1 * gamma) / (w2 * w2),
  )
  jacobian.set((0, 1), 4.0 / 3.0 * (gamma - beta) / w2)
  jacobian.set((1, 0), 1.0 - fitted[0] - gamma * jacobian[(0, 0)])
  jacobian.set((1, 1), -gamma * jacobian[(0, 1)] - 1.0)
  for i in 2..<self.indices.length() {
    let index = self.indices[i]
    let power = @core_math.pow(gamma, (index - 1).to_double())
    jacobian.set(
      (i, 0),
      (index - 1).to_double() * (power / gamma) * fitted[1] +
      power * jacobian[(1, 0)],
    )
    jacobian.set((i, 1), power * jacobian[(1, 1)])
  }
}

///|
fn initial_guess(
  acf : @linear_algebra.QlArray,
  mean_squared : Double,
  use_gamma_guess : Bool,
) -> (Double, Double, Double, Double) raise {
  let a4 = acf[0] + mean_squared * mean_squared
  let a = mean_squared * mean_squared / a4
  let b = acf[1] / a4
  let gamma_lower = if a <= 1.0 / 3.0 - tolerance_level {
    ((1.0 - 3.0 * a) / (3.0 - 3.0 * a)).sqrt() + tolerance_level
  } else {
    tolerance_level
  }
  let mut gamma = 0.0
  let mut beta = 0.0
  if use_gamma_guess {
    let mut count = 0
    for i in 2..<acf.length() {
      if acf[i] > 0.0 && acf[i - 1] > 0.0 && acf[i - 1] > acf[i] {
        gamma += acf[i] / acf[i - 1]
        count += 1
      }
    }
    if count > 0 {
      gamma /= count.to_double()
    }
    if gamma < gamma_lower {
      gamma = gamma_lower
    }
    beta = min_double(gamma, max_double(gamma * (1.0 - a) - b, 0.0))
  } else {
    gamma = gamma_lower + (1.0 - gamma_lower) * 0.5
    beta = min_double(gamma, max_double(gamma * (1.0 - a) - b, 0.0))
    if (a - 0.5).abs() < @base.QL_EPSILON {
      gamma = max_double(gamma_lower, -(1.0 + 4.0 * b * b) / (4.0 * b))
    } else if a > 1.0 - @base.QL_EPSILON {
      gamma = max_double(gamma_lower, -(1.0 + b * b) / (2.0 * b))
    } else {
      let discriminant = (3.0 * a - 1.0) *
        (2.0 * b * b + (1.0 - a) * (2.0 * a - 1.0))
      if discriminant >= 0.0 && 2.0 * a - 1.0 != 0.0 {
        let root = discriminant.sqrt()
        let beta1 = (b - root) / (2.0 * a - 1.0)
        let gamma1 = if beta1 >= tolerance_level &&
          beta1 <= 1.0 - tolerance_level {
          (beta1 + b) / (1.0 - a)
        } else {
          0.0
        }
        let beta2 = (b + root) / (2.0 * a - 1.0)
        let gamma2 = if gamma1 < gamma_lower &&
          beta2 >= tolerance_level &&
          beta2 <= 1.0 - tolerance_level {
          (beta2 + b) / (1.0 - a)
        } else {
          gamma1
        }
        if gamma2 >= gamma_lower {
          gamma = gamma2
        }
      }
    }
    beta = min_double(gamma, max_double(gamma * (1.0 - a) - b, 0.0))
  }
  let omega = mean_squared * (1.0 - gamma)
  let indices = []
  for i in 0..<acf.length() {
    if i < 2 || (acf[i] > 0.0 && acf[i - 1] > 0.0 && acf[i - 1] > acf[i]) {
      indices.push(i)
    }
  }
  let constraint = @optimization.Constraint::new(implementation=AcfConstraint::{
    gamma_lower,
    gamma_upper: 1.0 - tolerance_level,
  })
  let solver = @optimization.NonLinearLeastSquare::new(constraint)
  let initial = @linear_algebra.QlArray::new(2)
  initial[0] = gamma
  initial[1] = beta
  solver.set_initial_value(initial)
  let fit = AcfFit::{ mean_squared, autocovariances: acf, indices, }
  let result = solver.perform(fit)
  let fitted_gamma = result[0]
  let fitted_beta = result[1]
  let fitted_omega = mean_squared * (1.0 - fitted_gamma)
  let fitted_alpha = fitted_gamma - fitted_beta
  let valid = fitted_omega > 0.0 &&
    fitted_alpha >= 0.0 &&
    fitted_beta >= 0.0 &&
    fitted_alpha + fitted_beta < 1.0 - tolerance_level &&
    fitted_alpha + fitted_beta >= gamma_lower
  if valid {
    (gamma_lower, fitted_alpha, fitted_beta, fitted_omega)
  } else {
    (gamma_lower, gamma - beta, beta, omega)
  }
}

///|
/// Computes conditional volatilities and one-step-ahead forecast.
pub fn calculate(
  quote_series : @fixings.TimeSeries[Double],
  alpha : Double,
  beta : Double,
  omega : Double,
) -> @fixings.TimeSeries[Double] raise {
  let dates = quote_series.dates()
  @base.ql_require(
    dates.length() >= 2,
    "GARCH calculation requires at least two quotes",
  )
  let result = @fixings.TimeSeries::new()
  let mut return_value = quote_series.get(dates[0])
  let mut variance = return_value * return_value
  for i in 1..<dates.length() {
    variance = omega + alpha * return_value * return_value + beta * variance
    result.set(dates[i], variance.sqrt())
    return_value = quote_series.get(dates[i])
  }
  variance = omega + alpha * return_value * return_value + beta * variance
  let step = dates[dates.length() - 1].serial_number() -
    dates[dates.length() - 2].serial_number()
  result.set(dates[dates.length() - 1].add_days(step), variance.sqrt())
  result
}

///|
pub fn Garch11::calculate(
  self : Garch11,
  quote_series : @fixings.TimeSeries[Double],
) -> @fixings.TimeSeries[Double] raise {
  calculate(quote_series, self.alpha(), self.beta(), self.omega())
}

///|
pub fn Garch11::calibrate(
  self : Garch11,
  quote_series : @fixings.TimeSeries[Double],
) -> Unit raise {
  let criteria = @optimization.EndCriteria::new(
    10000, 500, tolerance_level, tolerance_level, tolerance_level,
  )
  let optimizer = @optimization.Simplex::new(0.001)
  let optimizer_ref : &@optimization.OptimizationMethod = optimizer
  self.calibrate_with_method(quote_series, optimizer_ref, criteria)
}

///|
pub fn Garch11::calibrate_with_method(
  self : Garch11,
  quote_series : @fixings.TimeSeries[Double],
  optimizer : &@optimization.OptimizationMethod,
  criteria : @optimization.EndCriteria,
) -> Unit raise {
  let (squared, mean_squared) = to_r2(quote_series.values()[:])
  let count = squared.length().to_double()
  @base.ql_require(count >= 4.0, "Data series is too short to fit GARCH model")
  @base.ql_require(mean_squared > 0.0, "Data series is constant")
  let centered = @linear_algebra.QlArray::from_iter(squared.iter())
  for i in 0..<centered.length() {
    centered[i] = centered[i] - mean_squared
  }
  let max_lag = count.sqrt().to_int()
  let acf = @linear_algebra.autocovariances(centered, max_lag)
  @base.ql_require(acf[0] > 0.0, "Data series is constant")
  let mut gamma_lower = 0.0
  let mut alpha1 = 0.0
  let mut beta1 = 0.0
  let mut omega1 = 0.0
  let mut cost1 = @base.QL_MAX_REAL
  let mut alpha2 = 0.0
  let mut beta2 = 0.0
  let mut omega2 = 0.0
  let mut cost2 = @base.QL_MAX_REAL
  if self.mode_ != GammaGuess {
    let (lower, a, b, o) = initial_guess(acf, mean_squared, false)
    gamma_lower = lower
    alpha1 = a
    beta1 = b
    omega1 = o
    cost1 = garch_cost_value(squared[:], a, b, o)
  }
  if self.mode_ != MomentMatchingGuess {
    let (lower, a, b, o) = initial_guess(acf, mean_squared, true)
    gamma_lower = lower
    alpha2 = a
    beta2 = b
    omega2 = o
    cost2 = garch_cost_value(squared[:], a, b, o)
  }
  let constraint = @optimization.Constraint::new(implementation=GarchConstraint::{
    gamma_lower,
    gamma_upper: 1.0 - tolerance_level,
  })
  let cost = GarchCost::{ squared_returns: squared, }
  let (initial_alpha, initial_beta, initial_omega) = if cost1 <= cost2 {
    (alpha1, beta1, omega1)
  } else {
    (alpha2, beta2, omega2)
  }
  let initial = @linear_algebra.QlArray::new(3)
  initial[0] = initial_omega
  initial[1] = initial_alpha
  initial[2] = initial_beta
  let problem = @optimization.Problem::new(
    cost,
    constraint,
    initial_value=initial,
  )
  ignore(
    @optimization.OptimizationMethod::minimize(optimizer, problem, criteria),
  )
  let optimum = problem.current_value()
  self.alpha_ = optimum[1]
  self.beta_ = optimum[2]
  self.gamma_ = 1.0 - self.alpha_ - self.beta_
  self.long_run_volatility = optimum[0] / self.gamma_
  self.log_likelihood_ = -problem.function_value()
}

///|
/// Calibrates a quote series with a caller supplied initial parameter guess.
/// This corresponds to the overload declared at garch.hpp:137.
pub fn Garch11::calibrate_with_guess(
  self : Garch11,
  quote_series : @fixings.TimeSeries[Double],
  optimizer : &@optimization.OptimizationMethod,
  criteria : @optimization.EndCriteria,
  initial_guess : @linear_algebra.QlArray,
) -> Unit raise {
  let (squared, mean_squared) = to_r2(quote_series.values()[:])
  let result = Garch11::calibrate_r2_with_guess(
    squared, mean_squared, optimizer, criteria, initial_guess,
  )
  self.alpha_ = result.alpha
  self.beta_ = result.beta
  self.gamma_ = 1.0 - self.alpha_ - self.beta_
  self.long_run_volatility = result.omega / self.gamma_
  self.log_likelihood_ = match result.problem {
    Some(problem) => -problem.function_value()
    None => -garch_cost_value(squared[:], self.alpha_, self.beta_, result.omega)
  }
}

///|
/// Iterator-shaped equivalent used by callers that already hold quote values.
pub fn Garch11::calibrate_values_with_guess(
  self : Garch11,
  values : ArrayView[Double],
  optimizer : &@optimization.OptimizationMethod,
  criteria : @optimization.EndCriteria,
  initial_guess : @linear_algebra.QlArray,
) -> Unit raise {
  let (squared, mean_squared) = to_r2(values)
  let result = Garch11::calibrate_r2_with_guess(
    squared, mean_squared, optimizer, criteria, initial_guess,
  )
  self.alpha_ = result.alpha
  self.beta_ = result.beta
  self.gamma_ = 1.0 - self.alpha_ - self.beta_
  self.long_run_volatility = result.omega / self.gamma_
  self.log_likelihood_ = match result.problem {
    Some(problem) => -problem.function_value()
    None => -garch_cost_value(squared[:], self.alpha_, self.beta_, result.omega)
  }
}

///|
pub impl @fixings.VolatilityCompositor for Garch11 with fn calculate(
  self,
  quote_series,
) {
  Garch11::calculate(self, quote_series)
}

///|
pub impl @fixings.VolatilityCompositor for Garch11 with fn calibrate(
  self,
  quote_series,
) {
  Garch11::calibrate(self, quote_series)
}
