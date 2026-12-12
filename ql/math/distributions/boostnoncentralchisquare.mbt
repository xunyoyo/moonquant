// Boost.Math non_central_chi_squared compatibility for the square-root
// process calculator. The CDF uses the Benton–Krishnamoorthy Poisson mixture.

///|
fn require_noncentral_chi_square_parameters(
  df : Double,
  noncentrality : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(
    df > 0.0 && df.is_finite(),
    "degrees of freedom must be positive and finite",
  )
  @base.ql_require(
    noncentrality >= 0.0 && noncentrality.is_finite(),
    "noncentrality must be nonnegative and finite",
  )
}

///|
/// Computes the noncentral chi-square density at `x`.
pub fn noncentral_chi_square_pdf(
  df : Double,
  noncentrality : Double,
  x : Double,
) -> Double raise @base.QlError {
  require_noncentral_chi_square_parameters(df, noncentrality)
  @base.ql_require(x >= 0.0, "chi-square variate must be nonnegative")
  if x == 0.0 {
    return if noncentrality == 0.0 && df == 2.0 { 0.5 } else { 0.0 }
  }
  if !x.is_finite() {
    return 0.0
  }

  let shape = 0.5 * df
  let half_x = 0.5 * x
  let mean = 0.5 * noncentrality
  let root_product = mean.sqrt() * half_x.sqrt()
  let shift = 0.5 * (shape - 1.0)
  let distance = @core_math.hypot(shift, root_product)
  let mode = if root_product <= shape.sqrt() {
    0.0
  } else if shift > 0.0 {
    (root_product / (distance + shift) * root_product).floor()
  } else {
    (distance - shift).floor()
  }
  require_poisson_index(mode)
  let log_power = if half_x == 0.0 {
    shape * (@core_math.ln(x) - @base.M_LN2) -
    GammaFunction::new().log_value(shape)
  } else {
    gamma_power_log(shape + mode, half_x)
  }
  let log_density = poisson_log_weight(mean, mode) +
    log_power -
    @core_math.ln(x)

  // Sum ratios to the largest mixture term, whose index solves
  // (j+1)(shape+j) <= mean * half_x for the last rising step.
  let below = noncentral_density_series(shape, root_product, mode, false)
  let above = noncentral_density_series(shape, root_product, mode, true)
  let density = @core_math.exp(log_density + @core_math.ln(1.0 + below + above))
  @base.ql_ensure(
    density.is_finite(),
    "noncentral chi-square density overflows",
  )
  density
}

///|
fn require_poisson_index(index : Double) -> Unit raise @base.QlError {
  @base.ql_require(
    index < 4503599627370496.0,
    "Poisson index exceeds Double integer precision",
  )
}

///|
fn poisson_log_weight(
  mean : Double,
  index : Double,
) -> Double raise @base.QlError {
  if index == 0.0 {
    -mean
  } else {
    gamma_power_log(index, mean) - @core_math.ln(index)
  }
}

///|
fn noncentral_density_series(
  shape : Double,
  root_product : Double,
  mode : Double,
  ascending : Bool,
) -> Double raise @base.QlError {
  let mut index = mode
  let mut term = 1.0
  let mut sum = 0.0
  for _ in 0..<1000000 {
    if !ascending && index == 0.0 {
      return sum
    }
    let ratio = if ascending {
      root_product / (index + 1.0) * (root_product / (shape + index))
    } else {
      index / root_product * ((shape + index - 1.0) / root_product)
    }
    term *= ratio
    sum += term
    if ratio < 1.0 &&
      term <= 0.5 * @base.QL_EPSILON * (1.0 + sum) * (1.0 - ratio) {
      return sum
    }
    index += if ascending { 1.0 } else { -1.0 }
  }
  @base.ql_fail("noncentral chi-square density did not converge")
}

///|
/// Computes the noncentral chi-square cumulative probability at `x`.
pub fn noncentral_chi_square_cdf(
  df : Double,
  noncentrality : Double,
  x : Double,
) -> Double raise @base.QlError {
  require_noncentral_chi_square_parameters(df, noncentrality)
  @base.ql_require(x >= 0.0, "chi-square variate must be nonnegative")
  let upper = x > df + noncentrality || !x.is_finite()
  let tail = noncentral_chi_square_tail(df, noncentrality, x, upper)
  if upper {
    1.0 - tail
  } else {
    tail
  }
}

///|
fn noncentral_chi_square_tail(
  df : Double,
  noncentrality : Double,
  x : Double,
  upper : Bool,
) -> Double raise @base.QlError {
  if x == 0.0 {
    return if upper { 1.0 } else { 0.0 }
  }
  if !x.is_finite() {
    return if upper { 0.0 } else { 1.0 }
  }
  let mean = 0.5 * noncentrality
  let half_x = 0.5 * x
  let shape = 0.5 * df
  if mean == 0.0 || half_x == 0.0 {
    return @core_math.exp(gamma_tail_log(shape, half_x, upper))
  }
  let mode = mean.floor()
  require_poisson_index(mode)
  let mode_shape = shape + mode
  let weight = @core_math.exp(poisson_log_weight(mean, mode))
  let probability = @core_math.exp(gamma_tail_log(mode_shape, half_x, upper))
  let log_step = gamma_power_log(mode_shape, half_x) - @core_math.ln(mode_shape)
  let seed = ChiSquareMixtureTerm::{
    index: mode,
    weight,
    probability,
    log_step,
  }
  let below = chi_square_tail_series(shape, mean, half_x, upper, seed, false)
  let above = chi_square_tail_series(shape, mean, half_x, upper, seed, true)
  (weight * probability + below + above).clamp(min=0.0, max=1.0)
}

///|
priv struct ChiSquareMixtureTerm {
  index : Double
  weight : Double
  probability : Double
  log_step : Double
}

///|
fn chi_square_tail_series(
  shape : Double,
  mean : Double,
  half_x : Double,
  upper : Bool,
  seed : ChiSquareMixtureTerm,
  ascending : Bool,
) -> Double raise @base.QlError {
  let mut index = seed.index
  let mut weight = seed.weight
  let mut probability = seed.probability
  let mut log_step = seed.log_step
  let seed_term = weight * probability
  let mut sum = 0.0
  let ln_x = @core_math.ln(half_x)
  let increasing_tail = ascending == upper
  for n in 1..<=1000000 {
    if !ascending && index == 0.0 {
      return sum
    }
    let ratio = if ascending { mean / (index + 1.0) } else { index / mean }
    weight *= ratio
    if weight == 0.0 {
      return sum
    }
    if !ascending {
      log_step += @core_math.ln(shape + index) - ln_x
    }
    let step = @core_math.exp(log_step)
    index += if ascending { 1.0 } else { -1.0 }
    let next_shape = shape + index
    // P(a+1,x)=P(a,x)-x^a exp(-x)/Gamma(a+1), with the opposite
    // sign for Q. Recompute when subtraction would lose tail digits.
    if n % 32 == 0 ||
      (!increasing_tail && step > 0.25 * probability) ||
      probability == 0.0 {
      probability = @core_math.exp(gamma_tail_log(next_shape, half_x, upper))
      log_step = gamma_power_log(next_shape, half_x) - @core_math.ln(next_shape)
    } else {
      probability += if increasing_tail { step } else { -step }
      if ascending {
        log_step += ln_x - @core_math.ln(next_shape)
      }
    }
    let term = weight * probability
    sum += term
    let bound = if increasing_tail { weight } else { term }
    if ratio < 1.0 &&
      bound <= 0.5 * @base.QL_EPSILON * (sum + seed_term) * (1.0 - ratio) {
      return sum
    }
  }
  @base.ql_fail("noncentral chi-square probability did not converge")
}

///|
/// Finds the noncentral chi-square variate with cumulative probability `p`.
pub fn noncentral_chi_square_quantile(
  df : Double,
  noncentrality : Double,
  p : Double,
) -> Double raise @base.QlError {
  require_noncentral_chi_square_parameters(df, noncentrality)
  @base.ql_require(p >= 0.0 && p <= 1.0, "probability must be in [0, 1]")
  if p == 0.0 {
    return 0.0
  }
  if p == 1.0 {
    return @base.ql_fail(
      "noncentral chi-square quantile overflows at probability 1",
    )
  }
  if noncentrality == 0.0 {
    let central = 2.0 * gamma_p_inv(0.5 * df, p)
    @base.ql_ensure(central.is_finite(), "chi-square quantile overflows")
    return central
  }

  let upper = p > 0.5
  let target = if upper { 1.0 - p } else { p }
  let residual = fn(x : Double) -> Double raise @base.QlError {
    let tail = noncentral_chi_square_tail(df, noncentrality, x, upper)
    if upper {
      target - tail
    } else {
      tail - target
    }
  }
  let mut lo = 0.0
  let mut hi = (df + noncentrality).min(@base.QL_MAX_REAL)
  while residual(hi) < 0.0 {
    if hi == @base.QL_MAX_REAL {
      return @base.ql_fail("noncentral chi-square quantile overflows")
    }
    lo = hi
    hi = (2.0 * hi).min(@base.QL_MAX_REAL)
  }
  let mut x = hi
  for _ in 0..<2048 {
    let value = residual(x)
    if value == 0.0 {
      return x
    }
    if value < 0.0 {
      lo = x
    } else {
      hi = x
    }
    let density = noncentral_chi_square_pdf(df, noncentrality, x)
    let step = value / density
    let next = x - step
    if next == x {
      return x
    }
    let candidate = if next > lo && next < hi && step.abs() <= 0.5 * (hi - lo) {
      next
    } else {
      lo + 0.5 * (hi - lo)
    }
    if candidate == lo || candidate == hi {
      return candidate
    }
    x = candidate
  }
  @base.ql_fail("noncentral chi-square quantile did not converge")
}
