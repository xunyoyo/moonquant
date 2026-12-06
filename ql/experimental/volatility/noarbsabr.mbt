// Ported from QuantLib v1.44 ql/experimental/volatility/noarbsabr.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/noarbsabr.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
const BETA_MIN : Double = 0.01

///|
const BETA_MAX : Double = 0.99

///|
const EXPIRY_TIME_MAX : Double = 30.0

///|
const SIGMA_I_MIN : Double = 0.05

///|
const SIGMA_I_MAX : Double = 1.0

///|
const NU_MIN : Double = 0.01

///|
const NU_MAX : Double = 0.80

///|
const RHO_MIN : Double = -0.99

///|
const RHO_MAX : Double = 0.99

///|
const PHI_BY_TAU_CUTOFF : Double = 124.587

///|
const NSIM : Double = 2500000.0

///|
const TINY_PROB : Double = 1.0e-5

///|
const STRIKE_MIN : Double = 1.0e-6

///|
const INTEGRATION_ACCURACY : Double = 1.0e-7

///|
const FORWARD_ACCURACY : Double = 1.0e-6

///|
const FORWARD_SEARCH_STEP : Double = 0.001

///|
const DENSITY_LOWER_BOUND : Double = 1.0e-50

///|
const DENSITY_THRESHOLD : Double = 1.0e-100

///|
let tau_grid : Array[Double] = Array::makei(SABR_ABS_PROB_TAU_SIZE, i => {
  (i + 1).to_double() * 0.25
})

///|
let sigma_i_grid : Array[Double] = [
  1.0, 0.8, 0.7, 0.6, 0.5, 0.45, 0.4, 0.35, 0.3, 0.27, 0.24, 0.21, 0.18, 0.15, 0.125,
  0.1, 0.075, 0.05,
]

///|
let rho_grid : Array[Double] = [0.75, 0.5, 0.25, 0.0, -0.25, -0.5, -0.75]

///|
let nu_grid : Array[Double] = [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8]

///|
let beta_grid : Array[Double] = [
  0.01, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9,
]

///|
fn upper_bound(grid : Array[Double], value : Double) -> Int32 {
  let mut low = 0
  let mut high = grid.length()
  while low < high {
    let middle = low + (high - low) / 2
    if grid[middle] <= value {
      low = middle + 1
    } else {
      high = middle
    }
  }
  low
}

///|
fn upper_bound_reversed(grid : Array[Double], value : Double) -> Int32 {
  let mut low = 0
  let mut high = grid.length()
  while low < high {
    let middle = low + (high - low) / 2
    if grid[grid.length() - 1 - middle] <= value {
      low = middle + 1
    } else {
      high = middle
    }
  }
  low
}

///|
fn min_real(left : Double, right : Double) -> Double {
  if right < left {
    right
  } else {
    left
  }
}

///|
fn max_real(left : Double, right : Double) -> Double {
  if left < right {
    right
  } else {
    left
  }
}

///|
fn gamma_q(a : Double, x : Double) -> Double raise @base.QlError {
  if x < a + 1.0 {
    1.0 - @distributions.incomplete_gamma_function(a, x)
  } else {
    // The continued fraction gives the upper tail directly.
    @distributions.incomplete_gamma_function_continued_fraction_repr(a, x)
  }
}

///|
fn gamma_q_inverse(
  a : Double,
  probability : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    probability >= 0.0 && probability <= 1.0,
    "probability out of range",
  )
  if probability == 1.0 {
    return 0.0
  }
  if probability == 0.0 {
    return @base.QL_MAX_REAL
  }
  let mut low = 0.0
  let mut high = if a > 1.0 { a } else { 1.0 }
  while gamma_q(a, high) > probability {
    high *= 2.0
  }
  for _ in 0..<160 {
    let middle = (low + high) / 2.0
    if gamma_q(a, middle) > probability {
      low = middle
    } else {
      high = middle
    }
    if high - low <= 4.0 * @base.QL_EPSILON * (1.0 + middle) {
      break
    }
  }
  (low + high) / 2.0
}

///|
/// Multilinear interpolation of the tabulated SABR absorption probability.
pub struct D0Interpolator {
  priv expiry_time_ : Double
  priv beta_ : Double
  priv nu_ : Double
  priv rho_ : Double
  priv gamma_ : Double
  priv sigma_i_ : Double
}

///|
pub fn D0Interpolator::new(
  forward : Double,
  expiry_time : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
) -> D0Interpolator {
  {
    expiry_time_: expiry_time,
    beta_: beta,
    nu_: nu,
    rho_: rho,
    gamma_: 1.0 / (2.0 * (1.0 - beta)),
    sigma_i_: alpha * @core_math.pow(forward, beta - 1.0),
  }
}

///|
fn D0Interpolator::phi(
  self : D0Interpolator,
  d0 : Double,
) -> Double raise @base.QlError {
  if d0 < 1.0e-14 {
    PHI_BY_TAU_CUTOFF * self.expiry_time_
  } else {
    gamma_q_inverse(self.gamma_, d0) * self.expiry_time_
  }
}

///|
fn D0Interpolator::d0(
  self : D0Interpolator,
  phi : Double,
) -> Double raise @base.QlError {
  gamma_q(self.gamma_, max_real(0.0, phi / self.expiry_time_))
}

///|
pub fn D0Interpolator::call(
  self : D0Interpolator,
) -> Double raise @base.QlError {
  let mut tau_index = upper_bound(tau_grid, self.expiry_time_)
  if tau_index == tau_grid.length() {
    tau_index -= 1
  }
  let mut expiry_time = self.expiry_time_
  if tau_index == 0 {
    tau_index += 1
    expiry_time = tau_grid[0]
  }
  let tau_lambda = (expiry_time - tau_grid[tau_index - 1]) /
    (tau_grid[tau_index] - tau_grid[tau_index - 1])

  let mut sigma_index = sigma_i_grid.length() -
    upper_bound_reversed(sigma_i_grid, self.sigma_i_)
  if sigma_index == 0 {
    sigma_index += 1
  }
  let sigma_lambda = (self.sigma_i_ - sigma_i_grid[sigma_index - 1]) /
    (sigma_i_grid[sigma_index] - sigma_i_grid[sigma_index - 1])

  let mut rho_index = rho_grid.length() -
    upper_bound_reversed(rho_grid, self.rho_)
  if rho_index == 0 {
    rho_index += 1
  }
  if rho_index == rho_grid.length() {
    rho_index -= 1
  }
  let rho_lambda = (self.rho_ - rho_grid[rho_index - 1]) /
    (rho_grid[rho_index] - rho_grid[rho_index - 1])

  let mut nu_index = upper_bound(nu_grid, self.nu_)
  if nu_index == nu_grid.length() {
    nu_index -= 1
  }
  let lower_nu = if nu_index > 0 { nu_grid[nu_index - 1] } else { 0.0 }
  let nu_lambda = (self.nu_ - lower_nu) / (nu_grid[nu_index] - lower_nu)

  let beta_index = upper_bound(beta_grid, self.beta_)
  let upper_beta = if beta_index == SABR_ABS_PROB_BETA_SIZE {
    1.0
  } else {
    beta_grid[beta_index]
  }
  let beta_lambda = (self.beta_ - beta_grid[beta_index - 1]) /
    (upper_beta - beta_grid[beta_index - 1])

  let mut phi_result = 0.0
  for tau_side in -1..<=0 {
    for sigma_side in -1..<=0 {
      for rho_side in -1..<=0 {
        for nu_side in -1..<=0 {
          for beta_side in -1..<=0 {
            let phi_value = if nu_side == -1 && nu_index == 0 {
              0.5 /
              (
                self.sigma_i_ *
                self.sigma_i_ *
                (1.0 - self.beta_) *
                (1.0 - self.beta_)
              )
            } else if beta_side == 0 && beta_index == SABR_ABS_PROB_BETA_SIZE {
              self.phi(TINY_PROB)
            } else {
              let count = sabrabsprob_at(
                tau_index + tau_side,
                sigma_index + sigma_side,
                rho_index + rho_side,
                nu_index + nu_side,
                beta_index + beta_side,
              )
              self.phi(count.to_double() / NSIM)
            }
            let tau_weight = if tau_side == -1 {
              1.0 - tau_lambda
            } else {
              tau_lambda
            }
            let sigma_weight = if sigma_side == -1 {
              1.0 - sigma_lambda
            } else {
              sigma_lambda
            }
            let rho_weight = if rho_side == -1 {
              1.0 - rho_lambda
            } else {
              rho_lambda
            }
            let nu_weight = if nu_side == -1 {
              1.0 - nu_lambda
            } else {
              nu_lambda
            }
            let beta_weight = if beta_side == -1 {
              1.0 - beta_lambda
            } else {
              beta_lambda
            }
            phi_result += phi_value *
              tau_weight *
              sigma_weight *
              rho_weight *
              nu_weight *
              beta_weight
          }
        }
      }
    }
  }
  self.d0(phi_result)
}

///|
/// No-arbitrage SABR distribution with absorbing mass at zero.
pub struct NoArbSabrModel {
  priv expiry_time_ : Double
  priv external_forward_ : Double
  priv alpha_ : Double
  priv beta_ : Double
  priv nu_ : Double
  priv rho_ : Double
  priv mut abs_prob_ : Double
  priv mut fmin_ : Double
  priv mut fmax_ : Double
  priv mut forward_ : Double
  priv mut numerical_integral_over_p_ : Double
  priv mut numerical_forward_ : Double
  priv integrator_ : @integrals.GaussLobattoIntegral
}

///|
pub fn NoArbSabrModel::new(
  expiry_time : Double,
  forward : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
) -> NoArbSabrModel raise {
  @base.ql_require(
    expiry_time > 0.0 && expiry_time <= EXPIRY_TIME_MAX,
    "expiryTime (\{expiry_time}) out of bounds",
  )
  @base.ql_require(forward > 0.0, "forward (\{forward}) must be positive")
  @base.ql_require(
    beta >= BETA_MIN && beta <= BETA_MAX,
    "beta (\{beta}) out of bounds",
  )
  let sigma_i = alpha * @core_math.pow(forward, beta - 1.0)
  @base.ql_require(
    sigma_i >= SIGMA_I_MIN && sigma_i <= SIGMA_I_MAX,
    "sigmaI = alpha*forward^(beta-1.0) (\{sigma_i}) out of bounds, alpha=\{alpha} beta=\{beta} forward=\{forward}",
  )
  @base.ql_require(nu >= NU_MIN && nu <= NU_MAX, "nu (\{nu}) out of bounds")
  @base.ql_require(
    rho >= RHO_MIN && rho <= RHO_MAX,
    "rho (\{rho}) out of bounds",
  )

  let model = {
    expiry_time_: expiry_time,
    external_forward_: forward,
    alpha_: alpha,
    beta_: beta,
    nu_: nu,
    rho_: rho,
    abs_prob_: 0.0,
    fmin_: forward,
    fmax_: forward,
    forward_: forward,
    numerical_integral_over_p_: 0.0,
    numerical_forward_: forward,
    integrator_: @integrals.GaussLobattoIntegral::new(
      10000,
      INTEGRATION_ACCURACY,
    ),
  }

  let mut density_at_max = model.p(model.fmax_)
  while density_at_max >
        max_real(
          INTEGRATION_ACCURACY / max_real(1.0, model.fmax_ - model.fmin_),
          DENSITY_THRESHOLD,
        ) {
    model.fmax_ *= 2.0
    density_at_max = model.p(model.fmax_)
  }
  let mut density_at_min = model.p(model.fmin_)
  while density_at_min >
        max_real(
          INTEGRATION_ACCURACY / max_real(1.0, model.fmax_ - model.fmin_),
          DENSITY_THRESHOLD,
        ) {
    model.fmin_ *= 0.5
    density_at_min = model.p(model.fmin_)
  }
  model.fmin_ = max_real(STRIKE_MIN, model.fmin_)
  @base.ql_require(
    model.fmax_ > model.fmin_,
    "could not find a reasonable integration domain",
  )

  model.abs_prob_ = D0Interpolator::new(
    forward, expiry_time, alpha, beta, nu, rho,
  ).call()
  let start = (forward - STRIKE_MIN).sqrt()
  let solver = @solvers1d.Brent::new()
  let function : &@solvers1d.SolverFunction = ForwardErrorFunction::{ model, }
  let solve_result = Ok(
    solver.solve_with_step(
      function,
      FORWARD_ACCURACY,
      start,
      min_real(FORWARD_SEARCH_STEP, start / 2.0),
    ),
  ) catch {
    error => Err(error)
  }
  model.forward_ = match solve_result {
    Ok(root) => root * root + STRIKE_MIN
    Err(_) => forward
  }
  let error = model.forward_error((model.forward_ - STRIKE_MIN).sqrt())
  model.numerical_forward_ = error + model.external_forward_
  model
}

///|
priv struct ForwardErrorFunction {
  model : NoArbSabrModel
}

///|
impl @solvers1d.SolverFunction for ForwardErrorFunction with fn value(
  self,
  forward,
) {
  self.model.forward_error(forward)
}

///|
impl @solvers1d.SolverFunction for ForwardErrorFunction with fn derivative(
  _self,
  _forward,
) {
  None
}

///|
fn NoArbSabrModel::p(
  self : NoArbSabrModel,
  f : Double,
) -> Double raise @base.QlError {
  if f < DENSITY_LOWER_BOUND || self.forward_ < DENSITY_LOWER_BOUND {
    return 0.0
  }
  let f_one_minus_beta = @core_math.pow(f, 1.0 - self.beta_)
  let forward_one_minus_beta = @core_math.pow(self.forward_, 1.0 - self.beta_)
  let zf = f_one_minus_beta / (self.alpha_ * (1.0 - self.beta_))
  let zfwd = forward_one_minus_beta / (self.alpha_ * (1.0 - self.beta_))
  let z = zfwd - zf
  let jmzf = (1.0 +
  2.0 * self.rho_ * self.nu_ * zf +
  self.nu_ * self.nu_ * zf * zf).sqrt()
  let jz = (1.0 - 2.0 * self.rho_ * self.nu_ * z + self.nu_ * self.nu_ * z * z).sqrt()
  let xz = @core_math.ln((jz - self.rho_ + self.nu_ * z) / (1.0 - self.rho_)) /
    self.nu_
  let bp_b = self.beta_ / forward_one_minus_beta
  let kappa1 = 0.125 * self.nu_ * self.nu_ * (2.0 - 3.0 * self.rho_ * self.rho_) -
    0.25 * self.rho_ * self.nu_ * self.alpha_ * bp_b
  let gamma = 1.0 / (2.0 * (1.0 - self.beta_))
  let sqrt_one_minus_rho2 = (1.0 - self.rho_ * self.rho_).sqrt()
  let h = 0.5 *
    self.beta_ *
    self.rho_ /
    ((1.0 - self.beta_) * jmzf * jmzf) *
    (
      self.nu_ * zf * @core_math.ln(zf * jz / zfwd) +
      (1.0 + self.rho_ * self.nu_ * zf) /
      sqrt_one_minus_rho2 *
      (
        @core_math.atan((self.nu_ * z - self.rho_) / sqrt_one_minus_rho2) +
        @core_math.atan(self.rho_ / sqrt_one_minus_rho2)
      )
    )
  @core_math.pow(jz, -1.5) /
  (self.alpha_ * @core_math.pow(f, self.beta_) * self.expiry_time_) *
  @core_math.pow(zf, 1.0 - gamma) *
  @core_math.pow(zfwd, gamma) *
  @core_math.exp(
    -(xz * xz) / (2.0 * self.expiry_time_) + (h + kappa1 * self.expiry_time_),
  ) *
  @distributions.modified_bessel_function_i_exponentially_weighted(
    gamma,
    zfwd * zf / self.expiry_time_,
  )
}

///|
fn NoArbSabrModel::forward_error(
  self : NoArbSabrModel,
  forward_root : Double,
) -> Double raise {
  self.forward_ = forward_root * forward_root + STRIKE_MIN
  self.numerical_integral_over_p_ = @integrals.Integrator::call(
    self.integrator_,
    f => self.p(f),
    self.fmin_,
    self.fmax_,
  )
  self.option_price(0.0) - self.external_forward_
}

///|
pub fn NoArbSabrModel::option_price(
  self : NoArbSabrModel,
  strike : Double,
) -> Double raise {
  if self.p(max_real(self.forward_, strike)) < DENSITY_THRESHOLD {
    return 0.0
  }
  let integral = @integrals.Integrator::call(
    self.integrator_,
    f => max_real(f - strike, 0.0) * self.p(f),
    strike,
    max_real(self.fmax_, 2.0 * strike),
  )
  (1.0 - self.abs_prob_) * (integral / self.numerical_integral_over_p_)
}

///|
pub fn NoArbSabrModel::digital_option_price(
  self : NoArbSabrModel,
  strike : Double,
) -> Double raise {
  if strike < @base.QL_MIN_POSITIVE_REAL {
    return 1.0
  }
  if self.p(max_real(self.forward_, strike)) < DENSITY_THRESHOLD {
    return 0.0
  }
  let integral = @integrals.Integrator::call(
    self.integrator_,
    f => self.p(f),
    strike,
    max_real(self.fmax_, 2.0 * strike),
  )
  (1.0 - self.abs_prob_) * (integral / self.numerical_integral_over_p_)
}

///|
pub fn NoArbSabrModel::density(
  self : NoArbSabrModel,
  strike : Double,
) -> Double raise @base.QlError {
  self.p(strike) * (1.0 - self.abs_prob_) / self.numerical_integral_over_p_
}

///|
pub fn NoArbSabrModel::forward(self : NoArbSabrModel) -> Double {
  self.external_forward_
}

///|
pub fn NoArbSabrModel::numerical_forward(self : NoArbSabrModel) -> Double {
  self.numerical_forward_
}

///|
pub fn NoArbSabrModel::expiry_time(self : NoArbSabrModel) -> Double {
  self.expiry_time_
}

///|
pub fn NoArbSabrModel::alpha(self : NoArbSabrModel) -> Double {
  self.alpha_
}

///|
pub fn NoArbSabrModel::beta(self : NoArbSabrModel) -> Double {
  self.beta_
}

///|
pub fn NoArbSabrModel::nu(self : NoArbSabrModel) -> Double {
  self.nu_
}

///|
pub fn NoArbSabrModel::rho(self : NoArbSabrModel) -> Double {
  self.rho_
}

///|
pub fn NoArbSabrModel::absorption_probability(self : NoArbSabrModel) -> Double {
  self.abs_prob_
}
