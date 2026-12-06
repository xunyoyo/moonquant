// Ported from QuantLib v1.44 ql/termstructures/volatility/sabr.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/sabr.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Mario Pucci
// Copyright (C) 2006 StatPro Italia srl
// Copyright (C) 2015 Peter Caspers
// Copyright (C) 2019 Klaus Spanderen

///|
pub fn unsafe_sabr_lognormal_volatility(
  strike : Double,
  forward : Double,
  expiry_time : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
) -> Double {
  let one_minus_beta = 1.0 - beta
  let a = @core_math.pow(forward * strike, one_minus_beta)
  let sqrt_a = a.sqrt()
  let log_m = if !@math.close(forward, strike) {
    @core_math.ln(forward / strike)
  } else {
    let epsilon = (forward - strike) / strike
    epsilon - 0.5 * epsilon * epsilon
  }
  let z = nu / alpha * sqrt_a * log_m
  let b = 1.0 - 2.0 * rho * z + z * z
  let c = one_minus_beta * one_minus_beta * log_m * log_m
  let tmp = (b.sqrt() + z - rho) / (1.0 - rho)
  let xx = @core_math.ln(tmp)
  let d = sqrt_a * (1.0 + c / 24.0 + c * c / 1920.0)
  let correction = 1.0 +
    expiry_time *
    (
      one_minus_beta * one_minus_beta * alpha * alpha / (24.0 * a) +
      0.25 * rho * beta * nu * alpha / sqrt_a +
      (2.0 - 3.0 * rho * rho) * (nu * nu / 24.0)
    )
  let multiplier = if (z * z).abs() > @base.QL_EPSILON * 10.0 {
    z / xx
  } else {
    1.0 - 0.5 * rho * z - (3.0 * rho * rho - 2.0) * z * z / 12.0
  }
  alpha / d * multiplier * correction
}

///|
pub fn unsafe_shifted_sabr_volatility(
  strike : Double,
  forward : Double,
  expiry_time : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  shift : Double,
  volatility_type~ : @volatility.VolatilityType = ShiftedLognormal,
) -> Double {
  if volatility_type == @volatility.Normal {
    unsafe_sabr_normal_volatility(
      strike + shift,
      forward + shift,
      expiry_time,
      alpha,
      beta,
      nu,
      rho,
    )
  } else {
    unsafe_sabr_lognormal_volatility(
      strike + shift,
      forward + shift,
      expiry_time,
      alpha,
      beta,
      nu,
      rho,
    )
  }
}

///|
pub fn unsafe_sabr_normal_volatility(
  strike : Double,
  forward : Double,
  expiry_time : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
) -> Double {
  let one_minus_beta = 1.0 - beta
  let minus_beta = -beta
  let a = @core_math.pow(forward * strike, one_minus_beta)
  let sqrt_a = a.sqrt()
  let log_m = if !@math.close(forward, strike) {
    @core_math.ln(forward / strike)
  } else {
    let epsilon = (forward - strike) / strike
    epsilon - 0.5 * epsilon * epsilon
  }
  let z = nu / alpha * sqrt_a * log_m
  let b = 1.0 - 2.0 * rho * z + z * z
  let c = one_minus_beta * one_minus_beta * log_m * log_m
  let d = log_m * log_m
  let tmp = (b.sqrt() + z - rho) / (1.0 - rho)
  let xx = @core_math.ln(tmp)
  let e1 = 1.0 + d / 24.0 + d * d / 1920.0
  let e2 = 1.0 + c / 24.0 + c * c / 1920.0
  let e = e1 / e2
  let correction = 1.0 +
    expiry_time *
    (
      minus_beta * (2.0 - beta) * alpha * alpha / (24.0 * a) +
      0.25 * rho * beta * nu * alpha / sqrt_a +
      (2.0 - 3.0 * rho * rho) * (nu * nu / 24.0)
    )
  let multiplier = if (z * z).abs() > @base.QL_EPSILON * 10.0 {
    z / xx
  } else {
    1.0 - 0.5 * rho * z - (3.0 * rho * rho - 2.0) * z * z / 12.0
  }
  let f = alpha * @core_math.pow(forward * strike, beta / 2.0)
  f * e * multiplier * correction
}

///|
pub fn unsafe_sabr_volatility(
  strike : Double,
  forward : Double,
  expiry_time : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  volatility_type~ : @volatility.VolatilityType = ShiftedLognormal,
) -> Double {
  if volatility_type == @volatility.Normal {
    unsafe_sabr_normal_volatility(
      strike, forward, expiry_time, alpha, beta, nu, rho,
    )
  } else {
    unsafe_sabr_lognormal_volatility(
      strike, forward, expiry_time, alpha, beta, nu, rho,
    )
  }
}

///|
pub fn validate_sabr_parameters(
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
) -> Unit raise @base.QlError {
  if !(alpha > 0.0) {
    @base.ql_require(false, "alpha must be positive: \{alpha} not allowed")
  }
  if !(beta >= 0.0 && beta <= 1.0) {
    @base.ql_require(false, "beta must be in (0.0, 1.0): \{beta} not allowed")
  }
  if !(nu >= 0.0) {
    @base.ql_require(false, "nu must be non negative: \{nu} not allowed")
  }
  if !(rho * rho < 1.0) {
    @base.ql_require(
      false,
      "rho square must be less than one: \{rho} not allowed",
    )
  }
}

///|
pub fn sabr_volatility(
  strike : Double,
  forward : Double,
  expiry_time : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  volatility_type~ : @volatility.VolatilityType = ShiftedLognormal,
) -> Double raise @base.QlError {
  if !(strike > 0.0) {
    @base.ql_require(
      false,
      "strike must be positive: \{@base.rate(strike)} not allowed",
    )
  }
  if !(forward > 0.0) {
    @base.ql_require(
      false,
      "at the money forward rate must be positive: \{@base.rate(forward)} not allowed",
    )
  }
  if !(expiry_time >= 0.0) {
    @base.ql_require(
      false,
      "expiry time must be non-negative: \{expiry_time} not allowed",
    )
  }
  validate_sabr_parameters(alpha, beta, nu, rho)
  unsafe_sabr_volatility(
    strike,
    forward,
    expiry_time,
    alpha,
    beta,
    nu,
    rho,
    volatility_type~,
  )
}

///|
pub fn shifted_sabr_volatility(
  strike : Double,
  forward : Double,
  expiry_time : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  shift : Double,
  volatility_type~ : @volatility.VolatilityType = ShiftedLognormal,
) -> Double raise @base.QlError {
  if !(strike + shift > 0.0) {
    @base.ql_require(
      false,
      "strike+shift must be positive: \{@base.rate(strike)}+\{@base.rate(shift)} not allowed",
    )
  }
  if !(forward + shift > 0.0) {
    @base.ql_require(
      false,
      "at the money forward rate + shift must be positive: \{@base.rate(forward)} \{@base.rate(shift)} not allowed",
    )
  }
  if !(expiry_time >= 0.0) {
    @base.ql_require(
      false,
      "expiry time must be non-negative: \{expiry_time} not allowed",
    )
  }
  validate_sabr_parameters(alpha, beta, nu, rho)
  unsafe_shifted_sabr_volatility(
    strike,
    forward,
    expiry_time,
    alpha,
    beta,
    nu,
    rho,
    shift,
    volatility_type~,
  )
}

///|
priv struct SabrFlochKennedy {
  forward : Double
  alpha : Double
  beta : Double
  nu : Double
  rho : Double
  expiry_time : Double
}

///|
fn SabrFlochKennedy::y(self : SabrFlochKennedy, strike : Double) -> Double {
  -1.0 /
  (1.0 - self.beta) *
  (
    @core_math.pow(self.forward, 1.0 - self.beta) -
    @core_math.pow(strike, 1.0 - self.beta)
  )
}

///|
fn SabrFlochKennedy::d_integral(
  self : SabrFlochKennedy,
  strike : Double,
) -> Double {
  let y = self.y(strike)
  1.0 /
  self.nu *
  @core_math.ln(
    (
      (1.0 +
      2.0 * self.rho * self.nu / self.alpha * y +
      @math.squared(self.nu / self.alpha * y)).sqrt() -
      self.rho -
      self.nu / self.alpha * y
    ) /
    (1.0 - self.rho),
  )
}

///|
fn SabrFlochKennedy::d(self : SabrFlochKennedy, strike : Double) -> Double {
  let y = self.y(strike)
  (self.alpha * self.alpha +
  2.0 * self.alpha * self.rho * self.nu * y +
  @math.squared(self.nu * y)).sqrt() *
  @core_math.pow(strike, self.beta)
}

///|
fn SabrFlochKennedy::omega0(self : SabrFlochKennedy, strike : Double) -> Double {
  @core_math.ln(self.forward / strike) / self.d_integral(strike)
}

///|
fn SabrFlochKennedy::taylor_expansion(
  self : SabrFlochKennedy,
  strike : Double,
) -> Double {
  let f = self.forward
  let alpha = self.alpha
  let beta = self.beta
  let nu = self.nu
  let rho = self.rho
  let t = self.expiry_time
  let f2 = f * f
  let alpha2 = alpha * alpha
  let rho2 = rho * rho
  alpha *
  @core_math.pow(f, -3.0 + beta) *
  (
    alpha2 * ((-1.0 + beta) * (-1.0 + beta)) * @core_math.pow(f, 2.0 * beta) * t +
    6.0 * alpha * beta * nu * @core_math.pow(f, 1.0 + beta) * rho * t +
    f2 * (24.0 + nu * nu * (2.0 - 3.0 * rho2) * t)
  ) /
  24.0 +
  (
    3.0 *
    alpha2 *
    alpha *
    @core_math.pow(-1.0 + beta, 3.0) *
    @core_math.pow(f, 3.0 * beta) *
    t +
    3.0 *
    alpha2 *
    (-1.0 + beta) *
    (-1.0 + 5.0 * beta) *
    nu *
    @core_math.pow(f, 1.0 + 2.0 * beta) *
    rho *
    t +
    nu * f2 * f * rho * (24.0 + nu * nu * (-4.0 + 3.0 * rho2) * t) +
    alpha *
    @core_math.pow(f, 2.0 + beta) *
    (
      24.0 * (-1.0 + beta) +
      nu * nu * (2.0 * (-1.0 + beta) + 3.0 * (1.0 + beta) * rho2) * t
    )
  ) /
  (48.0 * f2 * f2) *
  (strike - f) +
  @core_math.pow(f, -5.0 - beta) *
  (
    alpha2 *
    alpha2 *
    @core_math.pow(-1.0 + beta, 3.0) *
    (-209.0 + 119.0 * beta) *
    @core_math.pow(f, 4.0 * beta) *
    t +
    30.0 *
    alpha2 *
    alpha *
    (-1.0 + beta) *
    (9.0 + beta * (-37.0 + 18.0 * beta)) *
    nu *
    @core_math.pow(f, 1.0 + 3.0 * beta) *
    rho *
    t -
    30.0 *
    alpha *
    nu *
    @core_math.pow(f, 3.0 + beta) *
    rho *
    (
      24.0 +
      nu * nu * (-4.0 * (1.0 + beta) + 3.0 * (1.0 + 2.0 * beta) * rho2) * t
    ) +
    10.0 *
    alpha2 *
    @core_math.pow(f, 2.0 + 2.0 * beta) *
    (
      24.0 * (-4.0 + beta) * (-1.0 + beta) +
      nu *
      nu *
      (
        2.0 * (-1.0 + beta) * (-7.0 + 4.0 * beta) +
        3.0 * (-4.0 + beta * (-7.0 + 5.0 * beta)) * rho2
      ) *
      t
    ) +
    nu *
    nu *
    f2 *
    f2 *
    (
      480.0 -
      720.0 * rho2 +
      nu * nu * (-64.0 + 75.0 * rho2 * (4.0 - 3.0 * rho2)) * t
    )
  ) /
  (2880.0 * alpha) *
  (strike - f) *
  (strike - f)
}

///|
fn SabrFlochKennedy::evaluate(
  self : SabrFlochKennedy,
  strike : Double,
) -> Double {
  let m = self.forward / strike
  if m > 1.0025 || m < 0.9975 {
    let omega0 = self.omega0(strike)
    let d_integral = self.d_integral(strike)
    omega0 *
    (
      1.0 +
      0.25 *
      self.rho *
      self.nu *
      self.alpha *
      (
        @core_math.pow(strike, self.beta) -
        @core_math.pow(self.forward, self.beta)
      ) /
      (strike - self.forward) *
      self.expiry_time
    ) -
    omega0 /
    (d_integral * d_integral) *
    (
      @core_math.ln(omega0) +
      0.5 *
      @core_math.ln(
        self.forward * strike / (self.d(self.forward) * self.d(strike)),
      )
    ) *
    self.expiry_time
  } else {
    self.taylor_expansion(strike)
  }
}

///|
pub fn sabr_floch_kennedy_volatility(
  strike : Double,
  forward : Double,
  expiry_time : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
) -> Double {
  SabrFlochKennedy::{ forward, alpha, beta, nu, rho, expiry_time, }.evaluate(
    strike,
  )
}

///|
fn quadratic_real_roots(a : Double, b : Double, c : Double) -> Array[Double] {
  if a == 0.0 {
    return if b == 0.0 { [] } else { [-c / b] }
  }
  let discriminant = b * b - 4.0 * a * c
  if discriminant < 0.0 {
    return []
  }
  if discriminant == 0.0 {
    return [-0.5 * b / a]
  }
  let radical = discriminant.sqrt()
  let q = -0.5 * (if b < 0.0 { b - radical } else { b + radical })
  let first = q / a
  let second = c / q
  if first <= second {
    [first, second]
  } else {
    [second, first]
  }
}

///|
fn bisect_positive_root(
  polynomial : (Double) -> Double,
  lower : Double,
  upper : Double,
  lower_value : Double,
  upper_value : Double,
) -> Double {
  let mut lo = lower
  let mut hi = upper
  let mut f_lo = lower_value
  let mut f_hi = upper_value
  for ;; {
    let mid = lo + (hi - lo) * 0.5
    if mid == lo || mid == hi {
      return if lo > 0.0 && f_lo.abs() <= f_hi.abs() { lo } else { hi }
    }
    let value = polynomial(mid)
    if value == 0.0 {
      return mid
    }
    if (value > 0.0) == (f_lo > 0.0) {
      lo = mid
      f_lo = value
    } else {
      hi = mid
      f_hi = value
    }
  }
}

///|
fn smallest_positive_root(
  c1 : Double,
  c2 : Double,
  c3 : Double,
  c4 : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    c1.is_finite() && c2.is_finite() && c3.is_finite() && c4.is_finite(),
    "no positive root",
  )
  if c1 == 0.0 || c4 == 0.0 {
    // A zero constant term lets us factor out the zero root.
    let roots = if c1 == 0.0 {
      quadratic_real_roots(c2, c3, c4)
    } else {
      quadratic_real_roots(c1, c2, c3)
    }
    for root in roots {
      if root > 0.0 && root.is_finite() {
        return root
      }
    }
    @base.ql_require(false, "no positive root")
    return 0.0
  }
  let polynomial = (x : Double) => ((c1 * x + c2) * x + c3) * x + c4
  // Visit the monotone intervals in order. Evaluate the original cubic
  // to avoid cancellation from shifting its variable.
  let scale = c1.abs().max(c2.abs()).max(c3.abs())
  let stationary = quadratic_real_roots(
    3.0 * (c1 / scale),
    2.0 * (c2 / scale),
    c3 / scale,
  )
  let mut lo = 0.0
  let mut f_lo = c4
  for hi in stationary {
    if hi > lo && hi.is_finite() {
      let f_hi = polynomial(hi)
      if f_hi == 0.0 {
        return hi
      }
      if (f_lo > 0.0) != (f_hi > 0.0) {
        return bisect_positive_root(polynomial, lo, hi, f_lo, f_hi)
      }
      lo = hi
      f_lo = f_hi
    }
  }
  // The last interval extends to infinity with the sign of the leading term.
  if (f_lo > 0.0) != (c1 > 0.0) {
    while lo < @base.QL_MAX_REAL {
      let hi = (2.0 * lo).max(1.0).min(@base.QL_MAX_REAL)
      let f_hi = polynomial(hi)
      if f_hi == 0.0 {
        return hi
      }
      if (f_lo > 0.0) != (f_hi > 0.0) {
        return bisect_positive_root(polynomial, lo, hi, f_lo, f_hi)
      }
      lo = hi
      f_lo = f_hi
    }
  }
  @base.ql_require(false, "no positive root")
  0.0
}

///|
/// Estimates alpha, beta, nu and rho from three points around the forward.
/// The alpha polynomial is solved locally, as in the Boost-enabled path.
pub fn sabr_guess(
  k_m : Double,
  vol_m : Double,
  k_0 : Double,
  vol_0 : Double,
  k_p : Double,
  vol_p : Double,
  forward : Double,
  expiry_time : Double,
  beta : Double,
  shift : Double,
  volatility_type : @volatility.VolatilityType,
) -> FixedArray[Double] {
  let f = forward
  let b = shift
  let t = expiry_time
  let z_m = @core_math.ln((k_m + b) / (f + b))
  let z_0 = @core_math.ln((k_0 + b) / (f + b))
  let z_p = @core_math.ln((k_p + b) / (f + b))
  let w_m = 1.0 / ((z_m - z_0) * (z_m - z_p))
  let w_0 = 1.0 / ((z_0 - z_m) * (z_0 - z_p))
  let w_p = 1.0 / ((z_p - z_m) * (z_p - z_0))
  let sigma_0 = z_0 * z_p * w_m * vol_m +
    z_m * z_p * w_0 * vol_0 +
    z_m * z_0 * w_p * vol_p
  let sigma_1 = -(z_0 + z_p) * w_m * vol_m -
    (z_m + z_p) * w_0 * vol_0 -
    (z_m + z_0) * w_p * vol_p
  let sigma_2 = 2.0 * w_m * vol_m + 2.0 * w_0 * vol_0 + 2.0 * w_p * vol_p
  match volatility_type {
    @volatility.ShiftedLognormal => {
      // Equations (32) and (33).
      let skew = 2.0 * sigma_1 + (1.0 - beta) * sigma_0
      let nu2 = 3.0 * sigma_0 * sigma_2 -
        0.5 * @math.squared(1.0 - beta) * sigma_0 * sigma_0 +
        1.5 * @math.squared(skew)
      let (nu, rho) = if nu2 > 0.0 {
        let nu = nu2.sqrt()
        (nu, 1.0 / nu * skew)
      } else {
        let rho = signum(skew)
        (1.0 / rho * skew, rho)
      }
      let c1 = @math.squared(1.0 - beta) *
        t /
        (24.0 * @core_math.pow(f + b, 2.0 - 2.0 * beta))
      let c2 = rho * beta * nu * t / (4.0 * @core_math.pow(f + b, 1.0 - beta))
      let c3 = 1.0 + (2.0 - 3.0 * rho * rho) / 24.0 * nu * nu * t
      let c4 = -sigma_0 * @core_math.pow(f + b, 1.0 - beta)
      let alpha = smallest_positive_root(c1, c2, c3, c4) catch { _ => -c4 }
      [alpha, beta, nu, rho]
    }
    @volatility.Normal => {
      // Equations (37) and (38).
      let skew = 2.0 * sigma_1 - beta * sigma_0
      let nu2 = @math.squared(1.0 / (f + b)) *
        (
          3.0 * sigma_0 * sigma_2 -
          0.5 * (beta * beta + beta) * (sigma_0 * sigma_0) -
          3.0 * sigma_0 * (sigma_1 - 0.5 * beta * sigma_0) +
          1.5 * @math.squared(skew)
        )
      let (nu, rho) = if nu2 > 0.0 {
        let nu = nu2.sqrt()
        (nu, 1.0 / (nu * (f + b)) * skew)
      } else {
        let rho = signum(1.0 / (f + b) * skew)
        (1.0 / (rho * (f + b)) * skew, rho)
      }
      let c1 = (beta * beta - 2.0 * beta) *
        t /
        (24.0 * @core_math.pow(f + b, 2.0 - 2.0 * beta))
      let c2 = rho * beta * nu * t / (4.0 * @core_math.pow(f + b, 1.0 - beta))
      let c3 = 1.0 + (2.0 - 3.0 * rho * rho) / 24.0 * nu * nu * t
      let c4 = -sigma_0 * @core_math.pow(f + b, -beta)
      let alpha = smallest_positive_root(c1, c2, c3, c4) catch { _ => -c4 }
      [alpha, beta, nu, rho]
    }
  }
}

///|
fn signum(value : Double) -> Double {
  if value > 0.0 {
    1.0
  } else if value < 0.0 {
    -1.0
  } else {
    0.0
  }
}
