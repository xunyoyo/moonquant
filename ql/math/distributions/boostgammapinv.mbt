// Boost.Math gamma_p_inv compatibility for the square-root process calculator.
// The starting approximations are from DiDonato and Morris (1986).

///|
/// Inverts the regularized lower incomplete gamma function for shape `a`.
pub fn gamma_p_inv(a : Double, p : Double) -> Double raise @base.QlError {
  @base.ql_require(
    a > 0.0 && a.is_finite(),
    "gamma shape must be positive and finite",
  )
  @base.ql_require(p >= 0.0 && p <= 1.0, "probability must be in [0, 1]")
  if p == 0.0 {
    return 0.0
  }
  if p == 1.0 {
    return @base.ql_fail("gamma quantile overflows at probability 1")
  }
  if a == 1.0 {
    return -@core_math.ln_1p(-p)
  }

  let upper = p > 0.5
  let log_target = if upper { @core_math.ln_1p(-p) } else { @core_math.ln(p) }
  let floor = @base.QL_MIN_POSITIVE_REAL
  let log_at_floor = gamma_tail_log(a, floor, upper)
  if (!upper && log_at_floor >= log_target) ||
    (upper && log_at_floor <= log_target) {
    return floor
  }
  let mut lo = floor
  let mut hi = @base.QL_MAX_REAL
  let mut x = gamma_inverse_guess(a, p).clamp(min=floor, max=hi)
  for _ in 0..<2048 {
    let log_tail = gamma_tail_log(a, x, upper)
    if log_tail == log_target {
      return x
    }
    if (log_tail < log_target) != upper {
      lo = x
    } else {
      hi = x
    }

    // Take the Halley step in log space. The sign of the density is
    // reversed when solving against the upper tail.
    let tail_over_density = @core_math.exp(
      log_tail - gamma_power_log(a, x) + @core_math.ln(x),
    )
    let residual = -tail_over_density * @core_math.expm1(log_target - log_tail)
    let ratio = if upper { -residual } else { residual }
    let denominator = 1.0 - 0.5 * ratio * ((a - 1.0 - x) / x)
    let next = x - ratio / denominator
    if denominator > 0.0 && next == x {
      return x
    }
    let candidate = if denominator > 0.0 &&
      next > lo &&
      next < hi &&
      next >= 0.25 * x &&
      next * 0.25 <= x {
      next
    } else if hi * 0.25 > lo {
      lo.sqrt() * hi.sqrt()
    } else {
      lo + 0.5 * (hi - lo)
    }
    if candidate == lo || candidate == hi {
      return candidate
    }
    x = candidate
  }
  @base.ql_fail("gamma quantile did not converge")
}

///|
fn gamma_inverse_guess(a : Double, p : Double) -> Double raise @base.QlError {
  if a < 1.0 {
    let log_b = @core_math.ln_1p(-p) + log_gamma_one_plus(a) - @core_math.ln(a)
    let b = @core_math.exp(log_b)
    if b > 0.6 || (b >= 0.45 && a >= 0.3) {
      return gamma_inverse_small_x_guess(a, p)
    }
    if a < 0.3 && b >= 0.35 {
      let t = @core_math.exp(-0.5772156649015329 - b)
      return t * @core_math.exp(t * @core_math.exp(t))
    }
    let y = -log_b
    let u = y - (1.0 - a) * @core_math.ln(y)
    return y -
      (1.0 - a) * @core_math.ln(u) -
      @core_math.ln_1p((1.0 - a) / (1.0 + u))
  }

  // DiDonato–Morris Eq. 31, with the existing normal quantile for s.
  let s = InverseCumulativeNormal::standard_value(p)
  let root_a = a.sqrt()
  let s2 = s * s
  let estimate = a +
    s * root_a +
    (s2 - 1.0) / 3.0 +
    s * (s2 - 7.0) / (36.0 * root_a) -
    ((3.0 * s2 + 7.0) * s2 - 16.0) / (810.0 * a) +
    s * ((9.0 * s2 + 256.0) * s2 - 433.0) / (38880.0 * a * root_a)
  if estimate < 0.15 * a {
    gamma_inverse_small_x_guess(a, p)
  } else {
    estimate
  }
}

///|
fn gamma_inverse_small_x_guess(
  a : Double,
  p : Double,
) -> Double raise @base.QlError {
  let leading = @core_math.exp((@core_math.ln(p) + log_gamma_one_plus(a)) / a)
  leading / (1.0 - leading / (a + 1.0))
}

///|
// log(x^a exp(-x) / Gamma(a)). For large a, combine the exponent
// with the leading Stirling terms before rounding.
fn gamma_power_log(a : Double, x : Double) -> Double raise @base.QlError {
  if a < 1.0 {
    return a * @core_math.ln(x) - x - log_gamma_one_plus(a) + @core_math.ln(a)
  }
  if a < 16.0 {
    return a * @core_math.ln(x) - x - GammaFunction::new().log_value(a)
  }
  let inverse = 1.0 / a
  let inverse2 = inverse * inverse
  let correction = inverse *
    (
      1.0 / 12.0 +
      inverse2 *
      (
        -1.0 / 360.0 +
        inverse2 *
        (1.0 / 1260.0 + inverse2 * (-1.0 / 1680.0 + inverse2 / 1188.0))
      )
    )
  let difference = (x - a) / a
  let exponent = if difference.abs() < 0.5 {
    a * log1pmx(difference)
  } else {
    a * (@core_math.ln(x) - @core_math.ln(a)) - (x - a)
  }
  exponent +
  0.5 * (@core_math.ln(a) - @core_math.ln(@base.M_TWOPI)) -
  correction
}

///|
fn log1pmx(x : Double) -> Double {
  if x.abs() >= 0.01 {
    return @core_math.ln_1p(x) - x
  }
  let mut power = -x * x
  let mut sum = 0.5 * power
  for n in 3..<=9 {
    power *= -x
    sum += power / n.to_double()
  }
  sum
}

///|
// Evaluate the requested gamma tail in log space for the inverse and the
// Poisson mixture. Compute the smaller tail directly where possible.
fn gamma_tail_log(
  a : Double,
  x : Double,
  upper : Bool,
) -> Double raise @base.QlError {
  if x == 0.0 {
    return if upper { 0.0 } else { @core_math.ln(0.0) }
  }
  if upper && a < 1.0 && x < 1.0 {
    return gamma_small_shape_upper_log(a, x)
  }
  // The lower series needs O(sqrt(a)) terms near the mean. Outside this
  // interval its term ratio on the left is already below 0.99.
  let delta = (x - a) / a
  if a >= 1.0e6 && delta.abs() <= 0.01 {
    return gamma_temme_tail_log(a, delta, upper)
  }
  let prefix = gamma_power_log(a, x)
  if x < a + 1.0 {
    let mut term = 1.0
    let mut sum = 1.0
    for n in 1..<=100000 {
      term *= x / (a + n.to_double())
      sum += term
      if term <= 0.5 * @base.QL_EPSILON * sum {
        let log_p = if a < 1.0 {
          a * @core_math.ln(x) - x - log_gamma_one_plus(a) + @core_math.ln(sum)
        } else {
          prefix + @core_math.ln(sum) - @core_math.ln(a)
        }
        return if upper {
          @core_math.ln(-@core_math.expm1(log_p))
        } else {
          log_p
        }
      }
    }
  } else {
    let mut b = x - a + 1.0
    let mut c = @base.QL_MAX_REAL
    let mut d = 1.0 / b
    let mut fraction = d
    for n in 1..<=100000 {
      let index = n.to_double()
      let coefficient = index * (a - index)
      b += 2.0
      d = coefficient * d + b
      if d.abs() < @base.QL_MIN_POSITIVE_REAL {
        d = @base.QL_MIN_POSITIVE_REAL
      }
      c = b + coefficient / c
      if c.abs() < @base.QL_MIN_POSITIVE_REAL {
        c = @base.QL_MIN_POSITIVE_REAL
      }
      d = 1.0 / d
      let step = c * d
      fraction *= step
      if (step - 1.0).abs() <= @base.QL_EPSILON {
        let log_q = prefix + @core_math.ln(fraction)
        return if upper {
          log_q
        } else {
          @core_math.ln(-@core_math.expm1(log_q))
        }
      }
    }
  }
  @base.ql_fail("gamma tail did not converge")
}

///|
// Temme's uniform expansion of P and Q (DLMF 8.12.3–4, 8.12.7).
fn gamma_temme_tail_log(a : Double, delta : Double, upper : Bool) -> Double {
  let abs_eta = (-2.0 * log1pmx(delta)).sqrt()
  let eta = if delta < 0.0 { -abs_eta } else { abs_eta }
  let root_a = a.sqrt()
  let z = abs_eta * root_a
  let y = 0.5 * z * z
  // Taylor forms avoid the removable singularity of C0 = 1/delta - 1/eta.
  // Here |eta| < 0.011 and 1/a <= 1e-6.
  let c0 = -1.0 / 3.0 +
    eta *
    (
      1.0 / 12.0 +
      eta * (-2.0 / 135.0 + eta * (1.0 / 864.0 + eta * 0.0003527336860670194))
    )
  let c1 = -1.0 / 540.0 + eta * (-1.0 / 288.0 + eta * 0.0026455026455026455)
  let correction = (c0 + c1 / a) / root_a
  // Scale the Gaussian tail by its density. For z > 26 the asymptotic
  // Mills ratio keeps this quotient finite even when erfc underflows.
  let mills = if z <= 26.0 {
    0.5 *
    @base.M_TWOPI.sqrt() *
    @ql_math.erfc(z * @base.M_SQRT_2) *
    @core_math.exp(y)
  } else {
    let mut term = 1.0
    let mut sum = term
    for k in 1..<=9 {
      term *= -(2 * k - 1).to_double() / (z * z)
      sum += term
    }
    sum / z
  }
  let right = delta >= 0.0
  let scaled = if right { mills + correction } else { mills - correction }
  let log_tail = @core_math.ln(scaled) - y - 0.5 * @core_math.ln(@base.M_TWOPI)
  if upper == right {
    log_tail
  } else {
    @core_math.ln_1p(-@core_math.exp(log_tail))
  }
}

///|
fn gamma_small_shape_upper_log(
  a : Double,
  x : Double,
) -> Double raise @base.QlError {
  // Form 1 - x^a / Gamma(1+a) directly, then add the alternating
  // series correction.
  let power = a * @core_math.ln(x) - log_gamma_one_plus(a)
  let mut term = x
  let mut sum = term / (a + 1.0)
  for n in 2..<=32 {
    let index = n.to_double()
    term *= -x / index
    sum += term / (a + index)
  }
  @core_math.ln(-@core_math.expm1(power) + @core_math.exp(power) * (a * sum))
}

///|
fn log_gamma_one_plus(a : Double) -> Double raise @base.QlError {
  // Preserve the first term when 1+a rounds to 1.
  if a < 0.01 {
    a *
    (
      -0.5772156649015329 +
      a *
      (
        0.8224670334241132 +
        a *
        (
          -0.40068563438653143 +
          a *
          (
            0.27058080842778455 +
            a *
            (
              -0.20738555102867399 +
              a * (0.1695571769974082 - a * 0.14404989676884612)
            )
          )
        )
      )
    )
  } else {
    GammaFunction::new().log_value(1.0 + a)
  }
}
